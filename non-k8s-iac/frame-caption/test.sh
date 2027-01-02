#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_STATE_HOME="$tmp/state"
remote="$tmp/FrameCaption"
mkdir -p "$remote/inbox" "$remote/published"
cp "${1:?Pass a JPEG fixture with room for a caption}" "$remote/inbox/sea.jpg"
cp "$1" "$tmp/original.jpg"
printf 'inbox: /inbox\noutput: /published\nprocessors:\n  - type: markdown-caption\n' > "$remote/pipeline.yaml"

scan() {
    local result
    result=$(bash ./sync.sh "$remote")
    [[ "$result" == "Counts(rendered=$1, published=$2, failed=0)" ]] || {
        echo "Unexpected scan result: $result" >&2
        return 1
    }
}

output="$remote/published/sea.jpg"
cache="$remote/inbox/sea.frame-cache.jpg"
caption="$remote/inbox/sea.md"
scan 1 1
cmp "$cache" "$output"
cp "$output" "$tmp/plain.jpg"
scan 0 0
echo "One sunset" > "$caption"
scan 1 1
! cmp -s "$output" "$tmp/plain.jpg" || exit 1
cp "$output" "$tmp/first.jpg"
echo "Two clouds" > "$caption"
scan 1 1
! cmp -s "$output" "$tmp/first.jpg" || exit 1
cmp "$cache" "$output"
rm "$output"
scan 0 1
cmp "$cache" "$output"
rm "$caption"
scan 1 1
cmp "$output" "$tmp/plain.jpg"
cmp "$remote/inbox/sea.jpg" "$tmp/original.jpg"
test ! -e "$remote/frame-cache.json"
rm "$remote/inbox/sea.jpg"
scan 0 0
cmp "$output" "$tmp/plain.jpg"
rm "$output"
scan 0 0
test ! -e "$output"
echo "Caption sync checks passed"
