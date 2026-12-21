# Rubato

A native Omarchy media controller for people who move between music, video
and local players. Pick a session on one monitor and control it from another.
Pin a paused player to keep its controls available while something else plays.

**1.0.0-rc.3** · MIT · `io.github.nsumbadze.rubato`

![Rubato on Jade Horse with fictional media and the fallback cover](preview.png)

## Installation

Rubato targets the built-in Omarchy bar. The development baseline is Omarchy
4.6.1, Quickshell 0.3.2, Qt 6.12.1, PipeWire 1.6.12 and WirePlumber 0.5.19.
It needs a player that exports MPRIS. Some players, including mpv, may need
their own MPRIS integration.

Review the source first. Omarchy plugins run inside the desktop shell.
Once the desired revision is on the upstream default branch, install it with
Omarchy's plugin manager and choose the left bar section.

```sh
omarchy plugin add https://github.com/nsumbadze/omarchy-rubato.git --enable
```

The installer follows the remote repository. It cannot see unpublished
working-tree changes. To check a development checkout without installing
it, see [Testing](docs/testing.md).

Core playback and the mixer use the existing shell modules. Private file
history requires `/usr/bin/python3`. Optional cover processing also uses
Python GObject and GdkPixbuf 2.0. On Arch these are provided by `python`,
`python-gobject` and `gdk-pixbuf2`. Missing or rejected covers use the
built-in equalizer tile. No playerctl daemon, web API, account or extension
is required.

## Using Rubato

| Gesture | Result |
|---|---|
| Left click the label | Play or pause |
| Right click the label or left click the bar cover | Open or close the panel |
| Middle click | Mute the selected player, or next track when configured |
| Scroll the bar | Track navigation, player volume or off |
| Select a source | Change the control target without changing playback |
| Pin | Keep the selected live player until unpinned or disconnected |
| Drag the timeline | Preview locally and seek on release |
| Click Mixer | Open the per-stream mixer |
| Click the cover in the player | Open Appearance and check cover permissions |
| Swipe artwork sideways | Previous or next, when enabled |
| Click the right timestamp | Toggle remaining time and duration |
| Click … | Open Settings and access More settings |

The bar collapses when no eligible player is available. Its layout adapts
to logical screen width and the configured cap. Use **Bar → Use this display’s
layout** to tune a busy screen separately. Vertical bars use an icon.
Under **… → More settings**, Appearance offers Fusion, Native and Minimal. Choose **Appearance → Artwork →
Spotify** to allow Spotify CDN covers and safe local files. Local restricts
artwork to owned images under Music or Pictures and private Chrome or
Chromium PNGs shared through MPRIS. YouTube covers work when the browser
provides a supported image. HTTPS also allows other
public HTTPS hosts. Appearance shows cover status and offers retry on failure.
Spotify images can be reused for seven days. Turn artwork off to access
**Delete cached covers**. The panel shows only supported playback actions.
Show application in More settings uses the player's own Raise action.

**Look** changes artwork colors, light/dark appearance, compact mode, the
mixer shortcut and motion. The theme switch affects Rubato only. Choose
System in Appearance to follow Omarchy. **Controls** changes automatic
selection, timing, wheel behavior and artwork swipe. **More settings → Bar**
retains the previous left/right click choices. Set Left click to Open media
panel to use the prototype's title gesture. The default remains play/pause.

With the panel focused, press ? for help. Tab and Shift+Tab move focus.
Space activates a focused button. K toggles playback. Left/right seek,
Shift+left/right change tracks, and Home/End jump on the timeline. Up/down
and M use the player's MPRIS volume if available. They never change the
system output. Shift+M opens Mixer, P pins, S opens Players, B closes
the focused panel, and Escape backs out. Use the bar or IPC to reopen.

Select a player with its row or number key. Use the separate transport
button to control just that row. Unpin before switching. Hand off or
Shift+1/2 explicitly requests playback on a destination and pauses the
previous player only after the same destination reports playing. This
manual action works independently of automatic interruption settings and
does not grant permission to resume. Rubato waits up to two seconds for each
acknowledgement. If a start or pause remains unconfirmed, check both players
in the Players drawer. Rubato never retries a pause automatically.

Mixer sliders change the stored stream volume even when muted. Only the mute
button changes the mute flag. Player volume shortcuts stop increasing at 100%.
If the player is already above 100%, volume-down decreases it by five points.

## Shortcuts and IPC

Rubato coexists with Omarchy's media service. Stock media keys keep their
existing target and can disagree with a Rubato pin. An optional Hyprland
binding can run any of these commands. For example, bind an unused chord
to `omarchy-shell rubato toggle`. To make hardware keys follow Rubato, replace
the corresponding user-level media actions with the commands below, avoiding
a second binding for the same key. Leave output volume and mute keys alone.
Rubato does not edit bindings or claim the stock `media` IPC target.

| Command after `omarchy-shell rubato` | Purpose |
|---|---|
| `toggle`, `settings` | Open the panel or settings, including settings with no player |
| `playPause`, `play`, `pause`, `previous`, `next` | Control the selected player |
| `sourceNext`, `sourcePrevious`, `togglePin` | Manage the target |
| `cancelInterruption` | Forget automatic claims without starting playback |
| `artworkStatus` | Report a cover status code without exposing URLs, file paths or metadata |
| `status` | Return discovered, playing and paused counts only |

## Interruption and privacy

**Smart interruption, remote artwork and history start off.** Pause-only
and guarded resume are opt-in. For a recognized browser, start the source
in Rubato or choose **Play this instead** on an already playing browser.
The sustained-playback option requires confirmation because autoplay, ads
and background video can appear identical to deliberate playback.

Use **Keep paused** to cancel restoration. With more than one held source,
this cancels all claims. **Resume now** starts the indicated source and
cancels other claims. Avoid running a second focus manager. Default sink
changes cancel restoration. Some device port changes and manual actions are
invisible to MPRIS and PipeWire. Use pause-only when unexpected speaker
playback would be disruptive. Automatic ducking is unavailable in this build
because stream volume may persist across shell crashes.

Private history supports session-only recording and an optional local file.
Browser sessions are excluded by default. See [Privacy and security](SECURITY.md)
for storage, deletion and network details.

## Update or remove

```sh
omarchy plugin update io.github.nsumbadze.rubato
omarchy plugin disable io.github.nsumbadze.rubato
omarchy plugin remove io.github.nsumbadze.rubato
```

These are independent operations. Disable can remove inline preferences.
Clear history before removing if you want it deleted. Omarchy's plugin
manager does not manage Rubato's private state or cover cache.

[Architecture and compatibility](docs/architecture.md) ·
[Testing and release checks](docs/testing.md) ·
[Contributing](CONTRIBUTING.md) · [MIT license](LICENSE)
