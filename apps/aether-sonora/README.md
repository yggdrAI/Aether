# Aether Sonora

A music studio for this desktop: your own music files, control of the Spotify app, lyrics, visualizer and sound.

- **Super+N** opens or closes the studio, **Super+Shift+N** the mini player. Media keys work with whichever player was used last.
- In the studio: Space plays and pauses, ← → jump 5 seconds, Ctrl+← → skip, Ctrl+1 to 6 change the page, Ctrl+F searches, F fills the screen, M opens the mini player, Esc closes.
- In the terminal: `aether-sonora play | pause | next | previous | volume 0-100 | seek SECONDS | status | rescan | log`. `aether-sonora open now | library | spotify | discover | sound | look | settings` opens a page.
- In the status bar: click the song for the mini player, right-click to pause, scroll to skip, middle-click for the studio.

## Parts

| Where | What |
|---|---|
| `~/.local/lib/aether-sonora/aether_sonora/` | the service (Python): `library` files and playlists (SQLite), `player` playback, `mpris` media keys and tray, `spotify` the app over D-Bus, `spotapi` Spotify's Web API, `words` lyrics, `discover` MusicBrainz, `sound` equalizer and routing |
| `~/.local/lib/aether-sonora/aether-sonora-dsp` | sound analysis (Rust, source in `dsp/`) |
| `~/.config/quickshell/aether-sonora/` | the windows (QML) |
| `~/.config/hypr/config/aether-sonora.lua` | shortcuts and window rules |
| `~/.config/aether-sonora/config.json` | settings |
| `~/.local/state/aether-sonora/` | library, plays, queue; `spotify.cred` is the encrypted sign-in |
| `~/.cache/aether-sonora/` | covers |

`desktop.patch` holds the few lines added to the status bar, the lock screen, the choice of media player and the shortcut names.
The service speaks JSON lines on `$XDG_RUNTIME_DIR/aether-sonora.sock`, which only you can open.

## Spotify

Controlling the running Spotify app needs no sign-in. Playlists, saved music, search, devices and the queue need Spotify's Web API:
an app of your own at developer.spotify.com (Premium needed), redirect URI `http://127.0.0.1:43879/callback`, and its client ID on the Spotify page.
The sign-in runs in your browser (OAuth with PKCE, no secret). It is kept encrypted by systemd-creds for your user on this computer; where that is impossible it is not saved at all. Spotify ends every sign-in after six months.

What Spotify does not allow, and Sonora therefore does not do: lyrics for Spotify songs, a visualizer for them, analysing or mixing its music, statistics about it. Spotify also gives out no sound data. Its covers are shown unaltered, and at most three are kept while the service runs.

## Privacy

Nothing is sent anywhere by itself, except loading the cover of the Spotify song being shown. Discover sends your search words to MusicBrainz and ListenBrainz, and loads covers from the Cover Art Archive. LRCLIB (off at first) gets title, artist, album and length of a song without lyrics. Signing out of Spotify deletes the sign-in at once; nothing else from your account is stored.

## Taking it away

`./uninstall.sh` keeps playlists and settings, `./uninstall.sh all` deletes them too. Music files are never touched.
