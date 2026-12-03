#!/usr/bin/env bash
# Usage: bash scripts/verify.sh [--static]
#   --static  run only the static checks (no xcodebuild needed)
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

STATIC_ONLY=0
case "${1:-}" in
  "") ;;
  --static) STATIC_ONLY=1 ;;
  *) echo "usage: bash scripts/verify.sh [--static]" >&2; exit 2 ;;
esac

FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

PROJECT="Beanji/Beanji.xcodeproj"
WORKFLOW=".github/workflows/ios-tests.yml"

echo "== Static checks =="

# Required files
for f in "$PROJECT/project.pbxproj" "$WORKFLOW" .gitattributes CHANGELOG.md docs/iphone-setup.md scripts/build-ipa.sh; do
  [ -e "$f" ] || fail "missing file: $f"
done

# Workflow rules
if [ -f "$WORKFLOW" ]; then
  # 'permissions:' must be at top level (column 0) with 'contents: read' directly below it
  if ! grep -A1 -E '^permissions:[[:space:]]*$' "$WORKFLOW" | tail -n +2 | grep -qE '^  contents: read[[:space:]]*$'; then
    fail "$WORKFLOW: top-level 'permissions:' followed directly by '  contents: read' missing"
  fi
  grep -qE '^  workflow_dispatch:' "$WORKFLOW" || fail "$WORKFLOW: workflow_dispatch trigger missing"
  grep -qE '^  push:' "$WORKFLOW" && grep -qE 'branches: \[main\]' "$WORKFLOW" \
    || fail "$WORKFLOW: push trigger on main missing"
  grep -qE '^  pull_request' "$WORKFLOW" && fail "$WORKFLOW: must not run on pull_request"
  grep -qE 'cancel-in-progress: true' "$WORKFLOW" || fail "$WORKFLOW: cancel-in-progress missing"
  grep -qE '\$\{\{[[:space:]]*secrets\.' "$WORKFLOW" && fail "$WORKFLOW: must not use secrets"
  # every 'uses:' must be pinned to a 40-char commit SHA
  while IFS= read -r line; do
    echo "$line" | grep -qE 'uses:[[:space:]]*[^@[:space:]]+@[0-9a-f]{40}([[:space:]]|$)' \
      || fail "$WORKFLOW: action not pinned to a commit SHA: $line"
  done < <(grep -E '^[[:space:]-]*uses:' "$WORKFLOW")
  # an upload-artifact step must set 'retention-days' to at most 7
  if grep -qE 'uses:[[:space:]]*actions/upload-artifact@' "$WORKFLOW"; then
    RETENTION="$(grep -E '^[[:space:]]*retention-days:' "$WORKFLOW" | sed -E 's/^[^:]*:[[:space:]]*//; s/[[:space:]]*(#.*)?$//')"
    if [ -z "$RETENTION" ]; then
      fail "$WORKFLOW: upload-artifact step without 'retention-days'"
    else
      while IFS= read -r days; do
        if ! echo "$days" | grep -qE '^[0-9]+$' || [ "$days" -lt 1 ] || [ "$days" -gt 7 ]; then
          fail "$WORKFLOW: 'retention-days: $days' must be a number from 1 to 7"
        fi
      done <<< "$RETENTION"
    fi
  fi
fi

# Workflow: checkout must not persist credentials
if [ -f "$WORKFLOW" ]; then
  grep -qE '^[[:space:]]*persist-credentials:[[:space:]]*false[[:space:]]*$' "$WORKFLOW"     || fail "$WORKFLOW: actions/checkout needs 'persist-credentials: false'"
fi

# No personal data in tracked files (this script holds the patterns, so it is skipped)
if git rev-parse --git-dir >/dev/null 2>&1; then
  PERSONAL_EXCLUDE=':(exclude)scripts/verify.sh'
  EMAILS="$(git grep -nIE '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}' -- . "$PERSONAL_EXCLUDE" \
    | grep -vE '@users\.noreply\.github\.com' || true)"
  if [ -n "$EMAILS" ]; then
    echo "$EMAILS" >&2
    fail "email address other than @users.noreply.github.com in a tracked file"
  fi
  if git grep -nIE 'C:\\Users\\|C:/Users/|/Users/[A-Za-z0-9._-]+' -- . "$PERSONAL_EXCLUDE"; then
    fail "local user path in a tracked file"
  fi
  if git grep -nIE 'DEVELOPMENT_TEAM' -- . "$PERSONAL_EXCLUDE"; then
    fail "DEVELOPMENT_TEAM line in a tracked file"
  fi
