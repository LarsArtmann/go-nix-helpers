# shellcheck shell=bash
# completions.sh — installs the shell completions of one Go binary and refuses
# a set that cannot be loaded.
#
# go-standard's postInstall sources this file inside the package builder, where
# `installShellCompletion` is a shell function of the install-shell-files setup
# hook. bash, zsh and fish must be on PATH: each script is parsed by the shell
# that would load it.
#
# The build fails when the binary answers two shells with the same text (it
# ignores the shell argument, so one shell is handed a script it cannot load)
# or when a shell rejects the script written for it. A shell the binary fails
# on, or answers with nothing, is skipped with a warning and nothing is
# installed for it.

# go_standard_install_completions BINARY WORD NAME
#   BINARY  the executable to ask
#   WORD    the argument that asks it: `--completion` or `completion`
#   NAME    the command the completion is registered for
go_standard_install_completions() {
  local binary="$1" word="$2" name="$3"
  local dir shell other
  dir="$(mktemp -d)"

  for shell in bash zsh fish; do
    if timeout 10 "$binary" "$word" "$shell" > "$dir/$shell.out" 2> "$dir/$shell.err"; then
      if [ -s "$dir/$shell.out" ]; then
        mv "$dir/$shell.out" "$dir/$shell"
      else
        echo "go-standard: $name $word $shell printed nothing; no $shell completion is installed." >&2
      fi
    else
      echo "go-standard: $name $word $shell exited non-zero; no $shell completion is installed." >&2
      sed 's/^/  /' "$dir/$shell.err" >&2
    fi
  done

  for shell in bash zsh fish; do
    for other in bash zsh fish; do
      if
        [[ "$shell" < "$other" ]] &&
          [ -s "$dir/$shell" ] &&
          [ -s "$dir/$other" ] &&
          [ "$(sha256sum < "$dir/$shell")" = "$(sha256sum < "$dir/$other")" ]
      then
        echo "" >&2
        echo "=======================================================" >&2
        echo "go-standard: $name answers $shell and $other with the same completion" >&2
        echo "script, so it ignores the shell name passed after '$word'." >&2
        echo "A file one shell cannot load is what gets installed then: a" >&2
        echo "bash script in fish's directory fails at every fish start." >&2
        echo "No completion was installed." >&2
        echo "Make the binary's completion command honour the shell name," >&2
        echo "or set enableCompletions = false." >&2
        echo "=======================================================" >&2
        return 1
      fi
    done
  done

  for shell in bash zsh fish; do
    if [ -s "$dir/$shell" ]; then
      if ! command -v "$shell" > /dev/null 2>&1; then
        echo "go-standard: $shell is not on PATH; the $shell script is installed unparsed." >&2
      elif ! _go_standard_completion_parses "$shell" "$dir/$shell" > "$dir/$shell.parse" 2>&1; then
        echo "" >&2
        echo "=======================================================" >&2
        echo "go-standard: $name $word $shell wrote a script $shell rejects:" >&2
        sed 's/^/  /' "$dir/$shell.parse" >&2
        echo "No completion was installed: $shell prints this at every start" >&2
        echo "for a file it cannot load." >&2
        echo "Fix the binary's $shell completion, or set enableCompletions = false." >&2
        echo "=======================================================" >&2
        return 1
      fi
    fi
  done

  local args=()
  for shell in bash zsh fish; do
    if [ -s "$dir/$shell" ]; then
      args+=("--$shell" "$dir/$shell")
    fi
  done

  if [ "''${#args[@]}" -eq 0 ]; then
    echo "go-standard: $name $word gave no script for any shell; no completion is installed." >&2
    return 0
  fi

  installShellCompletion --cmd "$name" "''${args[@]}"
}

# _go_standard_completion_parses SHELL FILE — whether the shell that would load
# FILE accepts its syntax (exit status only).
_go_standard_completion_parses() {
  case "$1" in
    bash) bash -n "$2" ;;
    zsh) zsh -f -n "$2" ;;
    fish) fish --no-config -n "$2" ;;
  esac
}
