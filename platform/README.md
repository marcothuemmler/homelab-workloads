# Platform

Run `make bootstrap` from the repository root before configuring the platform.

## Gateway API

`make gateway-api` installs the [v1.7.0 standard release](gateway-api/kustomization.yaml)
and waits for the GatewayClass, Gateway and HTTPRoute CRDs.

[Traefik](#traefik) implements the Gateway. Each application owns
its HTTPRoutes.

```bash
kubectl get crd gatewayclasses.gateway.networking.k8s.io \
  gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io
```

## MetalLB

`make metallb` installs [MetalLB](metallb/upstream/kustomization.yaml) and waits
for the controller and speakers.

The `lan-gateway` pool reserves one address for Traefik. MetalLB advertises
it on the LAN using [Layer 2](metallb/config/l2advertisement.yaml).

Replace `192.0.2.10` in the [pool](metallb/config/ipaddresspool.yaml) and the
[Traefik Service](traefik/service.yaml) with the same unused LAN address.
Keep the `/32` suffix in the pool.

```bash
kubectl apply -k platform/metallb/config
kubectl -n metallb-system get ipaddresspools,l2advertisements
```

## cert-manager

`make cert-manager` installs [cert-manager](cert-manager/upstream/kustomization.yaml)
and waits for the controller, webhook and CA injector.
The CA injector reads Secrets only in `cert-manager` and updates webhook
configurations. Injection from Certificate resources is disabled.

The controller uses explicit `Certificate` resources and DNS-01. HTTP-01,
Ingress annotations and Kubernetes CSR signing are disabled.

The [ClusterIssuer](cert-manager/config/clusterissuer.yaml) uses Let's Encrypt production
with Cloudflare DNS-01. Update the solver's `dnsNames` to match the
[certificates](traefik/certificate.yaml).

Create the `cloudflare-api-token` Secret in `cert-manager` with the key
`api-token`. Scope the token to the relevant Cloudflare zone with DNS Edit
and Zone Read permissions.

```bash
kubectl apply -k platform/cert-manager/config
kubectl wait --for=condition=Ready clusterissuer/letsencrypt-cloudflare --timeout=120s
```

## Traefik

Traefik terminates TLS on the `lan` Gateway. Each HTTPS listener accepts
routes from one application namespace. The HTTP listener is shared.

The [ClusterRole](traefik/clusterrole.yaml) comes from Traefik's
[Gateway API RBAC manifest](https://github.com/traefik/traefik/blob/v3.8.2/docs/content/reference/dynamic-configuration/kubernetes-gateway-rbac.yml).
The [binding](traefik/clusterrolebinding.yaml) uses the local ServiceAccount.

1. Match the [Service address](traefik/service.yaml) to the [MetalLB pool](metallb/config/ipaddresspool.yaml).
2. Set the trusted proxy in [deployment.yaml](traefik/deployment.yaml) or remove the `trustedips` argument if clients connect directly.
3. Use the same hostnames in the [Gateway](traefik/gateway.yaml), [certificates](traefik/certificate.yaml), [issuer](cert-manager/config/clusterissuer.yaml) and application HTTPRoutes.

```bash
kubectl apply -k platform/traefik
kubectl -n traefik rollout status deployment/traefik --timeout=120s
kubectl -n traefik wait --for=condition=Ready certificate/umami certificate/linkwarden \
  certificate/searxng certificate/home-assistant --timeout=180s
kubectl -n traefik get service/traefik gateway/lan
```

## Authentik

Configure the [NFS exports](authentik/storage.yaml) for PostgreSQL and Authentik.
In the [authentik namespace](authentik/namespace.yaml), create the Secrets
`postgres-auth` (key `password`) and `authentik-auth` (key `secret-key`).

The homelab overlay adds Gateway routing, TLS, SMTP and application blueprints.

```bash
kubectl apply -k platform/authentik
kubectl -n authentik get pods,pvc
```

## Monitoring

Replace `example-worker` in the local volumes and make each directory writable
by its service UID and GID. [Prometheus](monitoring/storage.yaml) and
[Alertmanager](monitoring/alertmanager-storage.yaml) use 65534,
[Grafana](monitoring/grafana-storage.yaml) uses 472.
Create `grafana-secrets` with keys `admin-password` and `secret-key`
in the [monitoring namespace](monitoring/namespace.yaml).

The [base Alertmanager config](monitoring/alertmanager/alertmanager.yml) discards
notifications. The homelab overlay enables email alerts and exposes Grafana
through the Gateway with Authentik sign-in.

```bash
kubectl apply -k platform/monitoring
kubectl -n monitoring get pods,pvc
```