fi

# No network code in the app
if grep -rnE 'URLSession|AsyncImage|URL\(string' --include='*.swift' Beanji/Beanji; then
  fail "network code found in app code (URLSession, AsyncImage or URL(string)"
fi

# Architecture rules
if grep -rn 'var showing' --include='*ViewModel.swift' Beanji/Beanji; then
  fail "sheet/alert flags ('var showing') must live in the view, not in a ViewModel"
fi
if grep -rn 'Calendar' --include='*.swift' Beanji/Beanji/Data/Repository; then
  fail "Calendar used in Data/Repository (date logic belongs in the domain models)"
fi
if grep -rnE '\b(didSet|willSet)\b' --include='*ViewModel.swift' Beanji/Beanji; then
  fail "property observers (didSet/willSet) in a ViewModel (they recurse under @Observable)"
fi

# Line endings: tracked text files must be LF in the index
if git rev-parse --git-dir >/dev/null 2>&1; then
  if git ls-files --eol | grep -E '^i/crlf' >/dev/null; then
    fail "files with CRLF in the git index (see: git ls-files --eol)"
  fi
fi
grep -q 'eol=lf' .gitattributes 2>/dev/null || fail ".gitattributes: 'eol=lf' missing"

if [ "$FAILED" -ne 0 ]; then
  echo "Static checks failed." >&2
  exit 1
fi
echo "Static checks passed."

[ "$STATIC_ONLY" -eq 1 ] && exit 0

echo "== Build and test =="
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "ERROR: xcodebuild not found. The build and test step needs macOS with Xcode." >&2
  echo "       Use 'bash scripts/verify.sh --static' here, or run the CI workflow." >&2
  exit 1
fi

# Pick an iPhone simulator that xcodebuild itself lists as a destination of the scheme
# (simctl may list devices of runtimes the scheme cannot target).
SIM_ID="$(xcodebuild -project "$PROJECT" -scheme Beanji -showdestinations 2>/dev/null \
  | grep -E 'platform:iOS Simulator' | grep -E 'name:iPhone' \
  | grep -oE 'id:[0-9A-Fa-f]{8}-[0-9A-Fa-f-]{27}' | head -1 | sed 's/^id://')"
if [ -z "$SIM_ID" ]; then
  echo "ERROR: no iPhone simulator destination found for scheme Beanji." >&2
  xcodebuild -project "$PROJECT" -scheme Beanji -showdestinations >&2 || true
  exit 1
fi
echo "Using simulator $SIM_ID"

RESULT_BUNDLE="${RESULT_BUNDLE:-build/TestResults.xcresult}"
rm -rf "$RESULT_BUNDLE"
mkdir -p "$(dirname "$RESULT_BUNDLE")"
MARKER="$(mktemp)"

# No parallel test clones, so a crash can be assigned to one test.
if ! xcodebuild test \
  -project "$PROJECT" \
  -scheme Beanji \
  -destination "platform=iOS Simulator,id=$SIM_ID" \
  -only-testing:BeanjiTests \
  -parallel-testing-enabled NO \
  -resultBundlePath "$RESULT_BUNDLE" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""; then
  echo "== Diagnostics: tests failed ==" >&2
  if [ -d "$RESULT_BUNDLE" ] && command -v xcrun >/dev/null 2>&1; then
    echo "-- Failed tests (xcresulttool) --" >&2
    xcrun xcresulttool get test-results summary --path "$RESULT_BUNDLE" 2>&1 \
      | grep -E '"(testName|failureText|targetName)"' >&2 \
      || xcrun xcresulttool get test-results tests --path "$RESULT_BUNDLE" 2>&1 | head -n 200 >&2 \
      || true
  else
    echo "No result bundle found at $RESULT_BUNDLE." >&2
  fi
  echo "-- New crash reports (headers) --" >&2
  CRASH_DIR="$HOME/Library/Logs/DiagnosticReports"
  FOUND=0
  if [ -d "$CRASH_DIR" ]; then
    while IFS= read -r report; do
      FOUND=1
      echo "# $report" >&2
      head -n 25 "$report" >&2
    done < <(find "$CRASH_DIR" -maxdepth 1 -type f \( -name '*.ips' -o -name '*.crash' \) -newer "$MARKER" 2>/dev/null)
  fi
  [ "$FOUND" -eq 1 ] || echo "No new crash reports." >&2
  rm -f "$MARKER"
  exit 1
fi
rm -f "$MARKER"
echo "All checks passed."
