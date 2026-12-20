#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="${1:-.}"

if [[ ! -d "$BASE_DIR" ]]; then
  echo "Error: directory '$BASE_DIR' not found." >&2
  exit 1
fi

# Normalize base path (strip trailing slashes except "/")
BASE_DIR="${BASE_DIR%/}"
[[ -z "$BASE_DIR" ]] && BASE_DIR="/"

# Colors (automatically disabled when stdout is not a TTY)
if [[ -t 1 ]]; then
  RESET=$'\033[0m'
  BOLD=$'\033[1m'
  DIM=$'\033[2m'
  CYAN=$'\033[36m'
  GREEN=$'\033[32m'
  YELLOW=$'\033[33m'
  RED=$'\033[31m'
  BLUE=$'\033[34m'
  MAGENTA=$'\033[35m'
else
  RESET="" BOLD="" DIM="" CYAN="" GREEN="" YELLOW="" RED="" BLUE="" MAGENTA=""
fi

# Minimalist status icons
ICON_REPO="◆"
ICON_OK="✓"
ICON_UPDATED="↑"
ICON_SKIP="↷"
ICON_WARN="▲"
ICON_DIVERGED="⇄"
ICON_BLOCKED="✖"

# Discover Git repositories at any nesting depth (normal repos and worktrees)
while IFS= read -r -d '' git_marker; do
  dir="$(dirname "$git_marker")"
  repo_name="$(basename "$dir")"

  if [[ "$dir" == "$BASE_DIR" ]]; then
    rel_path="."
  else
    rel_path="${dir#"$BASE_DIR"/}"
  fi

  printf "\n%s%s %s %s %s(%s)%s\n" \
    "$BOLD" "$CYAN" "$ICON_REPO" "$repo_name" "$DIM" "$rel_path" "$RESET"

  if ! git -C "$dir" fetch --all --prune --quiet; then
    printf "  %s%s WARN%s     Fetch failed\n" "$YELLOW" "$ICON_WARN" "$RESET"
    continue
  fi

  # For each local branch with a configured upstream, attempt a fast-forward update
  while read -r local_branch upstream_branch; do
    [[ -z "${local_branch:-}" || -z "${upstream_branch:-}" ]] && continue

    # Ensure the upstream ref still exists after pruning
    if ! git -C "$dir" show-ref --verify --quiet "refs/remotes/${upstream_branch}"; then
      printf "  %s%s SKIP%s     %s %s(missing upstream: %s)%s\n" \
        "$DIM" "$ICON_SKIP" "$RESET" "$local_branch" "$DIM" "$upstream_branch" "$RESET"
      continue
    fi

    # Check if fast-forward is possible (local is an ancestor of upstream)
    if git -C "$dir" merge-base --is-ancestor "$local_branch" "$upstream_branch"; then
      if git -C "$dir" diff --quiet "$local_branch" "$upstream_branch"; then
        printf "  %s%s OK%s       %s %s(up to date)%s\n" \
          "$GREEN" "$ICON_OK" "$RESET" "$local_branch" "$DIM" "$RESET"
      else
        current_branch="$(git -C "$dir" symbolic-ref --short -q HEAD || true)"
        if [[ "$current_branch" == "$local_branch" ]]; then
          if git -C "$dir" merge --ff-only --quiet "$upstream_branch"; then
            printf "  %s%s UPDATED%s  %s %s(HEAD, ff-only)%s\n" \
              "$BLUE" "$ICON_UPDATED" "$RESET" "$local_branch" "$DIM" "$RESET"
          else
            printf "  %s%s BLOCKED%s  %s %s(ff-only failed — dirty working tree?)%s\n" \
              "$RED" "$ICON_BLOCKED" "$RESET" "$local_branch" "$DIM" "$RESET"
          fi
        else
          # Advance a non-checked-out branch via fast-forward refspec
          if git -C "$dir" fetch . "${upstream_branch}:${local_branch}" --quiet 2>/dev/null; then
            printf "  %s%s UPDATED%s  %s %s(ff via fetch)%s\n" \
              "$BLUE" "$ICON_UPDATED" "$RESET" "$local_branch" "$DIM" "$RESET"
          else
            printf "  %s%s SKIP%s     %s %s(could not fast-forward)%s\n" \
              "$YELLOW" "$ICON_SKIP" "$RESET" "$local_branch" "$DIM" "$RESET"
          fi
        fi
      fi
    else
      printf "  %s%s DIVERGED%s %s %s(diverged from %s — manual rebase/merge needed)%s\n" \
        "$MAGENTA" "$ICON_DIVERGED" "$RESET" "$local_branch" "$DIM" "$upstream_branch" "$RESET"
    fi
  done < <(git -C "$dir" for-each-ref --format='%(refname:short) %(upstream:short)' refs/heads)
done < <(find "$BASE_DIR" -name '.git' \( -type d -o -type f \) -print0 | sort -z)

printf "\n"
