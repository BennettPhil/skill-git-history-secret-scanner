#!/usr/bin/env bash
set -euo pipefail

SCRIPT_NAME="$(basename "$0")"

usage() {
  cat <<EOF
Usage: ./$SCRIPT_NAME [options]

Options:
  --path <dir>                Directory to scan (default: .)
  --scan <mode>               worktree | history | both (default: both)
  --format <format>           text | json (default: text)
  --ignore-file <file>        Ignore rules file (default: .secretsignore)
  --pattern-file <file>       Custom pattern file
  --max-history <count>       Max commits in history scan (default: 500)
  --fail-on-findings          Exit 3 if findings exist
  --list-default-patterns     Print built-in patterns and exit
  -h, --help                  Show this help
EOF
}

die() {
  echo "Error: $*" >&2
  exit 1
}

die_dep() {
  echo "Error: $*" >&2
  exit 2
}

is_true() {
  case "${1:-}" in
    1|true|TRUE|yes|YES|on|ON) return 0 ;;
    *) return 1 ;;
  esac
}

check_cmd() {
  command -v "$1" >/dev/null 2>&1 || die_dep "missing dependency: $1"
}

print_default_patterns() {
  cat <<'EOF'
AWS_ACCESS_KEY_ID	AKIA[0-9A-Z]{16}
GITHUB_TOKEN	gh[pousr]_[A-Za-z0-9]{20,}
SLACK_TOKEN	xox[baprs]-[A-Za-z0-9-]{10,}
PRIVATE_KEY	-----BEGIN ([A-Z ]+ )?PRIVATE KEY-----
JWT	eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9._-]{10,}\.[A-Za-z0-9._-]{10,}
PASSWORD_ASSIGN	[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd][[:space:]]*[:=][[:space:]]*['\"][^'\"]{6,}['\"]
GENERIC_API_KEY	([Aa][Pp][Ii][_ -]?[Kk][Ee][Yy]|[Tt][Oo][Kk][Ee][Nn]|[Ss][Ee][Cc][Rr][Ee][Tt])[[:space:]]*[:=][[:space:]]*['\"][A-Za-z0-9._-]{12,}['\"]
EOF
}

parse_pattern_line() {
  local line="$1"
  if [[ "$line" == *$'\t'* ]]; then
    printf "%s\t%s\n" "${line%%$'\t'*}" "${line#*$'\t'}"
    return 0
  fi
  if [[ "$line" == *:* ]]; then
    printf "%s\t%s\n" "${line%%:*}" "${line#*:}"
    return 0
  fi
  return 1
}

trim_line() {
  sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//'
}

declare -a PATTERN_TYPES=()
declare -a PATTERN_REGEXES=()
declare -a IGNORE_PATH_GLOBS=()
declare -a IGNORE_TYPES=()
declare -a IGNORE_TEXT=()

load_patterns() {
  while IFS=$'\t' read -r ptype pregex; do
    [ -z "$ptype" ] && continue
    PATTERN_TYPES+=("$ptype")
    PATTERN_REGEXES+=("$pregex")
  done < <(print_default_patterns)

  if [ -n "$pattern_file" ]; then
    [ -f "$pattern_file" ] || die "pattern file not found: $pattern_file"
    while IFS= read -r raw || [ -n "$raw" ]; do
      line="$(printf "%s" "$raw" | trim_line)"
      [ -z "$line" ] && continue
      [[ "$line" == \#* ]] && continue
      parsed="$(parse_pattern_line "$line" || true)"
      [ -n "$parsed" ] || die "invalid pattern file line: $line"
      ptype="${parsed%%$'\t'*}"
      pregex="${parsed#*$'\t'}"
      [ -n "$ptype" ] || die "invalid pattern type in line: $line"
      [ -n "$pregex" ] || die "invalid pattern regex in line: $line"
      PATTERN_TYPES+=("$ptype")
      PATTERN_REGEXES+=("$pregex")
    done < "$pattern_file"
  fi
}

load_ignore_rules() {
  [ -f "$ignore_file" ] || return 0
  while IFS= read -r raw || [ -n "$raw" ]; do
    line="$(printf "%s" "$raw" | trim_line)"
    [ -z "$line" ] && continue
    [[ "$line" == \#* ]] && continue
    case "$line" in
      path:*) IGNORE_PATH_GLOBS+=("${line#path:}") ;;
      type:*) IGNORE_TYPES+=("${line#type:}") ;;
      text:*) IGNORE_TEXT+=("${line#text:}") ;;
      *) IGNORE_PATH_GLOBS+=("$line") ;;
    esac
  done < "$ignore_file"
}

is_ignored() {
  local file="$1" secret_type="$2" match="$3"
  local rule
  for rule in "${IGNORE_PATH_GLOBS[@]:-}"; do
    [[ "$file" == $rule ]] && return 0
  done
  for rule in "${IGNORE_TYPES[@]:-}"; do
    [[ "$secret_type" == "$rule" ]] && return 0
  done
  for rule in "${IGNORE_TEXT[@]:-}"; do
    [[ "$match" == *"$rule"* ]] && return 0
  done
  return 1
}

parse_grep_hit() {
  local hit="$1"
  local file rest line match
  file="${hit%%:*}"
  rest="${hit#*:}"
  if [ "$rest" = "$hit" ]; then
    return 1
  fi
  line="${rest%%:*}"
  match="${rest#*:}"
  [ -n "$file" ] && [ -n "$line" ] || return 1
  printf "%s\t%s\t%s\n" "$file" "$line" "$match"
  return 0
}

normalize_file_path() {
  local file="$1"
  case "$file" in
    "$scan_path"/*) printf "%s\n" "${file#"$scan_path"/}" ;;
    *) printf "%s\n" "$file" ;;
  esac
}

record_finding() {
  local commit="$1" file="$2" line="$3" secret_type="$4" match="$5"
  local clean_match
  clean_match="$(printf "%s" "$match" | tr '\t\r' '  ')"
  if is_ignored "$file" "$secret_type" "$clean_match"; then
    return 0
  fi
  printf "%s\t%s\t%s\t%s\t%s\n" \
    "$commit" "$file" "$line" "$secret_type" "$clean_match" >> "$findings_raw"
}

run_worktree_scan() {
  local i ptype pregex hit parsed file line match
  for i in "${!PATTERN_TYPES[@]}"; do
    ptype="${PATTERN_TYPES[$i]}"
    pregex="${PATTERN_REGEXES[$i]}"
    if [ "$is_git_repo" = "1" ]; then
      while IFS= read -r hit; do
        parsed="$(parse_grep_hit "$hit" || true)"
        [ -n "$parsed" ] || continue
        file="$(printf "%s" "$parsed" | cut -f1)"
        line="$(printf "%s" "$parsed" | cut -f2)"
        match="$(printf "%s" "$parsed" | cut -f3-)"
        record_finding "WORKTREE" "$file" "$line" "$ptype" "$match"
      done < <(git -C "$scan_path" grep -nI -E --untracked --full-name "$pregex" -- . 2>/dev/null || true)
    else
      while IFS= read -r hit; do
        parsed="$(parse_grep_hit "$hit" || true)"
        [ -n "$parsed" ] || continue
        file="$(printf "%s" "$parsed" | cut -f1)"
        line="$(printf "%s" "$parsed" | cut -f2)"
        match="$(printf "%s" "$parsed" | cut -f3-)"
        file="$(normalize_file_path "$file")"
        record_finding "WORKTREE" "$file" "$line" "$ptype" "$match"
      done < <(grep -RInE --binary-files=without-match --exclude-dir=.git "$pregex" "$scan_path" 2>/dev/null || true)
    fi
  done
}

run_history_scan() {
  [ "$is_git_repo" = "1" ] || die_dep "history scan requested but --path is not a git repository"
  check_cmd git

  local i ptype pregex commit hit parsed file line match
  while IFS= read -r commit; do
    [ -n "$commit" ] || continue
    for i in "${!PATTERN_TYPES[@]}"; do
      ptype="${PATTERN_TYPES[$i]}"
      pregex="${PATTERN_REGEXES[$i]}"
      while IFS= read -r hit; do
        parsed="$(parse_grep_hit "$hit" || true)"
        [ -n "$parsed" ] || continue
        file="$(printf "%s" "$parsed" | cut -f1)"
        line="$(printf "%s" "$parsed" | cut -f2)"
        match="$(printf "%s" "$parsed" | cut -f3-)"
        record_finding "$commit" "$file" "$line" "$ptype" "$match"
      done < <(git -C "$scan_path" grep -nI -E "$pregex" "$commit" -- . 2>/dev/null || true)
    done
  done < <(git -C "$scan_path" rev-list --max-count "$max_history" --all 2>/dev/null || true)
}

render_text() {
  if [ ! -s "$findings_sorted" ]; then
    echo "No potential secrets found."
    return 0
  fi

  printf "%-12s %-20s %-36s %-6s %s\n" "COMMIT" "TYPE" "FILE" "LINE" "MATCH"
  printf "%-12s %-20s %-36s %-6s %s\n" "------------" "--------------------" "------------------------------------" "------" "-----"
  awk -F'\t' '
    {
      commit=$1
      if (commit != "WORKTREE") {
        commit=substr(commit,1,12)
      }
      printf "%-12s %-20s %-36s %-6s %s\n", commit, $4, $2, $3, $5
    }
  ' "$findings_sorted"
}

render_json() {
  if [ ! -s "$findings_sorted" ]; then
    echo "[]"
    return 0
  fi
  jq -R -s '
    split("\n")
    | map(select(length > 0))
    | map(split("\t") | {
        commit: .[0],
        file: .[1],
        line: (.[2] | tonumber),
        secret_type: .[3],
        match: .[4]
      })
  ' "$findings_sorted"
}

scan_path="${GIT_SECRET_SCAN_PATH:-.}"
scan_mode="${GIT_SECRET_SCAN_MODE:-both}"
output_format="${GIT_SECRET_SCAN_FORMAT:-text}"
ignore_file="${GIT_SECRET_IGNORE_FILE:-.secretsignore}"
pattern_file="${GIT_SECRET_PATTERN_FILE:-}"
max_history="${GIT_SECRET_MAX_HISTORY:-500}"
fail_on_findings="${GIT_SECRET_FAIL_ON_FINDINGS:-0}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --path) shift; [ "${1:-}" ] || die "--path requires a value"; scan_path="$1" ;;
    --scan) shift; [ "${1:-}" ] || die "--scan requires a value"; scan_mode="$1" ;;
    --format) shift; [ "${1:-}" ] || die "--format requires a value"; output_format="$1" ;;
    --ignore-file) shift; [ "${1:-}" ] || die "--ignore-file requires a value"; ignore_file="$1" ;;
    --pattern-file) shift; [ "${1:-}" ] || die "--pattern-file requires a value"; pattern_file="$1" ;;
    --max-history) shift; [ "${1:-}" ] || die "--max-history requires a value"; max_history="$1" ;;
    --fail-on-findings) fail_on_findings="1" ;;
    --list-default-patterns) print_default_patterns; exit 0 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
  shift
done

case "$scan_mode" in
  worktree|history|both) ;;
  *) die "--scan must be one of: worktree, history, both" ;;
esac

case "$output_format" in
  text|json) ;;
  *) die "--format must be one of: text, json" ;;
esac

printf "%s" "$max_history" | grep -Eq '^[1-9][0-9]*$' || die "--max-history must be a positive integer"
[ -d "$scan_path" ] || die "--path directory does not exist: $scan_path"

if [ "$ignore_file" = ".secretsignore" ] && [ -f "$scan_path/.secretsignore" ]; then
  ignore_file="$scan_path/.secretsignore"
fi

check_cmd grep
check_cmd awk
check_cmd sed
check_cmd sort
check_cmd wc
check_cmd tr

if [ "$output_format" = "json" ]; then
  check_cmd jq
fi

if [ "$scan_mode" != "worktree" ]; then
  check_cmd git
fi

if git -C "$scan_path" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  is_git_repo="1"
else
  is_git_repo="0"
fi

load_patterns
load_ignore_rules

findings_raw="$(mktemp)"
findings_sorted="$(mktemp)"
cleanup() {
  rm -f "$findings_raw" "$findings_sorted"
}
trap cleanup EXIT

if [ "$scan_mode" = "worktree" ] || [ "$scan_mode" = "both" ]; then
  run_worktree_scan
fi

if [ "$scan_mode" = "history" ] || [ "$scan_mode" = "both" ]; then
  run_history_scan
fi

sort -u "$findings_raw" > "$findings_sorted"

if [ "$output_format" = "text" ]; then
  render_text
else
  render_json
fi

finding_count="$(wc -l < "$findings_sorted" | tr -d '[:space:]')"
if [ "$finding_count" -gt 0 ] && is_true "$fail_on_findings"; then
  exit 3
fi