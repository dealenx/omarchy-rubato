# Contributing to Rubato

Keep the repository root installable as one Omarchy plugin. Develop in a
checkout outside the live plugins directory and use [the isolated harness](docs/testing.md)
before testing on a desktop. Preserve the MIT license and any required
third-party notices. Use synthetic media in screenshots and fixtures.

Keep policy logic independent of QML objects. Add an event trace for any
change to arbitration, command ownership or recovery behavior. Any new
automatic action needs a cancellation path, observable acknowledgement
and a test proving it cannot target a replacement player. Do not add
background polling or construct commands from metadata.

Add user-facing strings to i18n/en.json. Use plain text for external data.
Check all presets, compact layouts and a keyboard-only path. Report new
dependencies, file writes, IPC methods and network activity in the README
and security notes. Run the portable and native checks before a pull request.
