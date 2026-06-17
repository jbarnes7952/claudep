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
- `claude` — the Claude Code CLI, on your `PATH`

## Install

It's a single script. Drop it on your `PATH`:

```bash
git clone <this-repo> ~/repos/claudep
ln -s ~/repos/claudep/claudep ~/.local/bin/claudep   # symlink keeps it updatable
# or: cp ~/repos/claudep/claudep ~/.local/bin/claudep
```

(Rename the file/symlink if you'd rather invoke it as something else.)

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
claudep                  # launch the default profile, or open the picker if none is set
claudep <name>           # launch a specific profile
claudep -p, --pick       # always open the fzf picker, then launch
claudep <name> --resume  # extra args are forwarded to claude
claudep -- <args>        # everything after -- is forwarded to claude
claudep -n, --dry-run    # print the command instead of launching (handy for testing)
```

### Manage

```bash
claudep create|new <name>      # create a profile (prompts for a seed source)
claudep set <name>             # set the default profile
claudep unset                  # clear the default profile
claudep list|ls                # list profiles ( * = default, -> = active )
claudep delete|rm <name>       # delete a profile (asks to confirm)
claudep rename|mv <old> <new>  # rename a profile
claudep current                # show the active/default profile
claudep path [<name>]          # print a profile's directory (default if omitted)
claudep help                   # full help
```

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
- The default profile is recorded in `$CLAUDE_PROFILE_DIR/.default` (a one-line file).
- Launching runs: `exec env CLAUDE_CONFIG_DIR=<profile dir> claude <forwarded args>`.

## Configuration

| Variable                 | Default              | Purpose                          |
| ------------------------ | -------------------- | -------------------------------- |
| `CLAUDE_PROFILE_DIR`     | `~/.claude_profiles` | Where profiles are stored        |
| `CLAUDE_CONFIG_DIR_MAIN` | `~/.claude`          | Seed source for "main config"    |

## License

MIT
