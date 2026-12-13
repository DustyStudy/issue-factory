#!/usr/bin/env bash
# Runs scripts/review.sh against a local repo, with gh and claude stubbed. The claude stub always
# answers PASS, so the cases show when review.sh lets a PASS through and when it must not.
# Run: bash tests/test_review.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
failures=0

# run_case NAME DIFF_BYTES WANT_LABEL WANT_CALLED (yes|no: was the model called)
run_case() {
  local name="$1" bytes="$2" want_label="$3" want_called="$4"
  local t label called
  t="$(mktemp -d)"

  git init -q --bare "$t/remote.git"
  git init -q "$t/repo"
  (
    cd "$t/repo"
    git config user.name tester
    git config user.email tester@example.com
    echo base > base.txt
    git add -A
    git commit -q -m base
    git remote add origin "$t/remote.git"
    git push -q origin HEAD:main
    git fetch -q origin
    git switch -q -c factory/issue-7-1
    # The branch marks its files as binary; the reviewer must still get the text.
    echo "*.txt -diff" > .gitattributes
    head -c "$bytes" /dev/zero | tr '\0' 'a' | fold -w 100 > big.txt
    git add -A
    git commit -q -m change
  )

  mkdir -p "$t/bin"
  cat > "$t/bin/gh" <<STUB
#!/usr/bin/env bash
echo "\$*" >> "$t/gh.log"
case "\$1 \$2" in
  "pr view") echo 1 ;;
esac
STUB
  cat > "$t/bin/claude" <<STUB
#!/usr/bin/env bash
grep -q '^+aaaa' && touch "$t/claude-saw-text"
touch "$t/claude-called"
echo '{"is_error":false,"total_cost_usd":0,"result":"{\"verdict\":\"PASS\",\"summary\":\"ok\",\"findings\":[]}"}'
STUB
  chmod +x "$t/bin/gh" "$t/bin/claude"

  (
    cd "$t/repo"
    FACTORY_DIR="$here" ISSUE_NUMBER=7 ISSUE_TITLE="Test issue" BRANCH=factory/issue-7-1 \
      GH_TOKEN=x GH_REPO=test/test BASE_BRANCH=main PATH="$t/bin:$PATH" bash "$here/scripts/review.sh"
  ) > "$t/log" 2>&1 || { echo "FAIL $name: review.sh exited non-zero"; cat "$t/log"; failures=$((failures + 1)); return; }

  label="$(grep -o -- '--add-label [a-z-]*' "$t/gh.log" | cut -d' ' -f2 || true)"
  called="no"
  if [ -f "$t/claude-called" ]; then called="yes"; fi
  if [ "$called" = "yes" ] && [ ! -f "$t/claude-saw-text" ]; then called="yes-without-diff-text"; fi

  if [ "$label" = "$want_label" ] && [ "$called" = "$want_called" ]; then
    echo "ok   $name"
  else
    echo "FAIL $name: label=$label called=$called (want label=$want_label called=$want_called)"
    cat "$t/log"
    failures=$((failures + 1))
  fi
  rm -rf "$t"
}

run_case "a small diff is reviewed and a PASS is labeled factory-ready" 1000 factory-ready yes
run_case "a diff over the cap is not reviewed and goes to a person" 70000 needs-human no

if [ "$failures" -ne 0 ]; then
  echo "$failures case(s) failed" >&2
  exit 1
fi
echo "all review cases passed"
