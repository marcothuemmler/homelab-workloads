# Homelab Workloads

This repository contains the Kubernetes manifests for my personal homelab.
[homelab-k8s](https://github.com/marcothuemmler/homelab-k8s)
provisions the cluster on Proxmox VE.

Environment-specific settings are managed through a separate Kustomize overlay.

## Quick Start

Run all commands from the repository root with Make and kubectl installed.

```bash
kubectl config current-context
make bootstrap
```

This installs the [Gateway API](platform/README.md#gateway-api), [MetalLB](platform/README.md#metallb)
and [cert-manager](platform/README.md#cert-manager) from versioned upstream manifests.
It leaves the LAN configuration, Traefik and applications for the next steps.

After bootstrap, your overlay can pin all apps and platform configuration
to one commit using the [shared base](base/kustomization.yaml).

```yaml
resources:
  - https://github.com/marcothuemmler/homelab-workloads//base?ref=<commit>
```

## Configuration

1. Reserve a LAN address for [MetalLB](platform/README.md#metallb) and point the application DNS records at it.
2. Configure [cert-manager](platform/README.md#cert-manager) for Cloudflare DNS-01.
3. Set up [Traefik](platform/README.md#traefik) and verify the certificates.
4. Configure [Authentik](platform/README.md#authentik) for single sign-on and
   [monitoring](platform/README.md#monitoring) for metrics, dashboards and alerts.
5. Prepare [Secrets](apps/README.md#secrets) and [storage](apps/README.md#postgresql-and-nfs) before deploying the applications.

The [platform](platform/README.md) and [application](apps/README.md) guides assume you’ve updated the example values in your checkout. If you use an overlay, apply that directory instead.

## Applications

| Application | Hostname | Backend |
|---|---|---|
| [Home Assistant](apps/README.md#home-assistant) | `homeassistant.example.com` | External HTTP endpoint |
| [Linkwarden](apps/README.md#linkwarden) | `linkwarden.example.com` | PostgreSQL and archive files on NFS |
| [SearXNG](apps/README.md#searxng) | `search.example.com` | Valkey |
| [Umami](apps/README.md#umami) | `umami.example.com` | PostgreSQL on NFS |

## Local overrides

For example, to change the NFS server for Umami, save this as
`local/kustomization.yaml` in the repository root.

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - ../apps/umami

replacements:
  - sourceValue: 198.51.100.30
    targets:
      - select: {kind: PersistentVolume, name: nfs-storage-umami}
        fieldPaths: [spec.nfs.server]
```

Preview the result with `kubectl kustomize local`. This example changes
only the NFS address.
