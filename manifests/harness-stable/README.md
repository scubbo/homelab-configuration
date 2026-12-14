# Harness Stable

This directory on `main` is the reviewed base for the Deployment, internal Service and volume claim. Argo CD reads the rendered `workbench.yaml` at the same path on `deploy/harness-stable`. That branch contains only this app's generated resources.

## Automatic image updates

After an application merge passes its tests, the publisher builds both CPU architectures, promotes the image index to `ghcr.io/scubbo/harness-stable:main`, and dispatches the [homelab promotion workflow](../../.github/workflows/harness-stable.yml) on `main` via GitHub's API. Each event resolves the current registry digest, so a repeated or late notification does not replay an outdated image. Changes to the base or promotion code on `main` also trigger reconciliation. A failed build or registry lookup leaves the prior deployment in place.

The workflow renders the reviewed base with the verified index digest, then commits to `deploy/harness-stable` only when the resulting workload differs. Argo reconciles that commit; the pods use the digest rather than relying on a mutable tag. GitHub Actions uses this repository's job token. The deployment branch is a production input: trust its writers as deployers. Edit the base on reviewed `main`; manual edits to the generated file will be replaced. The cluster needs neither GitHub credentials for this app nor access to the private chart.

For a rollback, find the last working `sha256:…` in the deployment branch history. Change `IMAGE_REF` in the promotion workflow from `main` to that digest via a PR. Merging the pin triggers promotion and holds that version across subsequent events. Restore `main` through review to resume continuous updates.

To diagnose a stalled update, compare the publisher's `notify` job, the homelab promotion run, the `deploy/harness-stable` commit, and the revision and health of the `harness-stable` Argo application. A successful dispatch means GitHub accepted the event. If delivery or promotion failed, rerun the failed job or run `gh workflow run harness-stable.yml -R scubbo/homelab-configuration --ref main` to reconcile the current image.

## Reproduce the reviewed base manifests

From the repository root, using Helm 3:

```sh
(
  set -eu
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  chart=harness-stable-0.3.2.tgz
  gh release download v0.3.1 --repo scubbo/harness-stable --pattern "$chart" --dir "$tmp"
  (cd "$tmp" && printf '%s  %s\n' a88bf4d3741782c8ffe5e90b5420e143213da4c38b9bd9b4a30686de1f69342b "$chart" | sha256sum -c -)
  helm template harness-stable "$tmp/$chart" --namespace harness-stable --skip-tests \
    --set-string 'image.tag=0.3.1@sha256:7fcb69eca75d3ad6e8cae061ceda6d77badd7db038b86bcdf093cf93dbd5a6a1' \
    --set-string persistence.storageClassName=freenas-iscsi-csi > "$tmp/workbench.yaml"
  git stripspace < "$tmp/workbench.yaml" > manifests/harness-stable/workbench.yaml
)
kubectl kustomize manifests/harness-stable |
  kubectl --context default -n harness-stable apply --dry-run=server -f -
```

The claim survives Argo pruning and application deletion. It contains the Board, conversations, configuration, and worker state. Take a storage-consistent snapshot or stop the workload before copying SQLite data. The Kubernetes Secret `harness-stable` in the same namespace supplies `gateway-key`, `admin-token`, and `service-token`.

## Verify after Argo syncs

```sh
kubectl --context default -n harness-stable rollout status deployment/harness-stable
kubectl --context default -n harness-stable port-forward svc/harness-stable 8080:80
```

Open `http://localhost:8080` and sign in with the operator token. Send `ask Eval creator | Give one observable test for an empty form`. Verify that Activity contains a completed assignment, the worker's reply, and its delivery receipt. This exercises Vercel AI Gateway; `roster` alone does not.
