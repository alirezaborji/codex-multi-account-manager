# Changelog

All notable changes are recorded here. Versions use Semantic Versioning.

## [0.1.0] - 2026-11-26

### Added
- Interactive creation, cloning, status, and removal of named CLI and GUI profiles.
- Managed CLI wrappers and Linux desktop launchers.
- Confirmations for credential cloning, profile deletion, and system package removal.
- `--help` and `--version`, usage documentation, smoke checks, and release packaging.

### Fixed
- Validate the operating system and user before creating directories.
- Exit cleanly when interactive input closes.
- Reject unsupported arguments and invalid manager paths before initialization.

[0.1.0]: https://github.com/alirezaborji/codex-multi-account-manager/releases/tag/v0.1.0
