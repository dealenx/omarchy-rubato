# Architecture and compatibility

The root manifest declares a service and a bar widget. Omarchy constructs
one Service.qml instance and provides it to each BarWidget.qml through
the built-in bar's scoped serviceFor lookup. Replacement bars can omit this
capability. There is no fallback service per screen.

The service reconciles live MPRIS objects with monotonically assigned IDs.
SessionModel.js normalizes bounded metadata and capabilities. An action
rechecks object membership, track ID and capabilities before dispatch.
The progress display samples the player's native position at 250 ms while
visible and playing. A seek uses the captured track and player on release.
There is no player polling process.

## Selection

The exact live pin takes precedence, followed by temporary explicit selection
(default 30 seconds). An established playing incumbent wins equal-priority
ties. A higher-priority challenger waits through stabilization and cooldown.
New native playback stabilizes for 600 ms and recognized browsers for
1,500 ms. Fallback order considers application priority, interactions,
playback order and service name. Metadata does not establish recency.
The initial display can use a fallback while arbitration settles.
Excluded sessions and known playerctld proxies are omitted. Restarting a
player creates a new live identity. Pins do not follow it.

## Interruption ownership

The JS engine advances on discrete snapshots and a single next-deadline
timer. A short startup settling period seeds existing players without
action. A candidate captures already-playing, eligible native victims of
equal or lower priority. Explicit handoff can override that priority.
Known browsers can trigger interruptions but are never automatic victims.
A confirmed pause requires an observed compatible state within 1,500 ms.
Confirmed claims wait for all competing playback to stop and a release
grace interval to expire. The newest valid victim resumes first. Echoes
of expected restoration do not start a new interruption.

Claims live only in memory. Lock, route changes, identity loss, track
replacement, late confirmations, conflicts and explicit cancellation
invalidate automatic actions. A silent repeated pause inside another app
cannot be detected. Browser classification uses reported identity, service
and desktop entry. MPRIS supplies neither a trusted browser tag nor a
guaranteed tab inventory. Exclude unfamiliar players when in doubt.

## Audio and screens

AudioRegistry tracks the default sink and observes candidate playback nodes
only while the mixer is open. Dynamic node properties are read after
readiness. Individual sliders validate the live object, serial and ID.
They clamp new writes to 0–100%. A unique application ID match may highlight
a row. It never authorizes automatic gain changes. The listed default device
is not proof that an individual stream is routed there.

A single shared panel owner prevents simultaneous active panels. Widget
width uses each screen's logical geometry and a conservative one-seventh
screen cap. The scoped facade exposes no exact remaining-space contract.
Very crowded or customized layouts may require a smaller cap or icon mode.
The native KeyboardPanel handles anchoring, outside clicks and focus.
Theme changes flow through Omarchy's Style and Color singletons. All presets
share the same QML control tree.

## Preferences and optional workers

The service reads its inline entry, validates schema 1 and merges individual
edits before calling updateEntryInline. Unversioned entries use defaults
for absent fields. Future schemas disable edits and automation. Worker
requests are serialized per feature. History and artwork have separate
queues and never share data. The artwork helper has one foreground request
at a time. Quickshell ColorQuantizer consumes sanitized thumbnails only.

## References

- [Omarchy shell](https://github.com/omacom/omarchy/tree/quattro/shell)
- [MPRIS Player](https://specifications.freedesktop.org/mpris-spec/latest/Player_Interface.html)
- [Quickshell MPRIS](https://quickshell.org/docs/v0.3.0/types/Quickshell.Services.Mpris/MprisPlayer/)
- [Quickshell PipeWire](https://quickshell.org/docs/v0.3.0/types/Quickshell.Services.Pipewire/PwNode/)
- [WirePlumber settings](https://pipewire.pages.freedesktop.org/wireplumber/daemon/configuration/settings.html)
