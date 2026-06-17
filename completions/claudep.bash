# bash completion for claudep.
#
# Install: source this file from ~/.bashrc, e.g.
#
#     source ~/repos/claudep/completions/claudep.bash
#
# or drop/symlink it into your bash-completion dir:
#
#     ln -s ~/repos/claudep/completions/claudep.bash \
#           /etc/bash_completion.d/claudep            # system-wide, or
#     ln -s ~/repos/claudep/completions/claudep.bash \
#           ~/.local/share/bash-completion/completions/claudep   # per-user
#

# Print existing profile names from the profiles root.
_claudep_profiles() {
  local dir="${CLAUDE_PROFILE_DIR:-$HOME/.claude_profiles}" p
  for p in "$dir"/*/; do
    [[ -d "$p" ]] || continue
    p="${p%/}"
    printf '%s\n' "${p##*/}"
  done
}

_claudep() {
  COMPREPLY=()
  local cur prev words cword
  if declare -F _get_comp_words_by_ref >/dev/null 2>&1; then
    _get_comp_words_by_ref -n : cur prev words cword
  else
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"
    words=("${COMP_WORDS[@]}")
    cword=$COMP_CWORD
  fi

  local cmds="create new set unset list ls delete rm rename mv current path help"
  local flags="-p --pick -n --dry-run -h --help"

  # Find the first non-flag word (the subcommand or profile name) and its index.
  local i cmd="" cmd_idx=0
  for (( i=1; i < cword; i++ )); do
    case "${words[i]}" in
      -*) ;;                       # skip flags
      *) cmd="${words[i]}"; cmd_idx=$i; break ;;
    esac
  done

  # No subcommand/profile chosen yet: offer commands, flags, and profile names.
  if [[ -z "$cmd" ]]; then
    if [[ "$cur" == -* ]]; then
      COMPREPLY=( $(compgen -W "$flags" -- "$cur") )
    else
      COMPREPLY=( $(compgen -W "$cmds $(_claudep_profiles)" -- "$cur") )
    fi
    return 0
  fi

  # Position of the current word relative to the subcommand (1 = first operand).
  local operand=$(( cword - cmd_idx ))

  case "$cmd" in
    set|delete|rm|path)
      (( operand == 1 )) && COMPREPLY=( $(compgen -W "$(_claudep_profiles)" -- "$cur") )
      ;;
    rename|mv)
      (( operand == 1 )) && COMPREPLY=( $(compgen -W "$(_claudep_profiles)" -- "$cur") )
      ;;
    create|new|unset|list|ls|current|help)
      ;;                            # no further completion
    *)
      # Launch form (cmd is a profile name): args forward to claude -> complete files.
      COMPREPLY=( $(compgen -f -- "$cur") )
      ;;
  esac

  if declare -F __ltrim_colon_completions >/dev/null 2>&1; then
    __ltrim_colon_completions "$cur"
  fi
  return 0
}

complete -F _claudep claudep
