# git-history-secret-scanner

Scan a repository working tree and git history for potential secrets.

- Start with `references/usage-guide.md` for workflows.
- Use `references/api.md` for full CLI and contracts.

## Prerequisites

- bash
- grep
- awk
- sed
- sort
- git (required for `--scan history`/`--scan both`)
- jq (required for `--format json`)

## Run

```bash
./scripts/run.sh --path . --scan both --format text
```