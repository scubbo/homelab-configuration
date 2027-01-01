# Pix-Star photo frame missed new Dropbox photos (2027-01-01)

## Cause and resolution

Dropbox held 127 JPEGs in `Public/framepics1`. The Pix-Star web album reported
`100 Photos (100% Synced with frame)`. That percentage measured delivery from
the web album to the frame. It did not measure imports from Dropbox.

The album showed `Auto update DEACTIVATED`. We enabled automatic updates and
requested an immediate import. The web album reached 127 photos while the
frame still showed 78% sync. After Jack woke the frame, the dashboard reported
`127 Photos (100% Synced with frame)`.

## Restore sync

On the Mac, use the configured `dropbox:` remote to count JPEGs in the source folder:

```sh
rclone lsjson dropbox:Public/framepics1 --files-only | jq '[.[] | select(.MimeType == "image/jpeg")] | length'
```

Compare that count with the linked album:

1. Sign in to [Pix-Star](https://www.pix-star.com/).
2. Open `View my web album` → `My Dropbox albums` → `/public/` → `Framepics1`.
3. If the button reads `Auto update DEACTIVATED`, select it once.
4. Make sure that the button reads `Auto update ACTIVATED`.
5. If the album has fewer photos than Dropbox, select `Update the album now`.
6. Allow several minutes for the import.
7. Reopen the album to refresh the count.
8. If the counts match but delivery stalls, wake the frame.
9. Reopen the album.
10. Make sure that the count matches Dropbox and the status reads `100% Synced with frame`.

The local Samba share at `smb://192.168.1.63/pixstar` exposed only `inbox/`
during this investigation. It did not list the Dropbox album. Use the web
dashboard for the album count.
