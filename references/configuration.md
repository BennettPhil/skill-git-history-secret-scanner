# Configuration

See [API Reference](api.md) for flag details.

## Environment Variables

| Variable | Default | Equivalent Flag |
| --- | --- | --- |
| `GIT_SECRET_SCAN_PATH` | `.` | `--path` |
| `GIT_SECRET_SCAN_MODE` | `both` | `--scan` |
| `GIT_SECRET_SCAN_FORMAT` | `text` | `--format` |
| `GIT_SECRET_IGNORE_FILE` | `.secretsignore` | `--ignore-file` |
| `GIT_SECRET_PATTERN_FILE` | unset | `--pattern-file` |
| `GIT_SECRET_MAX_HISTORY` | `500` | `--max-history` |
| `GIT_SECRET_FAIL_ON_FINDINGS` | `0` | `--fail-on-findings` |

## Precedence

1. CLI flags
2. Environment variables
3. Built-in defaults

No config file is used in this version.

## Validation Rules

- `--scan` must be `worktree`, `history`, or `both`
- `--format` must be `text` or `json`
- `--max-history` must be a positive integer
- If `--scan` includes history, `--path` must be a git repository
- If `--format json`, `jq` must be installed
- If a pattern file is provided, each non-comment line must parse as `TYPE<TAB>REGEX` or `TYPE:REGEX`