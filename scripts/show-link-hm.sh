#!/usr/bin/env bash
set -euo pipefail

DOTFILES_ROOT="${DOTFILES_ROOT:-$HOME/dotfiles}"
HM_FILE="${HM_FILE:-$HOME/code/nix-config/main/home/marigold.nix}"

if [[ ! -f "$HM_FILE" ]]; then
  echo "Home Manager file not found: $HM_FILE" >&2
  exit 1
fi

mapfile -t entries < <(
  perl -ne 'if (/\"([^\"]+)\"\.source = dotfilesSource \"([^\"]+)\";/) { print "$1|$2\n"; }' "$HM_FILE"
)

if [[ ${#entries[@]} -eq 0 ]]; then
  echo "No dotfilesSource mappings found in: $HM_FILE" >&2
  exit 1
fi

tmp_all="$(mktemp)"
tmp_issues="$(mktemp)"
trap 'rm -f "$tmp_all" "$tmp_issues"' EXIT

for entry in "${entries[@]}"; do
  target="${entry%%|*}"
  source_rel="${entry#*|}"
  src="$DOTFILES_ROOT/$source_rel"

  if [[ "$target" == .* ]]; then
    dst="$HOME/$target"
  else
    dst="$HOME/.config/$target"
  fi

  if [[ -e "$src" ]]; then
    src_state="ok"
  else
    src_state="missing-source"
  fi

  if [[ -L "$dst" ]]; then
    dst_state="symlink"
    link_target="$(readlink "$dst" || true)"
  elif [[ -e "$dst" ]]; then
    dst_state="exists-not-link"
    link_target=""
  else
    dst_state="missing-target"
    link_target=""
  fi

  printf "%s\t%s\t%s\t%s\t%s\n" "$target" "$source_rel" "$src_state" "$dst_state" "$link_target" >> "$tmp_all"

  if [[ "$src_state" != "ok" || "$dst_state" != "symlink" ]]; then
    printf "%s\t%s\t%s\t%s\t%s\n" "$target" "$source_rel" "$src_state" "$dst_state" "$link_target" >> "$tmp_issues"
  fi
done

echo "Home Manager Dotfiles Audit (dotfilesSource mappings)"
echo
echo "Issues:"
if [[ -s "$tmp_issues" ]]; then
  {
    printf "target\tsource\tsource_state\ttarget_state\tlink_target\n"
    cat "$tmp_issues"
  } | column -t -s $'\t'
else
  echo "none"
fi

echo
echo "Summary:"
awk -F '\t' '
  BEGIN {
    ok = 0
    issues = 0
  }
  {
    if ($3 == "ok" && $4 == "symlink") ok++
    else issues++
  }
  END {
    printf "total: %d\n", NR
    printf "ok: %d\n", ok
    printf "issues: %d\n", issues
  }
' "$tmp_all"
