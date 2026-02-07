# Architecture

This skill uses a single executable (`scripts/run.sh`) with a staged pipeline.

## Data Flow

```text
CLI/env parse
    |
    v
load built-in + custom patterns
    |
    v
scan targets (worktree, history, or both)
    |
    v
apply ignore rules (.secretsignore)
    |
    v
deduplicate findings
    |
    +--> text formatter
    |
    +--> json formatter
```

## Key Design Decisions

- Single script for portability and easy vendoring.
- Built-in patterns provide immediate value; custom patterns extend behavior.
- Ignore rules suppress known false positives without code changes.
- History scanning uses `git rev-list` + `git grep` over commit snapshots.
- Output modes target both humans (`text`) and automation (`json`).

## Trade-offs

- Regex heuristics can produce false positives/negatives.
- Full history scans can be slow on large repositories.
- Parsing `path:line:content` lines is lightweight but may be imperfect for exotic file names.