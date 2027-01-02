# Frame captions on epsilon

Put a JPEG or PNG in `Dropbox/FrameCaption/inbox/`. For a caption, add a
Markdown file with the same name except for the extension. For example,
`coast.md` supplies the caption for `coast.jpg`. The first scan can publish
the photo before the caption arrives.

The [worker](https://github.com/scubbo/frame-caption) reads
`FrameCaption/pipeline.yaml`. Keep `inbox: /inbox` and `output: /published`.
Edit `processors` to change the defaults. See the [caption examples](../../docs/todo/frame-caption/SPEC.md#configuration).
Reserve `*.frame-cache.jpg` in the inbox for the worker.

In [Pix-Star](https://www.pix-star.com/albums/list/), link only
`/framecaption/published` for this pipeline. Open the album thumbnail
to see `Auto update ACTIVATED`. The folder picker only controls linking.
The separate `Public/framepics1` album accepts photos directly.

## How it works

The `scubbo` user timer on `epsilon` runs every two minutes. The host uses
its existing `Dropbox-Obsidian:` rclone connection. This connection can
write outside `FrameCaption`. The path in the service limits which folder
the job uses. The backup job uses a separate read-only grant.

1. The host mirrors the selected Dropbox files into `~/.local/state/frame-caption/`.
   This local workspace is disposable. The cache index stays local because
   it records local file revisions.
2. Docker runs the pinned image with `--local /work`. The container mounts
   only the workspace. It has no network or Dropbox credentials.
3. The host copies the cache and published JPEGs to Dropbox. It never
   propagates local deletions to Dropbox. Pix-Star controls delivery latency.

To retire a photo, remove the source first. Then remove the published JPEG.
If only the output disappears, the next scan restores it from the cache.

## Install or restore

Run these commands as `scubbo` on `epsilon` from this directory. The host
needs Docker, rclone, `flock` and a systemd user session. User lingering
keeps the timer available after logout.

1. Make sure that `loginctl show-user scubbo -p Linger` reports `Linger=yes`.
2. Make sure that `rclone lsf Dropbox-Obsidian:FrameCaption` lists `inbox/`, `published/` and `pipeline.yaml`.
3. Pull the image pinned in the script:

   ```sh
   docker pull "$(sed -n 's/^image=//p' sync.sh)"
   ```

4. Run the local integration test with a disposable landscape JPEG:

   ```sh
   bash test.sh /absolute/path/to/fixture.jpg
   ```

5. Install the service and timer:

   ```sh
   install -Dm600 sync.sh ~/.local/lib/frame-caption/sync.sh
   mkdir -p ~/.config/systemd/user
   install -m600 frame-caption.service frame-caption.timer ~/.config/systemd/user/
   systemctl --user daemon-reload
   systemctl --user start frame-caption.service
   journalctl --user -u frame-caption.service -n 10
   ```

6. Confirm that a new photo and then its late caption reach the frame.
7. Enable the timer:

   ```sh
   systemctl --user enable --now frame-caption.timer
   systemctl --user list-timers frame-caption.timer
   ```

## Troubleshooting

Inspect `journalctl --user -u frame-caption.service` for the last scan.
An unchanged workspace reports `Counts(rendered=0, published=0, failed=0)`.
If a photo fails, the service reports failure after it uploads the successful photos.

If Dropbox shows the correct JPEG, compare it with the Pix-Star album
thumbnail and the frame display. The [sync percentage](../../agentic-investigations/2027-01-01-pix-star-dropbox-sync.md)
only measures delivery from the web album. An edit can leave the photo count unchanged.

To pause scans, run `systemctl --user disable --now frame-caption.timer`.
Wait for an active service run to finish before changing the files.
Keep the Kubernetes CronJob suspended to prevent a second writer.
