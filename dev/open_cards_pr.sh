#!/usr/bin/env bash
# Puts the edits made by `dev/update_cards.jl` in one pull request, or adds them
# to the one already open. Run from a clean checkout of main with full history.
# Never force-pushes, and stops if anyone else has committed to the branch.
set -euo pipefail

branch=automation/package-cards
bot='41898282+github-actions[bot]@users.noreply.github.com'
export GIT_AUTHOR_NAME='github-actions[bot]' GIT_COMMITTER_NAME='github-actions[bot]'
export GIT_AUTHOR_EMAIL="$bot" GIT_COMMITTER_EMAIL="$bot"

git add skills/epiaware-packages
if git diff --cached --quiet; then
  echo "Every card is up to date; nothing to open."
  exit 0
fi
tree=$(git write-tree)
parents=(-p HEAD)
branch_exists=false

if git fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null; then
  others=$(git log --format=%ae "HEAD..origin/$branch" | grep -vxF "$bot" | sort -u || true)
  if [ -n "$others" ]; then
    echo "::error::$branch has commits from someone else, so this run left it alone." \
      "Merge or close its pull request, delete the branch, and run this again."
    exit 1
  fi
  # The new commit follows both main and the branch, so a plain push works.
  # Main comes first, so the commit itself changes nothing but the cards.
  parents=(-p HEAD -p "origin/$branch")
  branch_exists=true
fi

if "$branch_exists" && [ "$(git rev-parse "origin/$branch^{tree}")" = "$tree" ]; then
  echo "$branch already has these changes."
else
  commit=$(git commit-tree "$tree" "${parents[@]}" -m "docs(epiaware-packages): update generated card text")
  git push -q origin "$commit:refs/heads/$branch"
fi

if [ -n "$(gh pr list --head "$branch" --state open --json number --jq '.[].number')" ]; then
  echo "The open pull request is up to date."
  exit 0
fi

body=$(mktemp)
cat > "$body" <<'MD'
The weekly check found that these cards no longer match their packages, or that a package has no card.

- Read each opening sentence, which comes from the package's README.
- A new card has two parts marked `STILL TO WRITE`. The tests fail until they are written.
- Checks may not start on this pull request by themselves. Pushing a commit, or closing and reopening it, starts them.

After you push a commit here, the weekly check leaves this branch alone until it is merged and deleted.
MD
if ! gh pr create --base main --head "$branch" --body-file "$body" \
    --title "Update the generated text in the package cards"; then
  echo "::error::Could not open the pull request. If GitHub says Actions is not permitted to create" \
    "pull requests, turn on 'Allow GitHub Actions to create and approve pull requests' under" \
    "Settings > Actions > General. The changes are on the branch $branch."
  exit 1
fi
