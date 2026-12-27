# Platform

Run `make bootstrap` from the repository root before configuring the platform.

## Gateway API

Cilium and the Gateway API CRDs are installed by homelab-k8s.
Each application owns its HTTPRoutes.

```bash
kubectl get gatewayclass cilium
kubectl get crd gatewayclasses.gateway.networking.k8s.io \
  gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io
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
[certificates](gateway/certificate.yaml).

Create the `cloudflare-api-token` Secret in `cert-manager` with the key
`api-token`. Scope the token to the relevant Cloudflare zone with DNS Edit
and Zone Read permissions.

```bash
kubectl apply -k platform/cert-manager/config
kubectl wait --for=condition=Ready clusterissuer/letsencrypt-cloudflare --timeout=120s
```

## Gateway

Cilium implements the `lan` Gateway using Envoy.
Each HTTPS listener accepts routes from one application namespace.
The HTTP listener is shared.

Configure the LAN address using Cilium LoadBalancer IPAM and
L2 announcements in your environment-specific overlay.

Use the same hostnames in the [Gateway](gateway/gateway.yaml),
[certificates](gateway/certificate.yaml),
[issuer](cert-manager/config/clusterissuer.yaml) and application HTTPRoutes.

```bash
kubectl apply -k platform/gateway
kubectl -n gateway wait --for=condition=Ready \
  certificate/umami certificate/linkwarden \
  certificate/searxng certificate/home-assistant --timeout=180s
kubectl -n gateway wait --for=condition=Programmed \
  gateway/lan --timeout=180s
kubectl -n gateway get gateways,services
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
