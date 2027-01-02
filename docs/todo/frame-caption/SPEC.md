# Frame caption pipeline

## Photo workflow

The host syncs the ordinary `FrameCaption` folder in Dropbox.
Pix-Star imports only `published/` as a second web album. The first album
continues to read `Public/framepics1`. Only the host runs rclone.

```text
Dropbox/FrameCaption/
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

The worker reads `pipeline.yaml` from the workspace root on each run.
The host syncs `inbox/` and `published/`. Keep those folder names in
the configuration.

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

### Banner transparency

Transparency was optional for v1. Pillow supported the blend in one
drawing operation. The banner defaults to 40% transparency (60% opacity).
The text stays opaque. The pipeline and per-photo frontmatter accept
percentages from 0 (solid) to 100 (invisible).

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

The `epsilon` timer runs the same local pipeline as the preview command.
The host downloads the inputs and existing JPEGs before each scan.
The pipeline processes one photo at a time:

1. Validate the YAML before any writes. Reject unknown keys, arbitrary code,
   overlapping folders and paths outside the app root.
2. List both folders without recursion. Match
   names without regard to case. Ignore generated `*.frame-cache.jpg` files.
   Reject ambiguous stems such as `sea.jpg` and `sea.png`.
3. Compare the source and Markdown revisions, pipeline settings and renderer
   version with a small cache index on the host. Missing Markdown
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

Use the [epsilon installation and recovery guide](../../../non-k8s-iac/frame-caption/).
The existing `Dropbox-Obsidian:` connection on `epsilon` can read and
write the project folder. The backup grant cannot write to Dropbox.
The host timer avoids a second app registration. The container runs
without network access or Dropbox credentials. The k3s CronJob stays suspended.

## Review and acceptance

Review the YAML examples and visual study with Jack before implementation.
During development, review actual rendered landscape and portrait images
before finalizing the default. Review changes to the YAML with examples.

Use real files to test caption arrival, edits, missing inputs, invalid
settings, wrapping, orientation, cache reuse and recovery.
Test the banner blend and text opacity separately.
Test the container and timer with disposable files before deployment.
Use a real photo in `FrameCaption/inbox` for the Dropbox and frame test.
After the first sync, add a caption. Make sure that the frame displays
the revised image under the same filename before enabling the timer.
