# CLAUDE.md

Guidance for working on `claudep` in this repo.

## What this is

`claudep` is a single self-contained Bash script that manages and launches isolated
[Claude Code](https://claude.com/claude-code) profiles. A "profile" is a complete
`CLAUDE_CONFIG_DIR` (its own login, settings, plugins, skills, agents, MCP, history,
per-project state). The tool lists/creates/sets/deletes profiles under
`$CLAUDE_PROFILE_DIR` and `exec`s `claude` with the chosen profile.

The entire program is **`claudep`** (one file). There is no build step.

## Layout & key facts

- `$CLAUDE_PROFILE_DIR` (default `~/.claude_profiles`) — profiles root. Each profile is
  a subdirectory used directly as `CLAUDE_CONFIG_DIR`.
- `$CLAUDE_CONFIG_DIR` — per-shell default profile path. There is **no** on-disk default
  file; `get_default` reads this env var (returning the basename only when the path is
  directly under `PROFILES_DIR`). `set`/`unset` print shell code (`export`/`unset`) on
  stdout with the full profile path, and the `shell-init` wrapper `eval`s it so the
  parent shell updates (a subprocess can't mutate its parent's environment). Bare
  `claudep` with `CLAUDE_CONFIG_DIR` unset (or set outside `PROFILES_DIR`) falls back to
  launching `$CLAUDE_CONFIG_DIR_MAIN`.
- `$CLAUDE_CONFIG_DIR_MAIN` (default `~/.claude`) — seed source for "main config".
- Launch is `exec env CLAUDE_CONFIG_DIR=<dir> claude <forwarded args>`.
- A leading `/slash-command` is forwarded as the claude prompt (an unquoted multi-word
  prompt is rejoined into one arg up to the first flag). `autoname()` then defaults a
  `-n <session-name>` for commands listed in the profile's `claudep.session-names` data
  file — only when no name was given. claudep core carries no per-skill knowledge; all of
  it lives in that per-profile file.

## Conventions

- **Bash, `set -euo pipefail`.** Keep it POSIX-friendly bash; no *required* runtime deps
  beyond `claude`. `fzf` (picker) and `jq` (`inspect`'s MCP/plugin sections, and
  `inspect --json`) are **optional** — guard their use with `command -v` and degrade
  gracefully when absent.
- **Single file.** Don't split into multiple scripts unless it grows substantially.
- **Target macOS bash 3.2 + BSD `find`.** The shebang is `/usr/bin/env bash`, which on
  macOS is bash 3.2.57 — not the GNU/bash-4 you may have on PATH. Two recurring traps:
  (1) under `set -u`, expanding an *empty* array as `"${arr[@]}"` throws `unbound
  variable` in 3.2 — always use `${arr[@]+"${arr[@]}"}`; (2) `find` is BSD `/usr/bin/find`,
  which lacks GNU-only flags like `-printf` — prefer `-exec basename {} \;` and other
  POSIX-portable primaries.
- **User-facing output goes to stderr** via the `info`/`warn`/`err`/`die` helpers, so
  that machine-readable output (e.g. `path`, `--dry-run`) stays clean on stdout.
- **Validate profile names** with `validate_name` (allow `[A-Za-z0-9._-]`, reject `/`,
  empty, `.`/`..`) before any filesystem op.
- **Dispatch:** reserved first-token words are subcommands; anything else is a launch.
  Preserve `claude` arg passthrough — args after a profile name, after `--`, or a leading
  `/slash-command` are forwarded to claude (profile names can't start with `/`).
- **`--dry-run`** must print, not execute. It is harvested only from the *leading flag
  region* (it stops at the first `--`, subcommand, profile name, or `/slash-command`), so
  claude's own flags — including `-n`/`--name` — are never swallowed. There is no `-n`
  short alias for `--dry-run` (it collided with claude's `--name`).

### Seeding rules (important)

When changing what `create` copies, edit `SEED_INCLUDE`. Rules to preserve:

- Copy config + customization: `settings*.json`, `statusline.sh`, `CLAUDE.md`,
  `mcp.json`, `.claude.json`, `env.sh`, and dirs `agents/ skills/ commands/ plugins/
  output-styles/ hooks/`. Missing entries are skipped silently.
- **Never** copy bulky/per-machine state: `projects/`, `sessions/`, `history.jsonl`,
  `file-history/`, `cache/`, `backups/`, `debug/`, `paste-cache/`, `downloads/`.
- `.credentials.json` is **never** copied implicitly — it is gated behind the `y/N`
  prompt in `seed_profile`.
- The default config dir keeps `.claude.json` at `$HOME/.claude.json` (legacy), not
  inside `~/.claude/`. The `seed_profile` fallback handles this for the main config.

## Testing

No framework — verify by running against a throwaway profiles root so real config is
never touched:

```bash
export CLAUDE_PROFILE_DIR="$(mktemp -d)/profiles"
unset CLAUDE_CONFIG_DIR

bash -n ./claudep                         # syntax check
printf '1\n'   | ./claudep create empty   # seed: empty
printf '2\nN\n'| ./claudep create main    # seed: main config, no creds
./claudep list
./claudep set empty                       # prints `export CLAUDE_CONFIG_DIR=~/.../empty`
eval "$(./claudep set empty)"             # actually set it for this shell
./claudep --dry-run                       # dry-run launch CLAUDE_CONFIG_DIR profile
CLAUDE_CONFIG_DIR= ./claudep --dry-run    # dry-run with none set -> main config
./claudep --dry-run main --resume         # dry-run + passthrough
./claudep shell-init bash                 # print the set/unset wrapper
./claudep rename empty work
printf 'y\n'   | ./claudep delete work
rm -rf "$(dirname "$CLAUDE_PROFILE_DIR")"
```

Always `bash -n ./claudep` after edits, and run a dry-run launch — never let a test
touch `~/.claude` or `~/.claude_profiles`.

Run tests with the **real runtime shell**, `/bin/bash` (3.2.57 on macOS), not a
GNU/bash-4 build that may shadow it on PATH — bash 3.2 is stricter about empty-array
expansion under `set -u`, and `find` resolves to BSD `/usr/bin/find` (no `-printf`).
Cover the no-arg launch (`./claudep` with a default set), since an empty passthrough
array is exactly what triggers the 3.2 `unbound variable` trap.

## Completions

`claudep completions [bash|zsh]` prints a completion script (embedded as heredocs in
`print_completion_bash`/`print_completion_zsh`). These embedded scripts are the **single
source of truth**; the files under `completions/` are generated from them:

```bash
./claudep completions zsh  > completions/_claudep
./claudep completions bash > completions/claudep.bash
```

After changing subcommands/flags, update the embedded heredocs, then regenerate the
`completions/` files so they stay byte-identical.

## When you change behavior

Keep docs in sync in the same change:

- New flag/subcommand → update `usage()`, the embedded completions, the regenerated
  `completions/` files, **and** `README.md`.
- New env var → update the tables in `README.md` and the "Layout & key facts" above.
- Changed seeding rules → update `SEED_INCLUDE`, the README "What gets copied" section,
  and the seeding rules above.
