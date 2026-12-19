# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-19

First public release.

### Added

- Three states cycled with a left click on the tray icon: Off, Awake, and Awake even with the lid closed.
- Right-click menu.
- Settings snapshot and restore to the same power plan: on leaving state 3, on quit, at the end of the session, at the next launch after a crash, and with the `-Restore` switch.
- Detection of organisation policies that block the lid and sleep settings (state 3 is then disabled).
- Battery guard: at 10 % or less, state 3 falls back to Awake.
- English and French interface.
- Per-user installer and uninstaller, no admin rights needed.
- Release zip with SHA256 checksums and a build provenance attestation.

[Unreleased]: https://github.com/watimenace/staying-alive/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/watimenace/staying-alive/releases/tag/v1.0.0
