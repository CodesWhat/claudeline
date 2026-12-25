# Contributing

Thanks for your interest in claudeline.

## Development setup

```bash
git clone https://github.com/CodesWhat/claudeline.git
cd claudeline
```

Dependencies: `bash` (3.2+), `jq`, `git`, `perl` (5.14+).

## Running tests

```bash
for f in tests/*.sh; do bash "$f" || exit 1; done
```

## Linting

```bash
shellcheck -x -e SC2034 -S warning statusline.sh lib/statusline_themes.sh lib/statusline_display.sh lib/statusline_usage.sh install.sh uninstall.sh scripts/*.sh
```

## Install checksums

`install.sh` holds a SHA-256 hash for each file it downloads. If you change one of those files, update its hash and check it:

```bash
bash scripts/check-install-checksums.sh
```

CI runs the tests, the lint and this check on macOS and Linux. Changes to `main` go through a pull request.

## Commit style

Conventional Commits, no emoji: `<type>(scope): <description>`

Scope is optional. Mark breaking changes with `!` before the colon (e.g. `feat(cli)!: drop legacy flag`) or a `BREAKING CHANGE:` footer.

| Type | Usage |
|------|-------|
| feat | New features |
| fix | Bug fixes (including security fixes) |
| refactor | Refactoring |
| perf | Performance improvements |
| docs | Documentation |
| test | Tests |
| build | Dependency/build changes |
| ci | CI/deploy changes |
| chore | Config and other maintenance |
| style | Formatting |
| revert | Reverting a previous commit |
