# Rubato

![Rubato playing Northern Lines in the Omarchy bar](preview.png)

A media controller and mixer for the Omarchy bar. Keep Spotify pinned while
you browse, hand playback over to a video, or turn down one application
without touching the others.

- **Players.** Pick which player the bar controls. Pin a paused player to
  keep it there even when something else starts playing.
- **Hand off.** Start the video first. Once the browser reports it's playing,
  Rubato pauses the music.
- **Mixer.** Adjust or mute individual PipeWire streams. Moving a muted
  slider leaves it muted.
- **Smart interruption.** Pause background music when another player starts.
  Optionally resume it when the interruption ends. Off by default.
- **Displays.** Use full controls at your desk and a compact label on the
  laptop. Both bars control the same player.
- **Appearance.** Fusion, Native or Minimal. Follow the Omarchy theme or
  take colors from the cover.

## Install

**1.0.0-rc.3 is in testing.** This command installs the repository's default
branch. It won't pick up an unpublished development build.

```sh
omarchy plugin add https://github.com/nsumbadze/omarchy-rubato.git --enable
```

Choose a bar section when prompted. Rubato runs inside the Omarchy shell
alongside the built-in media service. It leaves your media keys alone.

Developed on Omarchy 4.6.1 with the built-in bar. Start a player that
exposes MPRIS, such as Spotify or VLC. Some players, including mpv, may
need their own MPRIS integration.

Playback and the mixer use the shell's existing modules. On Arch, local
history needs `python`. Covers also need `python-gobject` and `gdk-pixbuf2`.
No Spotify credentials, browser extension or playerctl daemon required.

## Use

**Right-click the track title** to open Rubato. Left-click to play or
pause. The bar hides when there are no eligible players. You can still
open settings with `omarchy-shell rubato settings`.

| Gesture | Action |
| --- | --- |
| Click the cover in the bar | Open or close the panel |
| Middle-click the bar widget | Mute the player, or skip to the next track if configured |
| Scroll over the widget | Change tracks by default, optionally adjust player volume or do nothing |
| Drag the timeline | Preview the position and seek on release |
| Click the right timestamp | Switch between time remaining and total duration |
| Click the cover in the panel | Open Appearance |
| Swipe the cover sideways | Previous or next track, when enabled |
| Click **…** | Open settings |

### Switch players

<p align="center">
  <img src="docs/players.png" width="420" alt="Players drawer with Harmonic playing, Chromium paused and a button to play Chromium and pause Harmonic">
</p>

Open **Players**. Click a row to select it without changing playback.
The play or pause button beside a row controls just that player. Unpin
before switching.

To move from music to a tutorial in one click, choose **Play Chromium &
pause Harmonic** in the example above. Rubato waits up to two seconds for
each player to confirm its part. If either step times out, check both
rows. Rubato won't retry the pause or automatically restart the music
after a manual handoff.

### Smart interruption

Choose pause only or automatic resume under **… → More settings → Smart
interruption**. For a browser, start playback from Rubato or choose **Play
this instead** on a video that's already playing. Automatic triggering
after sustained browser playback is optional. Ads, autoplay and background
tabs can look the same as a video you started yourself.

**Keep paused** cancels all pending resumes. **Resume now** starts the
indicated player and cancels the rest. Changing the default output cancels
automatic resume. Some headphone switches and manual actions are invisible
to Rubato, so use pause only if unexpected speaker playback would be a
problem. Avoid running a second audio focus manager.

Automatic ducking is unavailable because a lowered stream volume can
persist after a shell crash.

## Keys

These work while the panel has focus. Press **?** for the shortcut guide.

| Key | Action |
| --- | --- |
| Tab / Shift+Tab, Space | Move focus and activate the focused button |
| K | Play or pause |
| Home / End | Jump to the start or end of the focused timeline |
| ← / →, Shift+← / Shift+→ | Seek, or change tracks with Shift |
| ↑ / ↓, M | Adjust or mute player volume when supported |
| Shift+M | Toggle Mixer when enabled |
| S, P | Toggle Players, pin or unpin |
| 1–9 | Select a player |
| Shift+1 / Shift+2 | Hand off to the first or second player |
| Esc, B | Go back, or dismiss the focused panel with B |

Player volume keys leave the system output alone. They stop increasing
volume at 100%. If a player is already above 100%, volume down reduces
it by five percentage points at a time.

## Settings

Open **…** for **Look** and **Controls**, or **More settings** for all options.

- **Appearance.** Fusion is the default. Choose System to follow Omarchy.
  Light and Dark affect Rubato alone. Choose Dynamic for artwork colors.
- **Bar.** Set click actions and maximum width. Choose **Use this display’s
  layout** to change one monitor. Vertical bars use an icon.
- **Session priority.** Give a player priority or exclude an application.
  **Show application** in More settings raises the selected player when supported.
- **History and privacy.** Off by default. Keep it for the session or opt into a private
  local file. Browsers are excluded by default. History stays on your machine.

### Covers

Click the cover or equalizer tile to see the current permission and retry
a failed load. Remote covers are off by default.

| Artwork | What Rubato can load |
| --- | --- |
| Off | Show the equalizer tile |
| Local | Owned images under Music or Pictures and supported temporary Chrome or Chromium PNGs |
| Spotify | Local images and Spotify cover URLs on `i.scdn.co` |
| HTTPS | Local images and player-supplied covers on public HTTPS hosts |

For Spotify, choose **Spotify** and confirm. For YouTube, the browser
must provide a supported image. HTTPS lets a player direct requests to
other hosts, which can learn your IP address and track choice.

Spotify covers can be reused for seven days. Thumbnails may remain even
with history off. Choose **Off → Delete cached covers** to clear them.
See [Privacy and security](SECURITY.md) for file locations and safeguards.

## Commands

```sh
omarchy-shell rubato toggle
omarchy-shell rubato settings
omarchy-shell rubato status
```

| After `omarchy-shell rubato` | Action |
| --- | --- |
| `toggle`, `settings` | Toggle the panel or open settings |
| `playPause`, `play`, `pause`, `previous`, `next` | Control the selected player |
| `sourceNext`, `sourcePrevious`, `togglePin` | Switch players or toggle the pin |
| `cancelInterruption` | Cancel pending resumes without starting playback |
| `artworkStatus` | Show cover status without URLs, paths or metadata |
| `status` | Count discovered, playing and paused sessions |

Stock media keys can target a different player from the one you've pinned.
Bind an unused Hyprland shortcut to `omarchy-shell rubato toggle` to open
the panel. To have media keys follow the pin, replace the corresponding
user bindings instead of adding duplicates. Leave system volume and mute
bindings alone.

## Update or remove

For a standard installation, run just the command you need. Disabling
can remove inline preferences. Clear history and cached covers in Rubato
before removal if you want those files deleted too.

```sh
omarchy plugin update io.github.nsumbadze.rubato
omarchy plugin disable io.github.nsumbadze.rubato
omarchy plugin remove io.github.nsumbadze.rubato
```

## Development

```sh
node --test tests/*.test.mjs
/usr/bin/python3 -B tests/private_io_test.py
bash tests/lint.sh
bash tests/smoke.sh
```

See [Testing](docs/testing.md) for isolated QML renders, MPRIS and
PipeWire tests, performance measurements and open release checks.
[Architecture](docs/architecture.md) covers the shared service and
player selection. [Contributing](CONTRIBUTING.md) explains how to submit changes.

## License

[MIT](LICENSE)
