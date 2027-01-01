# Jellyfin playback stalled on the public route (2026-12-31)

Firefox used `jellyfin.scubbo.org` from the same public IP address as the home router. Video traveled from home to the EC2 proxy and back. The stream needed about 11 Mbps, but two transfers fell behind playback. The logs did not isolate the exact network link that slowed down.

## Evidence (UTC)

FFmpeg wrote segment 172 at 21:41:16. Traefik received the request at 21:41:30 and took 27.3 seconds to send 6 seconds of video. The transfer averaged 2.2 Mbps. Segment 174 held 3.3 seconds of video. Traefik took 9.5 seconds to send it, and the proxy logged completion about 28 seconds after the request started.

Both requests returned HTTP 200. The player advanced only half a second in 16 seconds near 17:32. FFmpeg finished at 32 times playback speed and exited successfully. A separate decode of segments 171 through 176 found no errors.

## Initial workaround

The player switched to 4 Mbps. After startup, Traefik served segments 355 through 365 in 61 to 85 milliseconds each. Firefox reported a stop at 17:55. The local web interface at `http://jellyfin.avril/web/` responded in 14 milliseconds and bypassed EC2.

One separate `/socket` request returned HTTP 404. The logs did not tie that request to the affected player.

## Public proxy failure and repair

The EC2 proxy wrote video responses to `/var/cache/nginx/proxy_temp` on the root disk. Two simultaneous streams held 1.28 GB in temporary files. Between 21:41:14 and 21:45:31, Nginx logged seven `No space left on device` errors on concurrent video requests. The errors affected other requests, not the stalled segment itself.

The public test fetched twelve 8 MiB responses from `/Playback/BitrateTest` over one HTTPS connection. One took 18.88 seconds against a six-second deadline. A separate 32 MiB range from the episode timed out after 55 seconds.

At 21:46:43, the proxy loaded [server_proxy.conf](../non-k8s-iac/aws-cloudformation/jellyfin-proxy/server_proxy.conf) after `nginx -t` passed. The shared setting prevented uncached responses from spilling to disk. Both Jellyfin and Seerr returned HTTP 200. During the first retest one response took 20.65 seconds. A worker that still served existing requests logged a disk error at 21:47:24.

After the temporary files stopped growing, all twelve public transfers finished within 1.56 seconds each. The 32 MiB range completed in 19.68 seconds. A concurrent test fetched twelve 8 MiB ranges from the episode alongside an 80 MiB download capped at 2 MiB/s. All ranges returned HTTP 206 with the expected byte counts. The slowest 8 MiB range took 1.62 seconds.

At 21:49:20, the previous worker still held 837 MB for an active request. No further disk errors or temporary file warnings appeared after 21:47:24. The tests measured the public route, not playback in Firefox.
