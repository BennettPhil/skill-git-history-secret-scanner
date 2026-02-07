# Usage Guide

See [API Reference](api.md) for full flags.

## 1. Scan both worktree and history

```bash
./scripts/run.sh --path . --scan both --format text
```

Expected result: table output or `No potential secrets found.`

## 2. Scan only the working tree

```bash
./scripts/run.sh --scan worktree
```

Use this for fast local checks before commit.

## 3. Scan only commit history

```bash
./scripts/run.sh --scan history --max-history 200
```

Use this for deeper audits; reduce `--max-history` for speed.

## 4. Add custom secret detectors

```bash
./scripts/run.sh --pattern-file ./custom-patterns.txt
```

Custom patterns are appended to built-in detectors.

## 5. Suppress known false positives

```bash
./scripts/run.sh --ignore-file ./.secretsignore
```

Use `path:`, `type:`, and `text:` rules.

## 6. Emit JSON for automation

```bash
./scripts/run.sh --format json
```

Pipe to `jq`, store artifacts, or feed CI checks.

## 7. Fail CI when secrets are found

```bash
./scripts/run.sh --fail-on-findings
```

Exit code becomes `3` when findings exist.