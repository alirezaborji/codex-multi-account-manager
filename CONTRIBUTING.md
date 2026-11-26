# Contributing

Keep changes focused and describe observable behavior in pull requests. Never include authentication files, account registries, or personal profiles in an issue or commit.

Run `bash tests/smoke.sh` before submitting changes. Use a temporary home and mocked executables for account lifecycle checks. Real GUI compatibility needs a separate manual check against the installed application. Do not run deletion tests against your normal home.

## Release checklist

1. Update `VERSION`, the `VERSION` constant in `install.sh`, and `CHANGELOG.md` together.
2. Run the smoke checks and review the diff for private data.
3. Merge the reviewed changes into `main`.
4. Create and push an annotated `v0.x.x` tag matching `VERSION`.
5. The release workflow runs checks, creates a source archive and SHA-256 checksum, and publishes a GitHub release using that version's changelog section.

Use patch versions for compatible fixes and minor versions for new features or incompatible changes while the project is below 1.0. Published tags must not be moved; ship a new version to correct a release.
