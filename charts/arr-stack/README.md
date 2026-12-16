Expects a secret named `nzbget-creds`, with key `password`

# Supporting services

Sonarr, Radarr, and NzbGet do nothing in isolation - you need to hook them up to supporting services to access any data.

## Indexers

These are the services that translate search requests into sets of Usenet post addresses to be downloaded and collated.

I currently use:

* NzbPlanet
* NZBGeek

And have been advised to try:

* DrunkenSlug
* Nzb.su
* NZBFinder

## Providers

These are the services that host the actual data

I use:

* Usenetserver

And have been advised to try:

* usenet.farm

# Bazarr

Bazarr downloads subtitles for Sonarr and Radarr. It saves each subtitle file next to the video so that Jellyfin can find it.
The `arr-stack` application deploys Bazarr. The internal Ingress creates the DNS record for `bazarr.avril` through external-dns.

## Connect the libraries

After ArgoCD deploys `arr-stack`, open `https://bazarr.avril`. Enable authentication before entering integration credentials.
Enter the keys in Bazarr only. Each application shows its API key under Settings → General.

| Integration | Address | Port | SSL | Library path |
| --- | --- | --- | --- | --- |
| Sonarr | `arr-stack-sonarr` | `8989` | Off | `/data/media/tv` |
| Radarr | `arr-stack-radarr` | `7878` | Off | `/data/media/movies` |

1. Enable each integration in Bazarr and enter its address, port and API key.
2. Leave Path Mappings empty. Bazarr mounts both libraries at the same paths that Sonarr and Radarr report.
3. Test each connection before saving it.
4. Under Providers, enable a subtitle provider such as OpenSubtitles.com and enter its credentials.

## Set up English subtitles

Forced subtitles translate selected dialogue, signs or other text. They can include sign language when the audio has no speech.

1. Under Languages, add English to the Languages Filter and leave Single Language off.
2. Create a profile with two English entries. Select Forced for only one entry.
3. Leave the cutoff unset so that Bazarr searches for both tracks.
4. Under Subtitles, save files next to the video and enable Treat Embedded Subtitles as Downloaded.
5. Leave Upgrade Manually Downloaded or Translated Subtitles off.
6. Under Subtitle Processing, enable automatic audio synchronization with FFsubsync and set Concurrent Syncs to one.
7. Assign the profile to *Only Murders in the Building* first. Let Bazarr index the series before searching.
8. Make sure that Bazarr recognizes the existing `.en.forced.srt` for S01E07. Audio synchronization cannot reliably time silent signing.
9. In Jellyfin, select English (Forced) and play from 01:19. The first caption reads “Theo!”
10. Assign the profile to one movie.
11. Search for missing subtitles on another episode and the movie. Make sure that Jellyfin lists each downloaded track.
12. Set the profile as the default for both series and movies. Use Mass Edit for existing titles.

## Recovery

The 5 GiB `arr-stack-bazarr-config-iscsi-pvc` volume holds `/config`, including the database, profiles and credentials.
Before setting `bazarr.enabled` to `false`, back up `/config` to a private location outside this volume.
ArgoCD prunes the claim and the storage class deletes its volume.
Restore `/config` from the backup or repeat the setup steps. The subtitle files stay on the shared media volume.

# See also

The `gluetun-vpn` chart
