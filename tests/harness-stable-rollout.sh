#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
branch=deploy/harness-stable
git init -q --bare -b "$branch" "$tmp/remote"
git init -q -b "$branch" "$tmp/output"
git -C "$tmp/output" remote add origin "$tmp/remote"
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.org
digest="sha256:$(printf a%.0s {1..64})"
promote() { bash scripts/promote-harness-stable.sh "$1" "$tmp/output"; }
promote "$digest"
first=$(git -C "$tmp/remote" rev-parse "$branch")
file=manifests/harness-stable/workbench.yaml
git -C "$tmp/remote" show "$branch:$file" > "$tmp/rendered"
expected="ghcr.io/scubbo/harness-stable:main@$digest"
yq eval-all -o=json -I=0 '[.]' "$tmp/rendered" | jq -e --arg image "$expected" '
  (map(.kind) | sort) == ["Deployment","PersistentVolumeClaim","Service"] and
  (map(select(.kind=="Deployment"))[0].spec.template.spec |
   (.containers + .initContainers) | length==4 and all(.[]; .image==$image)) and
  (map(select(.kind=="PersistentVolumeClaim"))[0].metadata.annotations["argocd.argoproj.io/sync-options"]=="Prune=false,Delete=false")
' >/dev/null
promote "$digest"
test "$first" = "$(git -C "$tmp/remote" rev-parse "$branch")"
if promote 'main' 2>"$tmp/error"; then exit 1; fi
grep -q 'Expected a sha256 digest' "$tmp/error"
test "$first" = "$(git -C "$tmp/remote" rev-parse "$branch")"
promote "sha256:$(printf b%.0s {1..64})"
test "$first" = "$(git -C "$tmp/remote" rev-parse "$branch^")"
