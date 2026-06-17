# bash completion for claudep.
#
# Install: source this file from ~/.bashrc, e.g.
#
#     source <(claudep completions bash)
#
# or write it into a bash-completion dir (loaded on demand):
#
#     claudep completions bash > ~/.local/share/bash-completion/completions/claudep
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

  local cmds="create new set unset list ls delete rm rename mv current path inspect completions shell-init help"
  local flags="-p --pick --dry-run -h --help --ticket"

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
    inspect)
      # Check if a profile name (non-flag word) has already been given.
      local has_profile=0 i
      for (( i=cmd_idx+1; i < cword; i++ )); do
        [[ "${words[i]}" != -* ]] && { has_profile=1; break; }
      done
      # Build list of flags not yet present on the line.
      local avail_flags=""
      [[ " ${words[*]} " != *" --json "* ]]           && avail_flags+=" --json"
      [[ " ${words[*]} " != *" --expand-plugins "* ]] && avail_flags+=" --expand-plugins"
      if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "$avail_flags" -- "$cur") )
      else
        local candidates=""
        (( has_profile == 0 )) && candidates="$(_claudep_profiles)"
        COMPREPLY=( $(compgen -W "$candidates $avail_flags" -- "$cur") )
      fi
      ;;
    completions|shell-init)
      (( operand == 1 )) && COMPREPLY=( $(compgen -W "bash zsh" -- "$cur") )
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
