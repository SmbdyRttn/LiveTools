# Changelog

## 0.2.0

### Added

- Platform-aware browser chat rendering using the existing normalized
  platform identifier.
- Shared browser badge construction and centralized platform loading via
  `public/scheme/platform.scm`.
- Isolated KICK emote rendering in
  `public/scheme/platform/providers/kick.scm`.
- Plain-text rendering without KICK badges or emotes for unsupported platforms.
- Platform rendering regression checks for the pre-release.

### Changed

- The overlay delegates badge and content rendering to the platform layer.
- Removed the temporary synthetic test message from production startup.
- Ignore local launcher configuration and compiled launcher output; retain the
  example configuration. Apply LF enforcement only to browser Scheme files.

### Compatibility

- KICK is still the only supported live provider. No Rumble integration yet.
- The server, launcher, normalized message schema, message bus, webhook
  verification, ngrok policy and overlay configuration are unchanged from
  v0.1.1.

### Validation

- Platform-aware rendering was validated by the project author during
  development. Re-run the final release checklist on the packaged version
  before publishing; live integration tests were not run during packaging.

## 0.1.1

### Added

- Configurable launcher for the Racket server and ngrok subprocesses, with
  installation-specific paths loaded from `launch.json`.
- Local session restart and termination controls.
- Overlay reset from the settings page, including reset of the live background
  index without changing persisted configuration.
- Browser-based settings and live SSE synchronization.
- Expanded reusable Scheme browser library, including DOM, class, event, timer
  and scrolling helpers.
- Separate message content layout and expandable message boxes for longer text.

### Improved

- Both browser clients use BiwaScheme Interop 0.8.3-interop.4.
- Validated configuration updates preserve unrelated background state.
- Launcher process cleanup and restart preserve the running ngrok process
  during a managed server restart.
- Git-ready source packaging excludes local configurations, logs, backup
  files and compiled artifacts.
- Updated setup and regression-test documentation, launcher configuration
  example and browser Scheme line-ending rules.

### Validation

The development baseline was validated by the project author. Packaging
verification checked archive integrity, Git ignore rules, source/configuration
references and the unchanged production source. The full live integration
suite was not rerun during packaging.
