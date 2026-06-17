# claudep

A tiny profile launcher/manager for [Claude Code](https://claude.com/claude-code).

Each Claude Code config lives under a `CLAUDE_CONFIG_DIR` (default `~/.claude`) and
holds its own login, settings, plugins, skills, agents, MCP servers, history, and
per-project state. `claudep` lets you keep **multiple isolated profiles** — separate
logins and/or separate setups — and pick one with an `fzf` picker when you start Claude.

```
$ claudep
┌ claude profile> ───────────────────────────┐
│ * work        login: present                │
│   personal    login: present                │
│   scratch     login: NONE (will prompt)     │
└─────────────────────────────────────────────┘
enter = launch
```

## Requirements

- `bash`
- [`fzf`](https://github.com/junegunn/fzf) — for the interactive picker (optional; you
  can always launch a profile by name without it)
- [`jq`](https://jqlang.github.io/jq/) — for the MCP/plugin sections of `claudep inspect`
  (optional; required only for `inspect --json`)
- `claude` — the Claude Code CLI, on your `PATH`

## Install

It's a single script. Drop it on your `PATH`:

```bash
git clone <this-repo> ~/repos/claudep
ln -s ~/repos/claudep/claudep ~/.local/bin/claudep   # symlink keeps it updatable
# or: cp ~/repos/claudep/claudep ~/.local/bin/claudep
```

(Rename the file/symlink if you'd rather invoke it as something else.)

### Shell integration (recommended)

The default profile is per-shell, held in `$CLAUDE_PROFILE`. Because a subprocess can't
change its parent shell's environment, `claudep set`/`unset` only *print* the
`export`/`unset` line — a small wrapper function evaluates it so your current shell
actually updates. Add this to your `~/.zshrc` or `~/.bashrc`:

```bash
eval "$(claudep shell-init)"
```

Then open a new shell (or `exec $SHELL`), and `claudep set <name>` / `claudep unset`
will update `$CLAUDE_PROFILE` live. Without the wrapper everything still works — you'd
just run `eval "$(claudep set <name>)"` yourself, or `export CLAUDE_PROFILE=<name>`
directly. (`claudep shell-init [bash|zsh]` accepts an explicit shell; the wrapper text
is identical for both.)

### Shell completion

`claudep` can print its own completion for **zsh** or **bash** — it completes
subcommands, flags, and your live profile names (read from `$CLAUDE_PROFILE_DIR`).
`claudep completions` with no argument detects the shell from `$SHELL`.

**zsh** — write it onto your `$fpath`:

```bash
mkdir -p ~/.zsh/completions
claudep completions zsh > ~/.zsh/completions/_claudep
```

and in `~/.zshrc`, before `compinit`:

```zsh
fpath=(~/.zsh/completions $fpath)
autoload -Uz compinit && compinit
```

**bash** — source it from `~/.bashrc`:

```bash
source <(claudep completions bash)
```

or write it into a bash-completion dir (loaded on demand):

```bash
claudep completions bash > ~/.local/share/bash-completion/completions/claudep
```

> The same scripts are also committed under `completions/` for browsing or for
> package managers; they're generated from `claudep completions` output.

## Usage

### Launch

```bash
claudep                  # launch $CLAUDE_PROFILE, or the main config if it's unset
claudep <name>           # launch a specific profile
claudep -p, --pick       # always open the fzf picker, then launch
claudep <name> --resume  # extra args are forwarded to claude
claudep -- <args>        # everything after -- is forwarded to claude
claudep -n, --dry-run    # print the command instead of launching (handy for testing)
```

### Manage

```bash
claudep create|new <name>      # create a profile (prompts for a seed source)
claudep set <name>             # set this shell's default profile (CLAUDE_PROFILE)
claudep unset                  # clear this shell's default profile
claudep list|ls                # list profiles ( * = default, -> = active )
claudep delete|rm <name>       # delete a profile (asks to confirm)
claudep rename|mv <old> <new>  # rename a profile
claudep current                # show the active/default profile
claudep path [<name>]          # print a profile's directory (default if omitted)
claudep inspect [<name>]       # list a profile's skills, agents, MCP servers, plugins
claudep shell-init [SHELL]     # print the shell wrapper that powers set/unset
claudep help                   # full help
```

### Inspecting a profile

`claudep inspect [<name>]` shows what a profile has installed — skills, agents, MCP
servers, and plugins (defaults to `$CLAUDE_PROFILE` like `path`):

```bash
claudep inspect work                   # human-readable summary
claudep inspect work --json            # structured JSON (for scripting)
claudep inspect work --expand-plugins  # also list skills/agents each plugin provides
```

Skills and agents are read straight from the profile dir (`skills/`, `agents/`). MCP
servers and plugins live in JSON, so those sections use [`jq`](https://jqlang.github.io/jq/)
when it's available — without `jq`, the human view notes it and `--json` errors out.

### Default profile (per shell)

The default profile is **per-shell**, held in the `CLAUDE_PROFILE` environment
variable — so different terminals can default to different profiles at once. Because a
subprocess can't change its parent shell's environment, `set`/`unset` work through a
small shell wrapper. Add this to your `~/.bashrc` or `~/.zshrc`:

```bash
eval "$(claudep shell-init)"
```

Then `claudep set <name>` and `claudep unset` update `CLAUDE_PROFILE` in your current
shell. Without the wrapper, `claudep set <name>` just prints `export CLAUDE_PROFILE=<name>`
for you to `eval` or copy. Running bare `claudep` with `CLAUDE_PROFILE` unset launches the
main config (`~/.claude`).

### Creating a profile

`create` asks what to seed the new profile from:

1. **empty** — a bare dir; Claude runs its normal login/onboarding on first launch.
2. **main config** — copies your `~/.claude` setup (see below).
3. **clone a profile** — copies an existing profile.

When seeding from an existing config, it asks whether to copy the login
(`.credentials.json`):

- **No** (default) → the new profile logs in separately. Good for juggling **separate
  accounts**.
- **Yes** → the new profile reuses the same login immediately. Good for the **same
  account with different settings**.

#### What gets copied when seeding

Copied (when present): `settings.json`, `settings.local.json`, `statusline.sh`,
`CLAUDE.md`, `mcp.json`, `.claude.json`, and the customization dirs `agents/`,
`skills/`, `commands/`, `plugins/`, `output-styles/`, `hooks/`.

**Not** copied: `.credentials.json` (prompted separately), and bulky/per-machine state
— `projects/`, `sessions/`, `history.jsonl`, `file-history/`, `cache/`, `backups/`,
`debug/`, `paste-cache/`, `downloads/`.

> Note: for the *default* config dir, Claude stores `.claude.json` at `~/.claude.json`
> (legacy location) rather than inside `~/.claude/`. `claudep` picks it up from there
> when you seed from the main config.

## How it works

- Profiles live under `$CLAUDE_PROFILE_DIR` (default `~/.claude_profiles`); each profile
  is a subdirectory used directly as `CLAUDE_CONFIG_DIR`.
- The default profile is per-shell, held in the `CLAUDE_PROFILE` env var (see above);
  there's no shared on-disk default, so each terminal can run a different profile.
- Launching runs: `exec env CLAUDE_CONFIG_DIR=<profile dir> claude <forwarded args>`.

## Configuration

| Variable                 | Default              | Purpose                                  |
| ------------------------ | -------------------- | ---------------------------------------- |
| `CLAUDE_PROFILE`         | _(unset)_            | Default profile name for the current shell |
| `CLAUDE_PROFILE_DIR`     | `~/.claude_profiles` | Where profiles are stored                |
| `CLAUDE_CONFIG_DIR_MAIN` | `~/.claude`          | Seed source for "main config"            |

## License

MIT
