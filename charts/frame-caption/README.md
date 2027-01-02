# Frame caption deployment

The [epsilon timer](../../non-k8s-iac/frame-caption/) runs the homelab
pipeline. Keep this chart suspended. The steps below apply only to a
separate deployment with a dedicated Dropbox App Folder.

The [design](../../docs/todo/frame-caption/SPEC.md) describes the Dropbox
folders and the two Pix-Star albums. The chart starts suspended. It requires
a pinned container image before the schedule can run.

## Prepare the worker

On the Mac, follow the [Dropbox setup instructions](https://github.com/scubbo/frame-caption#dropbox).
Use the dedicated App Folder grant. Do not reuse the backup token.
Run a local scan with a disposable photo in the app folder.

In Pix-Star, link only the `published/` folder as a second album.
Enable `Auto update` for that album. After the first photo appears, add
the matching Markdown and run another scan. Make sure that the frame shows
the caption under the same filename. If either test fails, keep the job suspended.

## Install on k3s

1. Open the [Publish image workflow](https://github.com/scubbo/frame-caption/actions/workflows/image.yml) for the intended worker commit on `main`.
2. Make sure that the build, tests and publication succeeded.
3. Copy the `sha256:` digest from the `Publish to GitHub Container Registry` step into `image.digest` in `values.yaml`.
4. Make sure that the [container package](https://github.com/scubbo/frame-caption/pkgs/container/frame-caption) allows public pulls.
5. Submit the suspended chart and app definition for Git review.
6. After ArgoCD creates the namespace, make sure that `kubectl` points at the homelab:

   ```sh
   kubectl config current-context
   ```

7. As the operator, provision the Secret once from the private files on the Mac:

   ```sh
   kubectl -n frame-caption create secret generic frame-caption-dropbox \
     --from-file=app-key="$HOME/.frame-caption-auth/app-key" \
     --from-file=refresh-token="$HOME/.frame-caption-auth/refresh-token"
   ```

8. Set `suspend: false` through Git review. Allow up to two minutes for the first scheduled run.
9. Inspect the Job and its counts:

   ```sh
   kubectl -n frame-caption get jobs
   kubectl -n frame-caption logs job/<job-name>
   ```

An unchanged inbox reports `Counts(rendered=0, published=0, failed=0)`.
The next run retries failed photos. A scan failure can indicate invalid YAML,
missing directories or a revoked grant.

## Recovery

Suspend the schedule through Git. Wait for active Jobs to finish.
For a software rollback, restore the prior image digest. For credential
rotation, revoke access in Dropbox and repeat authorization into an unused
private directory. Replace the Secret from the two new files before resuming.
Keep tokens out of Git, shell arguments and logs.
