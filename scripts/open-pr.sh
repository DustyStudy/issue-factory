#!/usr/bin/env bash
# Publish: apply the builder's patch to a clean checkout of the base commit, check protected paths
# on exactly what will be pushed, commit, push, and open the PR. Runs in the publish job: fresh
# checkouts, the push token, and no gate and no API key. Nothing from the build is trusted except
# the patch, and the patch is checked here.
set -euo pipefail
: "${PATCH:?}" "${BASE_SHA:?}" "${BRANCH:?}" "${BASE_BRANCH:?}" "${ISSUE_NUMBER:?}" "${ISSUE_TITLE:?}" \
  "${GH_TOKEN:?}" "${GH_REPO:?}" "${GITHUB_OUTPUT:?}" "${GATE_PATH:?}"

if [ ! -s "$PATCH" ]; then
  echo "The builder made no changes; nothing to publish." >&2
  exit 1
fi

git switch -c "$BRANCH" "$BASE_SHA"
git apply --index "$PATCH"

# Protected: workflows and agent config, the factory's own scripts, CODEOWNERS and .gitattributes
# (which can hide a diff from the reviewer) anywhere, the gate
# itself, and any extra patterns the caller passes in PROTECTED_PATHS (one shell glob per line,
# where * also matches /).
gate="${GATE_PATH#./}"
is_protected() {
  local path="$1" pat
  case "$path" in
    .github/*|.claude/*|scripts/factory/*|CODEOWNERS|*/CODEOWNERS|.gitattributes|*/.gitattributes) return 0 ;;
  esac
  [ "$path" = "$gate" ] && return 0
  while IFS= read -r pat; do
    pat="${pat#./}"
    pat="${pat#/}"
    [ -n "$pat" ] || continue
    # "infra/" means everything under infra.
    case "$pat" in */) pat="${pat}*" ;; esac
    # shellcheck disable=SC2254 # the caller's pattern is a glob on purpose
    case "$path" in $pat) return 0 ;; esac
  done <<<"${PROTECTED_PATHS:-}"
  return 1
}

# -z keeps odd file names intact; --no-renames lists both sides of a rename.
while IFS= read -r -d '' path; do
  if is_protected "$path"; then
    echo "Protected path in the change, refusing to publish: $path" >&2
    exit 1
  fi
done < <(git -c core.quotePath=false diff --cached --name-only -z --no-renames HEAD)

git -c user.name=factory-bot -c user.email=factory-bot@users.noreply.github.com \
  commit -q -m "Resolve #${ISSUE_NUMBER}: ${ISSUE_TITLE}"

gh auth setup-git
git push -u origin "$BRANCH"

gh pr create --base "$BASE_BRANCH" --head "$BRANCH" \
  --title "Resolve #${ISSUE_NUMBER}: ${ISSUE_TITLE}" \
  --body "Closes #${ISSUE_NUMBER}

Gate passed. Needs human review and merge."

pr_number="$(gh pr view "$BRANCH" --json number --jq .number)"
if [ -z "$pr_number" ]; then
  echo "Opened a PR but could not read its number for $BRANCH" >&2
  exit 1
fi
echo "Opened PR #$pr_number"
{
  echo "pr=$pr_number"
  echo "branch=$BRANCH"
} >> "$GITHUB_OUTPUT"
