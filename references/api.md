# API Reference

Complete contract for `scripts/run.sh`.

See also:
- [Usage Guide](usage-guide.md)
- [Configuration](configuration.md)
- [Examples](examples.md)

## Synopsis

```bash
./scripts/run.sh [options]
```

## Options

| Flag | Type | Default | Description |
| --- | --- | --- | --- |
| `--path <dir>` | path | `.` | Directory to scan. |
| `--scan <mode>` | enum | `both` | `worktree`, `history`, or `both`. |
| `--format <fmt>` | enum | `text` | `text` or `json`. |
| `--ignore-file <file>` | path | `.secretsignore` | Ignore rules file. Relative paths resolve from `--path`. |
| `--pattern-file <file>` | path | none | Custom secret patterns. |
| `--max-history <n>` | int | `500` | Max commits scanned in history mode. |
| `--fail-on-findings` | flag | off | Exit `3` when findings exist. |
| `--list-default-patterns` | flag | off | Print built-in pattern list and exit `0`. |
| `-h`, `--help` | flag | off | Print help and exit `0`. |

## Pattern File Format

`--pattern-file` supports one pattern per line:

- `TYPE<TAB>REGEX` (preferred)
- `TYPE:REGEX` (fallback)

Blank lines and `#` comments are ignored.

## Ignore File Format

`.secretsignore` supports:

- `path:<glob>`: ignore by file path glob
- `type:<secret_type>`: ignore a secret category
- `text:<substring>`: ignore when matched text contains substring
- plain line: treated as path glob

Blank lines and `#` comments are ignored.

## Output Contracts

### `text` format

Prints a table with columns:

- `COMMIT` (`WORKTREE` for current files, otherwise git commit hash)
- `TYPE`
- `FILE`
- `LINE`
- `MATCH`

### `json` format

Prints an array of objects:

```json
{
  "commit": "WORKTREE or git hash",
  "file": "relative/original path",
  "line": 42,
  "secret_type": "AWS_ACCESS_KEY_ID",
  "match": "matching line text"
}
```

## Exit Codes

- `0`: run completed; no findings, or findings without `--fail-on-findings`
- `1`: invalid arguments, invalid config/input, missing files, or runtime scan error
- `2`: missing dependency, or history mode requested without git repository
- `3`: findings exist and `--fail-on-findings` is enabled