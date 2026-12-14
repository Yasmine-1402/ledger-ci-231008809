# Automated Payment Ledger CI Pipeline

This project validates payment transaction batches and generates a Markdown audit report. It is configured for maintainer ID `231008809` and counts transactions over `$950` as high-value.

## Input format

Each `.csv` file contains one transaction per line, with no header:

```text
transaction_id,category,status,amount
```

Statuses must be `APPROVED`, `DECLINED`, or `FLAGGED`. Amounts must be non-negative whole numbers. Approved amounts contribute to the approved volume; flagged and declined transactions count as issues.

## Run locally

Run the CI quality gate:

```bash
./scripts/check_ledger.sh
```

Generate a report from the default `batches/` directory:

```bash
./scripts/generate_ledger.sh
```

Or specify a different directory of CSV files:

```bash
./scripts/generate_ledger.sh tests/sample_batches
```

The report includes transaction totals, approved volume, issue count, high-value count, and a sorted category breakdown. The sample report is checked against `tests/expected_output.txt`.

## GitHub Actions

The `Payment Ledger CI` workflow runs on pushes to `main` and pull requests targeting `main`. Its required check is `ledger-ci-gate`. On success, it generates `REPORT.md`, adds the report to the workflow summary, and uploads it as the `payment-ledger-report` artifact.
