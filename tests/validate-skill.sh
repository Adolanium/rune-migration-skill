#!/usr/bin/env bash
# Validate the Rune Migration Agent Skill repository against Agent Skills conventions,
# structural integrity, Markdown link validity, hygiene rules, and Rune reference discipline.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PASS_COUNT=0
FAIL_COUNT=0
WARN_COUNT=0

pass() {
  printf '  [PASS] %s\n' "$1"
  PASS_COUNT=$((PASS_COUNT + 1))
}

fail() {
  printf '  [FAIL] %s\n' "$1" >&2
  FAIL_COUNT=$((FAIL_COUNT + 1))
}

warn() {
  printf '  [WARN] %s\n' "$1"
  WARN_COUNT=$((WARN_COUNT + 1))
}

section() {
  printf '\n==> %s\n' "$1"
}

# 1. Required files and directory structure
section "1. Repository structure"
REQUIRED_FILES=(
  "SKILL.md"
  "README.md"
  "LICENSE"
  "CONTRIBUTING.md"
  ".gitignore"
  "references/rune-architecture.md"
  "references/migration-mapping.md"
  "references/migration-workflow.md"
  "references/verification.md"
  "templates/migration-plan.md"
  "templates/architecture-inventory.md"
  "templates/parity-checklist.md"
  "tests/validate-skill.sh"
  "tests/fixtures/sample-migration-scenario.md"
)

for f in "${REQUIRED_FILES[@]}"; do
  if [[ -f "$f" && -s "$f" ]]; then
    pass "Required file present and non-empty: $f"
  else
    fail "Missing or empty required file: $f"
  fi
done

# 2. SKILL.md YAML frontmatter & Agent Skills specification checks
section "2. SKILL.md metadata (Agent Skills specification)"

FIRST_LINE="$(head -n 1 SKILL.md | tr -d '\r')"
if [[ "$FIRST_LINE" == "---" ]]; then
  pass "SKILL.md starts with YAML frontmatter delimiter"
else
  fail "SKILL.md must start with '---' on line 1 (got: '$FIRST_LINE')"
fi

FRONTMATTER="$(awk 'NR==1 && /^---\r?$/ { in_fm=1; next } in_fm && /^---\r?$/ { exit } in_fm { sub(/\r$/, ""); print }' SKILL.md)"
FM_CLOSE_LINE="$(awk 'NR>1 && /^---\r?$/ { print NR; exit }' SKILL.md)"

if [[ -n "$FM_CLOSE_LINE" && -n "$FRONTMATTER" ]]; then
  pass "SKILL.md has closed YAML frontmatter block (ends at line $FM_CLOSE_LINE)"
else
  fail "SKILL.md YAML frontmatter is missing a closing '---' delimiter or is empty"
fi

get_fm_field() {
  local key="$1"
  printf '%s\n' "$FRONTMATTER" | awk -v k="$key" '
    $0 ~ ("^" k ":") {
      val = substr($0, length(k) + 2)
      sub(/^[ \t]+/, "", val)
      sub(/[ \t]+$/, "", val)
      gsub(/^["'\'']|["'\'']$/, "", val)
      print val
      exit
    }
  '
}

SKILL_NAME="$(get_fm_field "name")"
SKILL_DESC="$(get_fm_field "description")"
SKILL_LICENSE="$(get_fm_field "license")"
SKILL_COMPAT="$(get_fm_field "compatibility")"

