#!/usr/bin/env bash

target_dir="${1:-batches}"
maintainer_id="231008809"
high_value_limit=950
CARD_NUMBER=4111-2222-3333-4444

if [[ ! -d "$target_dir" ]]; then
  printf 'Error: target directory does not exist: %s\n' "$target_dir" >&2
  exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)
if ((${#csv_files[@]} == 0)); then
  printf 'Error: target directory contains no CSV files: %s\n' "$target_dir" >&2
  exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0
declare -A cat_tx=()
declare -A cat_approved=()
declare -A cat_issues=()

for filepath in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount || [[ -n "$tx_id$category$status$amount" ]]; do
    total_tx=$((total_tx + 1))
    cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))

    if [[ "$status" == "APPROVED" ]]; then
      approved_volume=$((approved_volume + amount))
      cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
    fi

    if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
      total_issues=$((total_issues + 1))
      cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
    fi

    if (( amount > high_value_limit )); then
      high_value_tx=$((high_value_tx + 1))
    fi
  done < "$filepath"
done

printf '# Payment Ledger Audit Report\n'
printf -- '-Maintainer ID: %s\n' "$maintainer_id"
printf -- '-Total Transactions: %s\n' "$total_tx"
printf -- '-Approved Volume: $%s\n' "$approved_volume"
printf -- '-Flagged or Declined: %s\n' "$total_issues"
printf -- '-High-Value Transactions (>%s): %s\n' "$high_value_limit" "$high_value_tx"
printf '\n## Breakdown by Category\n'

for category in "${!cat_tx[@]}"; do
  review_status="CLEAR"
  if (( ${cat_issues["$category"]:-0} > 0 )); then
    review_status="REVIEW"
  fi
  printf -- '-%s: %s transactions ($%s approved, %s issues) [%s]\n' \
    "$category" \
    "${cat_tx["$category"]}" \
    "${cat_approved["$category"]:-0}" \
    "${cat_issues["$category"]:-0}" \
    "$review_status"
done | sort
