#!/usr/bin/env bash
set -euo pipefail
digest=${1:?Supply the tested image digest}
output=${2:?Supply the deployment branch checkout}
if [[ ! $digest =~ ^sha256:[0-9a-f]{64}$ ]]; then
  echo "Expected a sha256 digest" >&2
  exit 1
fi
branch=deploy/harness-stable
[[ $(git -C "$output" symbolic-ref --short HEAD) == "$branch" ]]
[[ -z $(git -C "$output" status --porcelain) ]]
dir=manifests/harness-stable
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R "$dir" "$tmp/base"
cat > "$tmp/kustomization.yaml" <<EOF
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources: [base]
images:
  - name: ghcr.io/scubbo/harness-stable
    newTag: main
    digest: $digest
EOF
kubectl kustomize "$tmp" > "$tmp/rendered"
mkdir -p "$output/$dir"
cp "$tmp/rendered" "$output/$dir/workbench.yaml"
git -C "$output" add -- "$dir/workbench.yaml"
if git -C "$output" diff --cached --quiet; then
  echo "Deployment already matches $digest"
  exit 0
fi
git -C "$output" commit -m "Deploy Harness Stable $digest"
git -C "$output" push origin "HEAD:refs/heads/$branch"
