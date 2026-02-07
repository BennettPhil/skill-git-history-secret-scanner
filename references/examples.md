# Examples

See [Usage Guide](usage-guide.md) for workflows and [API](api.md) for all flags.

## List built-in patterns

Description: inspect default detectors and regexes.

```bash
./scripts/run.sh --list-default-patterns
```

Expected output: tab-separated `TYPE<TAB>REGEX` lines.

## Basic local scan

Description: scan current repository using defaults.

```bash
./scripts/run.sh
```

Expected output: findings table or `No potential secrets found.`

## History-only audit

Description: deeper check with bounded commit history.

```bash
./scripts/run.sh --scan history --max-history 1000
```

Expected output: findings from commit snapshots.

## JSON report

Description: machine-readable output for CI artifacts.

```bash
./scripts/run.sh --format json > secrets-report.json
```

Expected output: JSON array in `secrets-report.json`.

## Custom pattern set

Description: detect organization-specific keys.

```bash
./scripts/run.sh --pattern-file ./custom-patterns.txt
```

Expected output: includes findings for custom types.

## Ignore known false positives

Description: suppress noisy test fixtures and known fake keys.

```bash
./scripts/run.sh --ignore-file ./.secretsignore
```

Expected output: fewer findings after ignore rules applied.

## CI gate

Description: fail job when findings exist.

```bash
./scripts/run.sh --fail-on-findings
echo $?
```

Expected output: exit code `3` if findings are present.