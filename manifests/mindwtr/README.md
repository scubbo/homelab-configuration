# Mindwtr Cloud operator runbook

This stage tests storage and recovery with synthetic data. Allow about an hour after review and NAS setup.
Cloud serves sync and capture requests. The desktop and mobile apps provide the interface.
Only an operator with port-forward permission can reach the loopback listener through Kubernetes.

| Source | Role |
|---|---|
| [Application](../../app-of-apps/mindwtr.jsonnet) | ArgoCD tracks the default branch and creates the `mindwtr` namespace. |
| [Cloud](cloud.yaml) | One writer on `epsilon` or `culex`. Mindwtr 1.4.1 stores the full account directory at `/data/cloud` on `mindwtr-data`. |
| [Backup](backup.yaml) | A suspended CronJob reads the claim on the writer node. Only restic can mount the backup destination in this job. |
| [Recovery drill](restore-test.yaml) | A manual pod restores into memory. ArgoCD excludes it. |

## 1. Review before rollout

From the repository root on the Mac, run:

```sh
bash manifests/mindwtr/test.sh
jsonnet app-of-apps/mindwtr.jsonnet
kubectl kustomize manifests/mindwtr
kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}{"\n"}'
kubectl -n argocd get application app-of-apps
```

1. Make sure that the cluster is `https://epsilon:6443`.
2. Review unrelated differences in the root application separately.
3. Make sure that `mindwtr` is unused before the first merge.
4. Review the default-deny policy and the absence of a Service, Ingress and host ports.
5. On `galactus.avril`, make sure that `k8s-user` has UID 1000 and primary GID 1000.
6. Open Storage → Pools → `high-resiliency/mindwtr-backups` → Edit Permissions.
7. Set the user and group to `k8s-user` on this dataset only.
8. Give the owner read, write and execute permissions. Clear all group and other permissions (`0700`).
9. Leave recursive changes off. If the editor shows an access control list, review it before changing permissions.
10. Export `/mnt/high-resiliency/mindwtr-backups` over NFS with write access.
11. Add only the node addresses of `epsilon` and `culex` to Authorized Hosts. Leave Authorized Networks empty.
12. Set Mapall User and Mapall Group to `k8s-user`. Leave Maproot empty.
13. Set up the [TrueNAS snapshot task](#protect-the-backup-repository) for the backup dataset.
14. Review and push the branch. Merge through the normal review process.

Mapall gives every client request on the export the same identity. Mode `0700` does not distinguish those clients.
Keep this dataset outside `manual-nfs`. The parent export there permits all hosts.

The root application can deploy on merge. Wait for ArgoCD to create `mindwtr`.
The server needs its Secret before it can start. The backup needs a separate password.

### Protect the backup repository

TrueNAS snapshots preserve the restic repository if an NFS client deletes files. They share the failure risk of the pool.
The suspended restic job specifies 03:47 Pacific time. The snapshot schedule runs independently of the job.

1. On `galactus.avril`, read the time zone under System → General.
2. Open Tasks → Periodic Snapshot Tasks → Add.
3. Select `high-resiliency/mindwtr-backups` as the dataset. Leave Recursive off.
4. Set Snapshot Lifetime to 14 days. Keep the default naming schema.
5. Choose Custom. For Pacific time, set minute `0` and hour `5` every day. For UTC, use hour `13`.
6. Select Allow Taking Empty Snapshots and Enabled. Click Submit.
7. After the first scheduled run, find the dataset under Storage → Snapshots.
8. After a successful restic backup, confirm that a later snapshot covers that backup.

An empty snapshot shows that the scheduler ran. It does not prove recovery. Complete the isolated restore in section 4.
To stop the schedule, clear Enabled on this task. Preserve the snapshots for separate review.

## 2. Set up the account

Use the password manager to generate two independent 64-character random hexadecimal values.
Save the first as the initial full token and the second as the restic password.
Use a private terminal with shell tracing and clipboard history off.
Do not paste secrets into chat, Git, commands or screenshots.

In macOS zsh, run the following once for each missing Secret:

```zsh
(
  set +x
  read -rs 'token?Initial Mindwtr token: ' || exit 1
  [[ ${#token} == 64 && "$token" != *[^0-9a-fA-F]* ]] || exit 1
  print -rn -- "$token" | kubectl -n mindwtr create secret generic mindwtr-auth --from-file=tokens=/dev/stdin
)
(
  set +x
  read -rs 'password?Separate restic password: ' || exit 1
  [[ ${#password} == 64 && "$password" != *[^0-9a-fA-F]* ]] || exit 1
  print -rn -- "$password" | kubectl -n mindwtr create secret generic mindwtr-backup --from-file=password=/dev/stdin
)
```

The server reads `MINDWTR_CLOUD_AUTH_TOKENS_FILE` at startup.
Kubernetes mounts `tokens` at `/run/auth/tokens` with mode `0440`.
The [Docker entrypoint](https://github.com/dongdongbh/Mindwtr/blob/v1.4.1/docker/cloud/entrypoint.sh) needs root to copy a token file.
The deployment runs `bun /app/server.js` directly as UID 1000.

```sh
kubectl -n argocd get application mindwtr
kubectl -n mindwtr get pvc,pods,networkpolicy,cronjob
kubectl -n mindwtr rollout status deployment/mindwtr --timeout=180s
kubectl -n mindwtr port-forward --address 127.0.0.1 deployment/mindwtr 18787:8787
```

Keep that terminal open. In another terminal, run:

```sh
curl --noproxy '*' -fsS http://127.0.0.1:18787/health
curl --noproxy '*' -fsS http://127.0.0.1:18787/ready
curl --noproxy '*' -sS -o /dev/null -w '%{http_code}\n' http://127.0.0.1:18787/v1/data
```

Expect two `ok` responses and HTTP 401. The tunnel uses the authenticated Kubernetes connection.
Use HTTP only on the local loopback address. Keep insecure connections off in the clients.

## 3. Test the live account

1. Use a private API client with a hidden token prompt. Disable redirects, logging, proxies and request history.
2. Make sure that `GET /v1/data` rejects an invalid token with 401.
3. Repeat with the initial token. Expect 200 and an empty account.
4. Create one synthetic open task and one completed task with start, due and review dates.
5. Add a small synthetic attachment. Record its checksum and the task IDs, dates and completion time privately.
6. Create a disposable capture credential with `POST /v1/capture-tokens`. Protect the one-time response.
7. Send JSON with `transcription` and a fresh UUID in `captureId` to `POST /v1/capture`.
8. Repeat the same request. Expect 201 then 200 with `replayed: true` and one Inbox record.
9. Make sure that the capture credential receives 403 for reads, edits, deletes and token creation.
10. Revoke it with `DELETE /v1/capture-tokens/:id` using the full credential. Expect 204, then 401 on reuse.

For each full client, generate a separate token. The account key is the lowercase SHA-256 of the exact initial token bytes.
Store the key privately with the initial credential. Create the account with the plain initial token before adding aliases.
Use comma-separated `TOKEN@ACCOUNTKEY` entries in the Secret. Clients receive only their own token.
Follow [token rotation](https://docs.mindwtr.app/data-sync/cloud-deployment#token-rotation) for overlap and revocation.
A plain replacement token selects a different account.

After updating the mounted Secret, change a nonsecret pod template annotation through Git to restart Cloud.
Reconnect the tunnel after the rollout. Make sure that the replacement credential returns the same data and attachment bytes.
Test rejection of the retired credential. Keep the account key for recovery.

## 4. Back up and recover

Pause client sync and other writes during the drill. A live file copy cannot guarantee consistency across multiple files.
Stop if another backup or maintenance job is active. Manual Jobs bypass the schedule lock.

Only for a fresh, empty export, initialize the repository once.
The following operator command removes the live data mount from the initialization job:

```sh
kubectl -n mindwtr create job mindwtr-init --from=cronjob/mindwtr-backup --dry-run=client -o json |
  jq '.spec.template.spec |= (
    .volumes |= map(select(.name != "data")) |
    .containers[0].volumeMounts |= map(select(.name != "data")) |
    .containers[0].args = ["restic init"]
  )' | kubectl -n mindwtr create -f -
kubectl -n mindwtr wait --for=condition=complete job/mindwtr-init --timeout=180s
```

If initialization fails, stop. Make sure that the export path and password match the intended repository.
For a manual backup, run:

```sh
job="mindwtr-backup-$(date +%s)"
kubectl -n mindwtr create job "$job" --from=cronjob/mindwtr-backup
kubectl -n mindwtr wait --for=condition=complete "job/$job" --timeout=600s
```

This job backs up all of `/data/cloud`, including attachment files and capture metadata.
It runs `restic check --read-data`. Keep all trial snapshots. The backup excludes both Kubernetes Secrets.

For the drill, keep the synthetic dataset below 256 MiB. Use the following commands after the backup succeeds:

```sh
kubectl create -f manifests/mindwtr/restore-test.yaml
kubectl -n mindwtr wait --for=condition=Ready pod/mindwtr-restore-test --timeout=300s
kubectl -n mindwtr logs mindwtr-restore-test -c restore
kubectl -n mindwtr port-forward --address 127.0.0.1 pod/mindwtr-restore-test 28787:8787
```

The drill reads the latest trial snapshot without a repository lock. It mounts the export read-only.
The server starts only after restic verifies the restore. The pod stops after 30 minutes.

1. Compare `/ready` and authenticated reads on ports `18787` and `28787`.
2. Match the original record IDs, dates, completion time, capture metadata and attachment checksum.
3. Record the snapshot ID and result. Keep server logs private.
4. Close the drill tunnel with Control-C.
5. Remove only the temporary pod with `kubectl -n mindwtr delete pod mindwtr-restore-test`.

If recovery fails, stop before personal use. Keep the live claim and snapshots.
For disaster recovery, restore a chosen snapshot to a separate empty claim with the writer stopped.
Test the recovered account in isolation. Get approval before switching claims or reconnecting clients.
Do not use Restore Backup on a connected client for the drill. It can propagate deletions.

## 5. Enable private clients after recovery

This step requires a separate reviewed change. The bootstrap policy blocks outgoing connections.
Plan for a dedicated Tailscale identity and [Serve](https://tailscale.com/docs/features/tailscale-serve) on HTTPS port 443.
Route only to `127.0.0.1:8787` inside the pod. Keep backup and drill pods isolated.
Review the minimum network permissions for the proxy. Keep the proxy identity separate from the Cloud data and tokens.

1. Confirm MagicDNS, certificate support and the exact device list with the operator.
2. Obtain approval for the [public certificate name](https://tailscale.com/docs/how-to/set-up-https-certificates). Certificate logs retain it permanently.
3. Restrict access to the approved devices. Make sure that broader grants do not admit other peers.
4. Keep Funnel, Traefik, Cloudflare and the public media proxy out of this route.
5. Test the HTTPS certificate and `/ready` from home and over cellular with Tailscale on.
6. Test denial from a disallowed peer and from cellular with Tailscale off. Send no credentials for denial tests.
7. Repeat the authentication and capture tests through HTTPS. Inspect logs for sensitive headers, bodies and responses.
8. Enter the confirmed HTTPS origin in Settings → Sync → Self-hosted. The app adds `/v1/data`.
9. After the recovery drill, enable daily backups through Git before using personal data.

Review Prometheus for readiness, restarts, memory, volume space and backup failures.
Confirm a recent successful snapshot each day. Ingress discovery cannot monitor a loopback listener.
Cloud reads tasks for merging and capture. Make sure that the NAS, cluster secrets and client disks protect stored data.

## 6. Roll back

1. Pause sync on every device. Export the open tasks, history and attachments to protected storage.
2. Return outstanding commitments to their agreed source. Make a final encrypted backup.
3. Revoke capture credentials and close any trial route. Stop port-forwards with Control-C.
4. Through Git, suspend the CronJob and set the deployment to zero replicas.
5. Make sure that no writer or manual job remains active. Confirm that the claim stays bound.
6. Retire the trial credentials. Retain the account key and restic password in protected recovery storage.
7. Review removal of the application separately. Keep the claim, namespace and backups until the owner approves deletion.

Do not delete `mindwtr-data` or its namespace. The storage class uses `Delete` and can destroy the disk.
ArgoCD honors `Prune=false,Delete=false` on the claim. This safeguard does not cover manual deletion.

References: [release](https://github.com/dongdongbh/Mindwtr/releases/tag/v1.4.1), [Cloud API](https://docs.mindwtr.app/developers/cloud-api), [capture](https://docs.mindwtr.app/power-users/capture-webhook), [backup semantics](https://docs.mindwtr.app/data-sync/backup-restore).
