# AGENTS

- Keep all repository documentation, code comments, and commit messages in English.
- Never commit personal Steam account IDs, match IDs, local replay titles, local usernames/paths, or `.dat` backups. Use synthetic fixtures in `Tests/`.
- Local verification:
  1. Run `swift test`.
  2. Build and install Release via `bash scripts/build-and-install.sh` (installs to `~/Applications/Dota 2 Replay Pass.app` and unregisters temporary staging bundles from LaunchServices).
  3. Keep any temporary verification screenshots or logs under `/tmp` and remove them immediately after verification.
