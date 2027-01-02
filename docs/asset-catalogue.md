# Asset Catalogue

This catalogue identifies durable infrastructure assets controlled by or materially related to this repository. It records ownership, operational access, dependencies, and important constraints without recording secret values.

## Maintenance rule

Update this catalogue in the same change as any addition, removal, ownership change, credential-location change, access-path change, or material behaviour change for an asset listed here. Add an asset when it is durable, manually operated, Internet-facing, security-sensitive, or a dependency whose loss would materially affect the homelab.

Do **not** store secret material, private keys, API tokens, recovery codes, or certificate contents here. Record only a descriptive name, the system of record, its consumers, and rotation/recovery requirements.

## Hosts and infrastructure

| Asset | Role | Managed by | Operational access and constraints |
| --- | --- | --- | --- |
| `epsilon` | Kubernetes control-plane and workload node | k3s | Cluster endpoint: `https://epsilon:6443`. |
| `culex` | Kubernetes workload node | k3s | Fedora Linux node. |
| `rasnu1` | Kubernetes workload node | k3s | Debian Linux node. |
| OPNsense (`192.168.1.1`) | Router, AdGuard Home, Unbound DNS | Manual appliance configuration and external-dns | external-dns manages `*.avril` Unbound records; do not create unmanaged host overrides. |
| Pix-Star photo frame | Slideshow from Dropbox `Public/framepics1` | Pix-Star web dashboard | The [Dropbox sync procedure](../agentic-investigations/2027-01-01-pix-star-dropbox-sync.md) covers imports and delivery. The frame's `About` screen shows the current Samba address and password. Keep photos of that screen private. |
| Frame caption job | Publish `FrameCaption/inbox` photos to the `FrameCaption/published` Pix-Star album | [systemd user timer on epsilon](../non-k8s-iac/frame-caption/) | The host uses the existing `Dropbox-Obsidian:` rclone grant. Restore or reauthorize that connection on `epsilon`. The worker only sees a local workspace. Keep the [CronJob](../charts/frame-caption/) suspended. |
| TrueNAS storage hosts (`rassigma.avril`, `rasnu2.avril`) | NFS/iSCSI storage for Kubernetes | Manual appliance configuration and democratic-csi | Kubernetes uses `freenas-nfs-csi` and `freenas-iscsi-csi`; credentials are not stored in this repository. |
| Jellyfin proxy | Internet-facing EC2 reverse proxy for Jellyfin and Seerr | `non-k8s-iac/aws-cloudformation/jellyfin-proxy/` | Stack `jellyfin-proxy-replacement` currently uses instance `i-0887ba1714b7bed76` and Elastic IP `34.231.142.91`. It accepts the Tailscale route to `192.168.1.0/24` and proxies through Traefik. Use AWS SSM Session Manager, never public SSH. NPM admin access is an SSM port-forward to local port 8181. NPM state is encrypted EBS data with AWS Backup. Restore the [shared response limit](../non-k8s-iac/aws-cloudformation/jellyfin-proxy/README.md#shared-response-limit) with that state to prevent video streams from filling the root disk. |
| Seerr | Jellyfin movie and TV request service | `app-of-apps/seerr.jsonnet` and official Seerr chart | Runs in namespace `seerr` with an iSCSI config PVC. See `docs/seerr.md` for private initialization, integration keys, and recovery. PVC backup and restore must be verified. |
| Harness Stable | Private AI workbench | `app-of-apps/harness-stable.jsonnet` | Access through a port-forward to its internal Service. Its [5 GiB iSCSI volume](../manifests/harness-stable/) holds the Board, configuration, and worker state. |
| Mindwtr trial | Private task sync and capture API | `app-of-apps/mindwtr.jsonnet` | [Operator runbook](../manifests/mindwtr/README.md). Loopback only via port-forward. The protected `mindwtr-data` claim holds the full Cloud directory on 1 GiB of iSCSI storage. |

## Domains and public exposure

| Name | Purpose | Authoritative system | Constraints |
| --- | --- | --- | --- |
| `avril` | Internal homelab DNS suffix | OPNsense Unbound via external-dns | Not a public DNS zone. |
| `scubbo.org` | External DNS zone | Cloudflare | Public records are managed according to each service's exposure method. |
| `jellyfin.scubbo.org` | External Jellyfin endpoint | Cloudflare DNS → EC2 Jellyfin proxy | DNS-only `A` record targets replacement Elastic IP `34.231.142.91`. Cloudflare proxying video traffic is forbidden. TLS terminates in Nginx Proxy Manager on the EC2 proxy. |
| `seerr.scubbo.org` | External Seerr endpoint | Cloudflare DNS → EC2 Jellyfin proxy → `seerr.avril` | DNS-only `A` record targets the proxy Elastic IP. NPM owns the TLS certificate; preserve the public Host header for Traefik routing. |
| `auth.scubbo.org`, `argo.scubbo.org`, `yt-dlp-aas.scubbo.org`, `openclaw.scubbo.org` | Kubernetes Ingress endpoints | Cloudflare DNS → Traefik | Certificates are managed by cert-manager / Let's Encrypt. |
| `blog.scubbo.org`, `immich.scubbo.org`, `wedding-media.scubbo.org`, `pl8calcul8.scubbo.org` | Cloudflare Tunnel endpoints | Cloudflare Tunnel | Tunnel routing is declared in `charts/cloudflared/values.yaml`. |

## Secrets, credentials, and cryptographic material

| Asset | System of record | Consumers | Rotation and recovery notes |
| --- | --- | --- | --- |
| Cloudflare API credential | Kubernetes Secret `security/cloudflare-api-key-secret` | cert-manager | Used for Let's Encrypt DNS-01. Do not copy its value into Git. |
| Cloudflare Tunnel token and API token | Kubernetes Secrets in `cloudflared` | cloudflared | Tunnel token connects the tunnel; API token updates tunnel configuration and DNS. |
| Tailscale proxy auth key | SSM SecureString `/jellyfin-proxy/tailscale-auth-key` | Jellyfin EC2 proxy bootstrap | Reusable tagged key with least privilege. Expires 2026-12-25 (tracked conservatively); SSM policy emits alerts 30 and 7 days beforehand. Rotate by replacing the SecureString and re-enrolling a replacement proxy. |
| Jellyfin proxy ACME account and private key | Encrypted NPM state volume | Nginx Proxy Manager | Created and renewed by NPM. Protected by AWS Backup; never export to Git. |
| Jellyfin metrics API key | Kubernetes Secret `jellyfin/jellyfin-metrics-api-key` | Jellyfin metrics exporter | Rotate in Jellyfin and update the Kubernetes Secret together. |
| Seerr integration credentials and database | Seerr `seerr-config` PVC | Seerr, Jellyfin, Sonarr, Radarr, Gmail, Telegram after setup | Enter credentials through the setup UI, not Git. Treat PVC backups as sensitive; verify restore and rotate keys at their issuing services if compromised. |
| Harness Stable credentials | Kubernetes Secret `harness-stable/harness-stable` | Workbench, foreman, and worker | The Gateway credential and the distinct operator and service tokens stay in Kubernetes. Restart the Deployment after rotation. |
| Mindwtr credentials | Manual Secrets `mindwtr/mindwtr-auth` and `mindwtr/mindwtr-backup` | Cloud and restic respectively | Keep separate recovery copies in the password manager. Preserve the Cloud account key during rotation. Restart Cloud after a change. |
| VPN credentials | Kubernetes Secrets `vpn/gluetun-protonvpn` and `arr-stack/gluetun-protonvpn` | Gluetun | Planned migration to Vault/secret operator remains documented in `docs/todo/vault-to-k8s-secrets.md`. |
| Kubernetes/ArgoCD administrative credentials | Kubernetes Secrets in `argocd` and k3s configuration | ArgoCD and cluster operators | See `agentic-investigations/2026-07-12-argocd-apps-unknown-expired-cert-and-pat.md` for certificate/PAT expiry behaviour. |

## Monitoring and recovery dependencies

| Asset | Coverage | Notes |
| --- | --- | --- |
| Kubernetes services | Prometheus, Blackbox Exporter, Alertmanager | Ingress discovery covers Traefik endpoints. Verify exporter CPU throttling, memory, restarts and probe success after capacity changes. |
| Mindwtr recovery | `mindwtr-backup` CronJob, suspended pending setup. Manual TrueNAS [snapshot task](../manifests/mindwtr/README.md#protect-the-backup-repository). | The encrypted restic repository uses `galactus.avril:/mnt/high-resiliency/mindwtr-backups`. Restrict NFS to `epsilon` and `culex`. Retain daily snapshots of this dataset for 14 days. Require an isolated restore before personal data. Monitor pod readiness, space and job success. |
| Jellyfin public HTTPS endpoint | Dedicated static Blackbox probe | Independently probes `https://jellyfin.scubbo.org/web/`; generic Ingress discovery excludes the public hostname because it now traverses the EC2 proxy. Includes availability and certificate-expiry alerts. |
| Seerr public HTTPS endpoint | Dedicated static Blackbox probe | Probes `https://seerr.scubbo.org` through the public proxy with certificate validation; verify availability and certificate-expiry metrics after deployment. |
| Jellyfin proxy state | AWS Backup recovery point and deletion snapshots | Isolated restoration drill passed on 2026-10-05. Repeat after material changes to backup, storage, NPM, or recovery infrastructure. |
| Jellyfin proxy AWS infrastructure alerts | Dedicated SNS topic with email subscription | EC2 status-check, AWS Backup, and Tailscale auth-key expiry events email `scubbojj@gmail.com` after subscription confirmation. Grafana ingestion is a planned follow-up. |
