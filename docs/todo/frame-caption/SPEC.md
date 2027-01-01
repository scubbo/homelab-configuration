# Frame caption pipeline

## Photo workflow

The job reads a dedicated [Dropbox App Folder](https://developers.dropbox.com/oauth-guide).
Pix-Star imports only `published/` as a second web album. The first album
continues to read `Public/framepics1`. The job has no access to that folder.

```text
Apps/<app name>/
  pipeline.yaml
  inbox/
    sunset.jpg
    sunset.md
    sunset.frame-cache.jpg
  published/
    sunset.jpg
```

Drop a JPEG or PNG into `inbox/`. Add a UTF-8 Markdown file with the same
stem before or after the image. The next scan publishes the photo even
without a caption. Adding, editing or removing the Markdown changes the same
published JPEG. Pix-Star controls the delay between publication and display.

The job never deletes photos. Moving the original out of the inbox leaves
the published copy on display. To retire a photo, remove the original first.
Then remove the published copy. A rename creates a separate publication.

## Configuration

The job reads `pipeline.yaml` from the app root on each run. Paths start
at the app root. The examples show the preferred settings. The
`banner_transparency` field is optional for v1.

```yaml
inbox: /inbox
output: /published
processors:
  - type: markdown-caption
    on_missing: passthrough
    format: short
    style: lower-third
    banner_colour: "#142138"
    banner_transparency: 40
```

Plain Markdown inherits the defaults. Optional YAML frontmatter overrides
individual caption fields. For example, `sunset.md` can set a different color:

```markdown
---
format: short
style: lower-third
banner_colour: "#402338"
banner_transparency: 40
---

One last swim before sundown.
```

### Banner transparency (optional for v1)

Decide during implementation based on the effort to render the actual
image in Pillow. The YAML field and mockup do not make transparency a
release requirement. If blending complicates the renderer, ship a solid
banner and defer the field. Omit it from the shipped examples in that case.

If straightforward, blend the banner into the photo before drawing the text.
Keep the text fully opaque. Default to 40% transparency (60% opacity).
Accept percentages from 0 (solid) to 100 (invisible) in the pipeline and
per-photo frontmatter.

![Landscape and portrait layout study at 40% banner transparency](lower-third.svg)

The `short` format extracts readable text from one paragraph. It keeps link
labels and emphasis text. It never fetches links, images, or HTML. The
`lower-third` style centers up to two lines of bold text across the bottom.
It measures the text against the available width. If the text cannot fit at
the minimum size, the job reports an error and keeps the last good copy.

Format and style have separate roles. A future `title-detail` format can
extract a heading and a date. A compatible style can draw those fields
without changes to Dropbox access or the pipeline. The first release
includes only `short` and `lower-third`.

## Processing and recovery

One Python command runs one scan. The same pipeline runs against local
files for previews and the official Dropbox SDK for the scheduled job.
Only the storage layer handles credentials. The pipeline processes one photo at a time:

1. Validate the YAML before any writes. Reject unknown keys, arbitrary code,
   overlapping folders and paths outside the app root.
2. List both folders without recursion. Follow Dropbox pagination. Match
   names without regard to case. Ignore generated `*.frame-cache.jpg` files.
   Reject ambiguous stems such as `sea.jpg` and `sea.png`.
3. Compare the source and Markdown revisions, pipeline settings and renderer
   version with a small cache index in the app folder. Missing Markdown
   counts as a distinct input. A later caption must invalidate an earlier
   uncaptioned result.
4. On a valid cache hit, skip all processors. If the output matches the
   cache, skip the upload too. If the output is missing, republish the cache.
5. On a miss, correct EXIF orientation and preserve the aspect ratio.
   Use Pillow to run the configured processors in order. Each accepts an
   image and read-only context and returns an image. A registry maps names
   to trusted processors shipped in the container. YAML cannot import code.
6. The caption processor draws the banner and text over the image.
   A missing or empty caption passes the image through.
   Encode the result once as a JPEG without GPS or other source metadata.
7. Replace the reserved cache JPEG beside the original. Publish the same
   bytes to the dedicated output folder. Use revision checks to detect
   concurrent writes. A later scan can recover an interrupted run.

The job treats cached JPEGs and the output folder as generated files. It
never writes to originals or Markdown. Invalid photo data or frontmatter
fails only that photo. The job reports failures, continues with other
photos and exits nonzero. Logs contain counts and error categories.
They exclude photos, captions and credentials.

## Homelab installation

The cluster runs k3s on amd64 and arm64 nodes. The existing
`dropbox-backup` job uses a separate account-wide credential.
The caption job needs no access to that credential or the NAS mirror.

1. Build the Python worker and its font into a Linux amd64 container.
   Publish it to GHCR. Pin the deployment to the tested image digest.
2. Register a dedicated Dropbox app with scoped App Folder access.
   Request only `files.metadata.read`, `files.content.read` and `files.content.write`.
3. On a trusted Mac, authorize offline access with the Dropbox SDK and PKCE.
   Keep the refresh token in a password manager. Use short-lived access tokens at runtime.
4. Create a dedicated namespace and Kubernetes Secret outside Git.
   Supply the app key and refresh token through protected files or standard input.
   Mount the Secret read-only. Restrict namespace access to trusted operators.
5. Add a local Helm chart and `app-of-apps` entry through Git review.
   Start with the CronJob suspended. Use an amd64 node selector, non-root
   user, read-only root filesystem and no Kubernetes API token.
6. Run one test with a disposable photo in the app folder. In Pix-Star,
   link only `published/` through `Import external pictures` → `Dropbox`.
   Enable `Auto update` for that album.
7. Add a caption after the first sync. Confirm that Pix-Star displays
   the revised image under the same filename. Compare the Dropbox and
   album counts before trusting `100% Synced with frame`.
8. If Pix-Star cannot see the folder or refresh the image, stop the rollout.
   Review the publishing strategy with Jack before changing permissions or albums.
9. After a successful test, enable a two-minute schedule through Git.
   Use `concurrencyPolicy: Forbid` to prevent overlapping scans.

Use Kubernetes Job status and logs to diagnose failures. After a transient
Dropbox error, the next scan retries. To rotate access, suspend the job,
revoke the Dropbox grant, authorize again and replace the Secret.
To roll back, suspend the job in Git and restore the prior image digest.
The published photos remain in Dropbox.

## Review and acceptance

Review the YAML examples and visual study with Jack before implementation.
During development, review actual rendered landscape and portrait images
before finalizing the default. Review changes to the YAML with examples.

Use real files to test caption arrival, edits, missing inputs, invalid
settings, wrapping, orientation, cache reuse and recovery.
If v1 supports transparency, test the banner blend and text opacity separately.
Test the container and rendered Helm resources before deployment.
Use the real app folder for the separate Dropbox and frame acceptance test.
