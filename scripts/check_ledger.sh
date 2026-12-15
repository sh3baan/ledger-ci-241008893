#!/usr/bin/env bash

failures=0

check_structure() {
    local path
    for path in batches scripts tests/sample_batches; do
        if [[ ! -d "$path" ]]; then
            echo "[FAIL] Missing directory: $path"
            ((failures += 1))
        else
            echo "[PASS] Directory exists: $path"
        fi
    done

    if [[ ! -f tests/expected_output.txt ]]; then
        echo "[FAIL] Missing file: tests/expected_output.txt"
        ((failures += 1))
    else
        echo "[PASS] File exists: tests/expected_output.txt"
    fi
}

check_scripts() {
    local script first_line
    shopt -s nullglob
    local scripts_found=(scripts/*.sh)

    if (( ${#scripts_found[@]} == 0 )); then
        echo "[FAIL] No shell scripts found in scripts/"
        ((failures += 1))
        return
    fi

    for script in "${scripts_found[@]}"; do
        IFS= read -r first_line < "$script" || true
        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            echo "[FAIL] Invalid shebang: $script"
            ((failures += 1))
        else
            echo "[PASS] Shebang: $script"
        fi

        if [[ ! -x "$script" ]]; then
            echo "[FAIL] Script is not executable: $script"
            ((failures += 1))
        else
            echo "[PASS] Executable: $script"
        fi

        if bash -n "$script"; then
            echo "[PASS] Syntax: $script"
        else
            echo "[FAIL] Syntax: $script"
            ((failures += 1))
        fi
    done
}

check_secrets() {
    if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "[FAIL] Possible secret detected."
        ((failures += 1))
    else
        echo "[PASS] No known secret patterns detected."
    fi
}

check_batches() {
    local filepath tx_id category status amount extra
    shopt -s nullglob
    local csv_files=(batches/*.csv)

    if (( ${#csv_files[@]} == 0 )); then
        echo "[FAIL] No CSV files found in batches/"
        ((failures += 1))
        return
    fi

    for filepath in "${csv_files[@]}"; do
        if [[ ! -s "$filepath" ]]; then
            echo "[FAIL] Empty CSV file: $filepath"
            ((failures += 1))
            continue
        fi

        while IFS=, read -r tx_id category status amount extra || [[ -n "${tx_id}${category}${status}${amount}${extra}" ]]; do
            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid column count or empty required field in $filepath: $tx_id,$category,$status,$amount"
                ((failures += 1))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status in $filepath: $status"
                ((failures += 1))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( 10#$amount <= 0 )); then
                echo "[FAIL] Invalid positive integer amount in $filepath: $amount"
                ((failures += 1))
            fi
        done < "$filepath"
    done

    echo "[INFO] CSV validation completed."
}

check_functional_test() {
    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] Functional test."
    else
        echo "[FAIL] Functional test: generated report differs from expected output."
        ((failures += 1))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
