#!/usr/bin/env bash
set -u

target_dir="${1:-batches}"
maintainer_id="241008893"
high_value_limit=650

if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: Directory '$target_dir' does not exist." >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)
if (( ${#csv_files[@]} == 0 )); then
    echo "ERROR: No CSV files found in '$target_dir'." >&2
    exit 1
fi

declare -A cat_tx=()
declare -A cat_approved=()
declare -A cat_issues=()
total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        [[ -z "${tx_id}${category}${status}${amount}" ]] && continue

        ((total_tx += 1))
        ((cat_tx["$category"] += 1))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            ((cat_approved["$category"] += amount))
        elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((total_issues += 1))
            ((cat_issues["$category"] += 1))
        fi

        if (( amount > high_value_limit )); then
            ((high_value_tx += 1))
        fi
    done < "$filepath"
done

cat <<EOF
# Payment Ledger Audit Report
-Maintainer ID: $maintainer_id
-Total Transactions: $total_tx
-Approved Volume: \$$approved_volume
-Flagged or Declined: $total_issues
-High-Value Transactions (>$high_value_limit): $high_value_tx

## Breakdown by Category
EOF

for category in "${!cat_tx[@]}"; do
    issues="${cat_issues[$category]:-0}"
    approved="${cat_approved[$category]:-0}"
    if (( issues > 0 )); then
        status_label="REVIEW"
    else
        status_label="CLEAR"
    fi
    printf -- "-%s: %s transactions ($%s approved, %s issues) [%s]\n" \
        "$category" "${cat_tx[$category]}" "$approved" "$issues" "$status_label"
done | sort

# Intentional fake credential for CI gate demonstration
CARD_NUMBER=4111-2222-3333-4444
