#!/usr/bin/env bash
set -euo pipefail
umask 077

remote=${1:?Pass the frame workspace}
work=${XDG_STATE_HOME:-"$HOME/.local/state"}/frame-caption
image=ghcr.io/scubbo/frame-caption@sha256:834910914df8b4a1a45eadfae586faa6e246f674407440634bbfcfcebf417bcd
mkdir -p "$work/inbox" "$work/published"
exec 9>"$work/scan.lock"
flock -n 9

# The local mirror follows Dropbox deletions. The index tracks local file revisions.
rclone sync "$remote" "$work" --checksum --local-no-set-modtime \
    --include '/pipeline.yaml' --include '/inbox/*' --include '/published/*.jpg'

status=0
docker run --rm --pull=never --network=none --read-only --cap-drop=ALL \
    --security-opt=no-new-privileges --user "$(id -u):$(id -g)" \
    --cpus=1 --memory=768m --mount "type=bind,src=$work,dst=/work" \
    "$image" --local /work || status=$?

# Exit 1 can include successful photos alongside a failed caption.
if (( status <= 1 )); then
    rclone copy "$work" "$remote" --checksum \
        --include '/inbox/*.frame-cache.jpg' --include '/published/*.jpg'
fi
exit "$status"