if [[ -n "$SKILL_NAME" ]]; then
  if [[ ${#SKILL_NAME} -le 64 && "$SKILL_NAME" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    pass "Frontmatter 'name' valid ('$SKILL_NAME', ${#SKILL_NAME}/64 chars)"
  else
    fail "Frontmatter 'name' violates Agent Skills naming rules: '$SKILL_NAME'"
  fi
else
  fail "Frontmatter missing required field: name"
fi

if [[ -n "$SKILL_DESC" ]]; then
  if [[ ${#SKILL_DESC} -le 1024 ]]; then
    pass "Frontmatter 'description' valid (${#SKILL_DESC}/1024 chars)"
  else
    fail "Frontmatter 'description' exceeds 1024 chars (${#SKILL_DESC})"
  fi
else
  fail "Frontmatter missing required field: description"
fi

if [[ -n "$SKILL_LICENSE" ]]; then
  pass "Frontmatter 'license' present ('$SKILL_LICENSE')"
else
  fail "Frontmatter missing 'license' field"
fi

if [[ -n "$SKILL_COMPAT" ]]; then
  if [[ ${#SKILL_COMPAT} -le 500 ]]; then
    pass "Frontmatter 'compatibility' valid (${#SKILL_COMPAT}/500 chars)"
  else
    fail "Frontmatter 'compatibility' exceeds 500 chars (${#SKILL_COMPAT})"
  fi
fi

# Progressive disclosure guardrail: keep SKILL.md concise
SKILL_LINES="$(wc -l < SKILL.md | tr -d ' ')"
if [[ "$SKILL_LINES" -le 300 ]]; then
  pass "SKILL.md stays concise for progressive disclosure ($SKILL_LINES lines <= 300)"
else
  warn "SKILL.md is $SKILL_LINES lines (>300); consider pushing detail into references/"
fi

# 3. Reference and template wiring (no orphan files)
section "3. Progressive disclosure wiring"
for f in references/*.md templates/*.md; do
  if grep -Fq "$f" SKILL.md; then
    pass "SKILL.md links to $f"
  else
    fail "Orphan file not referenced from SKILL.md: $f"
  fi
done

# 4. Required phases, safety rules, and authoritative Rune pointers
section "4. Skill completeness checks"
REQUIRED_SKILL_PATTERNS=(
  "https://github.com/anomalyco/rune"
  "Preserve the application"
  "Phase A"
  "Phase B"
  "Phase C"
  "Phase D"
  "Phase E"
  "Phase F"
  "PRESERVE"
  "ADAPT"
  "REPLACE"
  "--snap"
  "--tree"
  "--script"
  "--trace"
)

for pat in "${REQUIRED_SKILL_PATTERNS[@]}"; do
  if grep -Fq -- "$pat" SKILL.md; then
    pass "SKILL.md covers: $pat"
  else
    fail "SKILL.md missing expected section/concept: $pat"
  fi
done

# Verify Rune technical references cover core upstream invariants
for ref_check in \
  "references/rune-architecture.md:[patch.crates-io]" \
  "references/rune-architecture.md:Built Today" \
  "references/rune-architecture.md:Target" \
  "references/verification.md:App::headless_runtime" \
  "references/verification.md:--snap" \
  "references/verification.md:--tree" \
  "references/verification.md:--script" \
  "references/verification.md:--trace"; do
  ref_file="${ref_check%%:*}"
  ref_pat="${ref_check#*:}"
  if grep -Fq -- "$ref_pat" "$ref_file"; then
    pass "$ref_file documents: $ref_pat"
  else
    fail "$ref_file missing required technical reference: $ref_pat"
  fi
done

# 5. Markdown relative link validation across all Markdown files
section "5. Markdown relative link validation"
ALL_MD_FILES=(
  SKILL.md
  README.md
  CONTRIBUTING.md
  references/*.md
  templates/*.md
  tests/fixtures/*.md
)

LINK_FAILURES=0
LINK_CHECKED=0

for md in "${ALL_MD_FILES[@]}"; do
  [[ -f "$md" ]] || continue
  md_dir="$(dirname "$md")"
  # Extract markdown links [text](target) skipping fenced code blocks and URLs/mailto/pure anchors
  while IFS= read -r target; do
    [[ -z "$target" ]] && continue
    # Strip optional title after space and surrounding angle brackets
    clean="${target%% *}"
    clean="${clean#<}"
    clean="${clean%>}"
    # Skip external URLs, mailto, pure same-file anchors
    case "$clean" in
      http://*|https://*|mailto:*|\#*) continue ;;
    esac
    path_part="${clean%%#*}"
    [[ -z "$path_part" ]] && continue
    LINK_CHECKED=$((LINK_CHECKED + 1))
    resolved="$md_dir/$path_part"
    if [[ ! -e "$resolved" ]]; then
      fail "Broken relative link in $md -> '$clean' (resolved: $resolved)"
      LINK_FAILURES=$((LINK_FAILURES + 1))
    fi
  done < <(awk '
    /^```/ { in_code = !in_code; next }
    in_code { next }
    {
      line = $0
      while (match(line, /\[[^\]]+\]\([^)]+\)/)) {
        token = substr(line, RSTART, RLENGTH)
        sub(/^\[[^\]]+\]\(/, "", token)
        sub(/\)$/, "", token)
        print token
        line = substr(line, RSTART + RLENGTH)
      }
    }
  ' "$md")
done

if [[ "$LINK_FAILURES" -eq 0 ]]; then
  pass "All $LINK_CHECKED relative Markdown links resolved cleanly"
fi

# 6. Anti-coupling & scope hygiene
section "6. Anti-coupling, placeholder, and secret hygiene"

# Ensure opencode-rune is never referenced as a template or dependency
if grep -rnE "opencode-rune|rune-theme-opencode" SKILL.md README.md CONTRIBUTING.md references/ templates/ tests/fixtures/ >/dev/null 2>&1; then
  fail "Found forbidden OpenCode-specific reference (opencode-rune / rune-theme-opencode)"
  grep -rnE "opencode-rune|rune-theme-opencode" SKILL.md README.md CONTRIBUTING.md references/ templates/ tests/fixtures/ >&2 || true
else
  pass "No OpenCode-specific dependency or architecture coupling found"
fi

# Check for unfinished placeholders (TBD, FIXME, TODO, Lorem ipsum) outside this script
if grep -rnE '\b(TODO|FIXME|TBD|Lorem ipsum)\b' SKILL.md README.md CONTRIBUTING.md references/ templates/ tests/fixtures/ >/dev/null 2>&1; then
  fail "Found unfinished placeholder tokens (TODO/FIXME/TBD/Lorem ipsum)"
  grep -rnE '\b(TODO|FIXME|TBD|Lorem ipsum)\b' SKILL.md README.md CONTRIBUTING.md references/ templates/ tests/fixtures/ >&2 || true
else
  pass "No unfinished placeholder tokens found"
fi

# Check for accidental secrets, tokens, or local machine paths
SECRET_REGEX='(ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|/Users/[A-Za-z0-9._-]+|C:\\Users\\[A-Za-z0-9._-]+)'
if grep -rnE "$SECRET_REGEX" SKILL.md README.md CONTRIBUTING.md references/ templates/ tests/fixtures/ >/dev/null 2>&1; then
  fail "Found potential secret, credential, or local user path in repository files"
  grep -rnE "$SECRET_REGEX" SKILL.md README.md CONTRIBUTING.md references/ templates/ tests/fixtures/ >&2 || true
else
  pass "No secrets, credentials, or local machine paths detected"
fi

# 7. README required elements
section "7. README required elements"
if grep -Fq "Use Rune Migration to migrate this application" README.md; then
  pass "README includes required usage example prompt"
else
  fail "README missing required usage example prompt"
fi

if grep -Fq '```mermaid' README.md; then
  pass "README includes Mermaid migration workflow diagram"
else
  fail "README missing Mermaid migration workflow diagram"
fi

if grep -Fq "https://github.com/anomalyco/rune" README.md; then
  pass "README cites official anomalyco/rune repository"
else
  fail "README missing official anomalyco/rune reference"
fi

# 8. Dry-run scenario honesty check
section "8. Dry-run scenario validation"
if grep -qiE "simulated|documentation-level dry run" tests/fixtures/sample-migration-scenario.md; then
  pass "Dry-run fixture transparently states it is a documentation-level simulation"
else
  fail "Dry-run fixture must explicitly state it is a simulated/documentation-level dry run"
fi

for phase in "Phase A" "Phase B" "Phase C" "Phase D" "Phase E" "Phase F"; do
  if grep -Fq "$phase" tests/fixtures/sample-migration-scenario.md; then
    pass "Dry-run fixture exercises $phase"
  else
    fail "Dry-run fixture missing $phase walkthrough"
  fi
done

# Summary
printf '\n========================================\n'
printf 'Validation summary: %d passed, %d failed, %d warnings\n' "$PASS_COUNT" "$FAIL_COUNT" "$WARN_COUNT"
printf '========================================\n'

if [[ "$FAIL_COUNT" -gt 0 ]]; then
  exit 1
fi
