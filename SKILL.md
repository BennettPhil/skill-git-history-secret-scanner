---
name: git-history-secret-scanner
description: Scan working trees and git history for likely leaked secrets with configurable patterns.
version: 0.1.0
license: Apache-2.0
---

# Git History Secret Scanner

## Purpose

Find likely leaked credentials in both current files and commit history, then report file, line, commit hash, secret type, and matched text in either text or JSON output.

## Quick Start

```bash
./scripts/run.sh --path . --scan both --format text
./scripts/run.sh --pattern-file ./custom-patterns.txt --format json
./scripts/run.sh --scan history --fail-on-findings
```

## Reference Index

- `references/api.md`: Full CLI flags, pattern-file schema, outputs, and exit codes.
- `references/usage-guide.md`: End-to-end walkthrough from basic scan to CI enforcement.
- `references/configuration.md`: Defaults, environment variables, and precedence rules.
- `references/examples.md`: Copy/paste examples including custom patterns and ignores.
- `references/architecture.md`: Internal pipeline and design trade-offs.

## Implementation

The complete implementation is in `scripts/run.sh`, and it follows the contracts documented in `references/api.md` and `references/configuration.md`.