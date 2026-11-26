# Codex Multi-Account Manager

[![Checks](https://github.com/alirezaborji/codex-multi-account-manager/actions/workflows/checks.yml/badge.svg)](https://github.com/alirezaborji/codex-multi-account-manager/actions/workflows/checks.yml)

A small, interactive Linux utility for managing named Codex CLI and ChatGPT desktop profiles. Create launchers such as `codex-work` and `chatgpt-personal`, copy a profile, or remove managed accounts with explicit confirmations.

This is an independent community project, unaffiliated with OpenAI. It does not create OpenAI accounts or change subscription limits.

## Requirements

- Linux, Bash 4 or newer, and standard GNU utilities.
- An existing Codex CLI and/or compatible ChatGPT desktop executable.
- A regular user account. Run the manager without `sudo`.

The manager can offer npm or APT installation when an executable is missing. Those optional operations require the relevant package manager and, for APT, a compatible configured repository.

## Get started

Download and extract an archive from [Releases](https://github.com/alirezaborji/codex-multi-account-manager/releases), review `install.sh`, then run:

```bash
bash install.sh --version
bash install.sh
```

Choose **Create account(s)**, select CLI, GUI, or both, and enter a name such as `work`. Names start with a lowercase letter and contain up to 31 lowercase letters, digits, underscores, or hyphens.

For a CLI account:

```bash
export PATH="$HOME/.local/bin:$PATH"
codex-work login
codex-work
```

For a GUI account, use the application menu entry **ChatGPT (work)** or run `chatgpt-work`. Sign in separately for each new profile. Keep the underlying application installed: generated launchers reference its executable path.

## Data and behavior

| Location | Purpose |
| --- | --- |
| `~/.local/share/codex-multi-account/accounts.tsv` | Managed account registry |
| `~/.local/share/codex-multi-account/homes/<name>` | Account-specific `CODEX_HOME` |
| `~/.local/share/codex-multi-account/gui/<name>` | GUI profile directory |
| `~/.local/bin/codex-<name>` | CLI launcher |
| `~/.local/bin/chatgpt-<name>` | GUI launcher |
| `~/.local/share/applications/chatgpt-account-<name>.desktop` | Desktop entry |

The special name `primary` uses the existing `~/.codex` directory. Other names receive a separate home. Set `CODEX_MANAGER_ROOT` to an absolute path to relocate manager state; use the same value on subsequent runs.

GUI profiles use `CODEX_ELECTRON_USER_DATA_PATH` and `--user-data-dir`. Support depends on the installed desktop application. Concurrent GUI instances and authentication isolation are experimental and must be verified with that application. Separate directories do not provide an operating-system security boundary.

## Copying and removing profiles

A configuration-only copy includes `config.toml`, `AGENTS.md`, `instructions.md`, and `skills`. Review these files: configuration and skills may themselves contain sensitive values. A full clone also copies local credentials and history after a typed confirmation; it retains the original identity until a separate login succeeds.

Close running applications before cloning or deleting their profiles. Removal requires confirmation and lets you retain profile data. Deleting the existing primary Codex home requires an additional confirmation. System package removal is a separate menu action and can affect other users.

Use one manager process at a time. The registry is a local TSV file and concurrent writes are not coordinated. Failed setup can leave partial launchers or profile directories; inspect those paths before retrying.

## Development and releases

```bash
bash tests/smoke.sh
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for development and the release checklist. Versions follow [Semantic Versioning](https://semver.org/), starting at **0.1.0**. During `0.x` development, minor releases may change behavior; patch releases contain compatible fixes. See [CHANGELOG.md](CHANGELOG.md).
