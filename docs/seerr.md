# Seerr request portal

Seerr handles Jellyfin movie and series requests through Radarr and Sonarr.
The ArgoCD application is `seerr`; the official Helm chart is pinned in
`app-of-apps/seerr.jsonnet`. The image is pinned to Seerr v3.5.2 and its
digest. The name of the application is **Seerr**, while both hostnames use
the requested spelling **seer**. Chart 3.11.0 defaults to the older v3.5.1
image; the explicit v3.5.2 pin includes upstream security fixes.

Seerr's configuration, database, and integration credentials live in the
`seerr` namespace PVC `seerr-config` at `/app/config`. The iSCSI storage class
has a delete reclaim policy; ArgoCD is configured not to prune or delete this
claim. Protect and test a backup of the PVC before relying on the service.
Do not put its contents or the service API keys in Git.

## First-time setup

1. Merge the change and check the `app-of-apps` and `seerr` ArgoCD Applications.
   If the root application is OutOfSync, an operator may need to review and
   sync it. Wait for the `seerr` StatefulSet and PVC to be ready.
2. **Do not create the public NPM proxy host or public DNS record yet.** The
   Kubernetes ingress makes the setup page reachable on the internal network
   as soon as it is deployed, so perform initialization promptly on a trusted
   network. Do not expose the setup wizard to the Internet.
3. Forward the service to your own machine, leaving the command running:

   ```sh
   kubectl -n seerr port-forward svc/seerr 5055:80
   ```

   Open `http://127.0.0.1:5055` locally. Choose Jellyfin and sign in with a
   Jellyfin administrator account. Set the Jellyfin internal URL to
   `http://jellyfin.jellyfin.svc.cluster.local:8096` and the external URL to
   `https://jellyfin.scubbo.org`. Select the movie and TV libraries and run an
   initial library scan.
4. In Settings → Services, configure both services:

   | Service | Hostname | Port | Use SSL | API key |
   | --- | --- | --- | --- | --- |
   | Radarr | `arr-stack-radarr.arr-stack.svc.cluster.local` | `7878` | No | Radarr → Settings → General |
   | Sonarr | `arr-stack-sonarr.arr-stack.svc.cluster.local` | `8989` | No | Sonarr → Settings → General |

   Use the existing API keys without copying them into Git or chat. Test each
   connection, select the existing quality profile and root folder, and mark
   each service as its default. Enable the existing-media scans. Choose
   automatic search deliberately; enabling it causes approved requests to
   initiate searches.
5. Set the application URL to `https://seer.scubbo.org`. Enable Jellyfin
   sign-in and either import the intended Jellyfin users or allow new Jellyfin
   sign-ins. Give users movie and series request permissions, set appropriate
   quotas, and do not grant administration or automatic approval by default.
   Complete the setup wizard.
6. Confirm the public settings endpoint shows initialization complete:

   ```sh
   curl --fail --silent http://127.0.0.1:5055/api/v1/settings/public
   ```

   Check that `initialized` is `true`, the administrator can sign in, and a
   normal Jellyfin user can sign in with the intended request permissions.
   Searching for existing media should show its availability. Do not create a
   new request unless a real request and potential download are intended.

## Public proxy

After initialization, follow the Seerr upstream section of the
[EC2 proxy runbook](../non-k8s-iac/aws-cloudformation/jellyfin-proxy/README.md#seerr-upstream).
Nginx Proxy Manager and Cloudflare are configured separately from this chart;
merging the PR does not create their proxy host, certificate, or DNS record.
The chart's internal ingress accepts both `seer.avril` and `seer.scubbo.org`
because NPM forwards the public hostname in the HTTP Host header.

After external HTTPS and a normal-user login work, enable
`externalTargets.seer.enabled` in `charts/uptime-monitoring/values.yaml` via a
reviewed GitOps change. Its dedicated probe validates the public certificate;
the internal ingress probe cannot verify the EC2 proxy or its certificate.

## Recovery and retirement

Back up the PVC, including the SQLite database, application settings and any
stored keys, and test restoring it to an isolated instance before depending on
it. The EC2 proxy's encrypted NPM state and certificate have separate backup
and recovery procedures in its runbook.

The existing Ombi deployment and PVC are intentionally unchanged. Its setup
is incomplete and its initial setup may be reachable on the internal network.
Review and secure or retire it separately after Seerr is verified; do not
delete its storage without checking its contents and recovery requirements.
