#!/usr/bin/env bash

failures=0

pass() {
  printf '[PASS] %s\n' "$1"
}

fail() {
  printf '[FAIL] %s\n' "$1" >&2
  failures=$((failures + 1))
}

check_structure() {
  local failed=0
  local directory

  for directory in batches scripts tests/sample_batches; do
    if [[ -d "$directory" ]]; then
      pass "Directory exists: $directory"
    else
      fail "Missing directory: $directory"
      failed=1
    fi
  done

  if [[ -f tests/expected_output.txt ]]; then
    pass "File exists: tests/expected_output.txt"
  else
    fail "Missing file: tests/expected_output.txt"
    failed=1
  fi

  if (( failed == 0 )); then
    pass "Phase 1: structure"
  fi
}

check_scripts() {
  local script
  local first_line
  local failed
  local found=0
  local phase_failed=0

  shopt -s nullglob
  for script in scripts/*.sh; do
    found=1
    failed=0
    IFS= read -r first_line < "$script"

    if [[ "$first_line" == '#!/usr/bin/env bash' || "$first_line" == '#!/bin/bash' ]]; then
      pass "Valid Bash shebang: $script"
    else
      fail "Invalid Bash shebang: $script"
      failed=1
      phase_failed=1
    fi

    if [[ -x "$script" ]]; then
      pass "Executable: $script"
    else
      fail "Not executable: $script"
      failed=1
      phase_failed=1
    fi

    if bash -n "$script"; then
      pass "Syntax valid: $script"
    else
      fail "Bash syntax check failed: $script"
      failed=1
      phase_failed=1
    fi
  done

  if (( found == 0 )); then
    fail "No shell scripts found in scripts/"
    phase_failed=1
  fi

  if (( phase_failed == 0 )); then
    pass "Phase 2: scripts"
  fi
}

check_secrets() {
  local grep_output
  local grep_status

  grep_output=$(grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/ 2>&1)
  grep_status=$?

  if (( grep_status == 0 )); then
    fail "Potential secrets found in batches/ or scripts/"
  elif (( grep_status == 1 )); then
    pass "Phase 3: no prohibited secret patterns found"
  else
    fail "Secret scan could not complete: $grep_output"
  fi
}

check_batches() {
  local batch
  local tx_id
  local category
  local status
  local amount
  local extra
  local row_number
  local failed
  local found=0
  local phase_failed=0

  shopt -s nullglob
  for batch in batches/*.csv; do
    found=1
    failed=0

    if [[ -s "$batch" ]]; then
      pass "Non-empty batch: $batch"
    else
      fail "Empty batch: $batch"
      failed=1
      phase_failed=1
    fi

    row_number=0
    while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id$category$status$amount$extra" ]]; do
      row_number=$((row_number + 1))

      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        fail "Invalid transaction ID, category, or extra field in $batch at row $row_number"
        failed=1
        phase_failed=1
      fi

      if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        fail "Invalid status in $batch at row $row_number"
        failed=1
        phase_failed=1
      fi

      if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
        fail "Invalid amount in $batch at row $row_number"
        failed=1
        phase_failed=1
      fi
    done < "$batch"

    if (( failed == 0 )); then
      pass "Valid rows: $batch"
    fi
  done

  if (( found == 0 )); then
    fail "No CSV batches found in batches/"
    phase_failed=1
  fi

  if (( phase_failed == 0 )); then
    pass "Phase 4: batches"
  fi
}

check_functional_test() {
  if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    pass "Phase 5: functional report matches expected output"
  else
    fail "Phase 5: functional report differs from expected output"
  fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  printf 'RESULT: ALL CHECKS PASSED!\n'
  exit 0
else
  printf 'RESULT: %s CHECK(S) FAILED!\n' "$failures" >&2
  exit 1
fi
