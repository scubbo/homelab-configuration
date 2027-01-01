# Frame caption deployment

The [design](../../docs/todo/frame-caption/SPEC.md) describes the Dropbox
folders and the two Pix-Star albums. The chart starts suspended. It requires
a pinned container image before the schedule can run.

## Prepare the worker

On the Mac, follow the Dropbox instructions in `~/Code/frame-caption/README.md`.
Use the dedicated App Folder grant. Do not reuse the backup token.
Run a local scan with a disposable photo in the app folder.

In Pix-Star, link only the `published/` folder as a second album.
Enable `Auto update` for that album. After the first photo appears, add
the matching Markdown and run another scan. Make sure that the frame shows
the caption under the same filename. If either test fails, keep the job suspended.

## Install on k3s

1. In the worker repository, sign in to GHCR with Docker.
2. Publish the tested image with a unique release tag:

   ```sh
   docker buildx build --platform linux/amd64 --push -t ghcr.io/scubbo/frame-caption:<release> .
   ```

3. Make sure that the cluster can pull the package. The chart assumes public read access.
4. Set `image.digest` in `values.yaml` to the registry digest, including `sha256:`.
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
