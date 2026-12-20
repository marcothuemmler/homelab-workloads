# Applications

Run commands from the repository root. Match each HTTPRoute hostname
to its [Gateway listener](../platform/traefik/gateway.yaml).

## Secrets

Create the namespace before adding its Secrets. For example:

```bash
kubectl apply -f apps/umami/namespace.yaml
```

| Namespace | Secret | Key |
|---|---|---|
| `linkwarden` | `linkwarden-auth` | `nextauth-secret` |
| `linkwarden` | `postgres-auth` | `password` |
| `searxng` | `searxng-secret` | `secret-key` |
| `umami` | `umami-auth` | `app-secret` |
| `umami` | `postgres-auth` | `password` |

Use URL-safe PostgreSQL passwords. Both applications embed them in `DATABASE_URL`.
Generate a random `secret-key` for SearXNG.

## PostgreSQL and NFS

Update the NFS server and exports in the [Linkwarden](linkwarden/storage.yaml)
and [Umami](umami/storage.yaml) manifests. Workers need an NFSv4.1 client.
PostgreSQL runs as UID and GID 70.

The volumes use `Retain`. If a worker becomes unreachable, confirm the
old PostgreSQL instance has stopped before starting another on the same export.

### Restore from a dump

On a fresh cluster, prepare the namespaces, Secrets and empty NFS exports first.
Temporarily add the following to the Kustomization you normally deploy.
Include only the applications you are restoring.

```yaml
replicas:
  - name: linkwarden
    count: 0
  - name: umami
    count: 0
```

Set `config` to your overlay directory. For a single application with edited
manifests, use its directory instead. Check the NFS addresses and replica
counts before applying.

```bash
config=../my-config/kubernetes
app=linkwarden
kubectl kustomize "$config"
kubectl apply -k "$config"
kubectl -n "$app" rollout status deployment/postgres --timeout=120s
```

Restore the database and, for Linkwarden, the archive files. Repeat the
PostgreSQL check and restore for Umami if needed. Once all restores are
complete, remove the temporary replica overrides and run
`kubectl apply -k "$config"` again.

## Home Assistant

Home Assistant runs outside the cluster. Traefik routes requests to a
[Service](home-assistant/service.yaml) without a selector. Its [EndpointSlice](home-assistant/endpointslice.yaml)
points to the external HTTP backend on port 80.

Update the backend address and the hostname in [httproute.yaml](home-assistant/httproute.yaml).
If the backend listens on another port, update the EndpointSlice and
Service target port together.

```bash
kubectl apply -k apps/home-assistant
kubectl -n home-assistant get endpointslices,httproutes
```

## Linkwarden

Linkwarden stores bookmarks in PostgreSQL and archived files under `/data/data`.

Set the hostname in [httproute.yaml](linkwarden/httproute.yaml) and the public `NEXTAUTH_URL` in
[deployment.yaml](linkwarden/deployment.yaml). Keep `NEXTAUTH_URL_INTERNAL` on loopback.

```bash
kubectl apply -k apps/linkwarden
kubectl -n linkwarden rollout status deployment/postgres --timeout=120s
kubectl -n linkwarden rollout status deployment/linkwarden --timeout=120s
curl -fsS https://linkwarden.example.com/api/v1/auth/providers
```

## SearXNG

SearXNG uses Valkey for rate limiting. The [HTTPRoute](searxng/httproute.yaml)
accepts HTTP and HTTPS on the `lan` Gateway.

Update the hostname, contact address and trusted proxy ranges in
[httproute.yaml](searxng/httproute.yaml) and [configmap.yaml](searxng/configmap.yaml).
Review the [egress rules](searxng/networkpolicy.yaml) before adding search engines.

```bash
kubectl apply -k apps/searxng
kubectl -n searxng rollout status deployment/valkey --timeout=120s
kubectl -n searxng rollout status deployment/searxng --timeout=120s
curl -fsS https://search.example.com/healthz
```

## Umami

Umami stores analytics data in PostgreSQL.

Set the hostname in [httproute.yaml](umami/httproute.yaml).

```bash
kubectl apply -k apps/umami
kubectl -n umami rollout status deployment/postgres --timeout=120s
kubectl -n umami rollout status deployment/umami --timeout=120s
curl -fsS https://umami.example.com/api/heartbeat
```
