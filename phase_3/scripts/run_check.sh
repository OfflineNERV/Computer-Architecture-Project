#!/usr/bin/env bash
# Standalone phase 3 trace check -- not the official course harness (which
# isn't present in the repo), but validates the same way: replays
# hart_program.hex through your hart.v (and the alu/imm/rf/decoder it
# instantiates) and diffs every retired instruction against hart.trace,
# honoring the same don't-care rules described in traces/README.md.
#
# Usage:
#   ./run_check.sh [submission_dir] [traces_dir]
#
#   [submission_dir]  directory holding hart.v, alu.v, imm.v, rf.v, decoder.v
#                     defaults to ../submission relative to this script
#   [traces_dir]      directory holding hart.trace and hart_program.hex
#                     defaults to ../traces relative to this script
#
# Needs iverilog, vvp and python3 on your PATH.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUBMISSION_DIR="${1:-${SCRIPT_DIR}/../submission}"
TRACES_DIR="${2:-${SCRIPT_DIR}/../traces}"

for tool in iverilog vvp python3; do
    command -v "${tool}" >/dev/null 2>&1 || {
        echo "ERROR: ${tool} not found on PATH." >&2
        exit 1
    }
done

for f in hart.v alu.v imm.v rf.v decoder.v; do
    if [[ ! -f "${SUBMISSION_DIR}/${f}" ]]; then
        echo "ERROR: ${SUBMISSION_DIR}/${f} not found." >&2
        exit 1
    fi
done

for f in hart.trace hart_program.hex; do
    if [[ ! -f "${TRACES_DIR}/${f}" ]]; then
        echo "ERROR: ${TRACES_DIR}/${f} not found." >&2
        exit 1
    fi
done

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

cp "${SCRIPT_DIR}/hart_dump_tb.v" "${WORK_DIR}/"
cp "${TRACES_DIR}/hart_program.hex" "${WORK_DIR}/"

echo "Compiling..."
iverilog -g2005 -o "${WORK_DIR}/sim" "${WORK_DIR}/hart_dump_tb.v" \
    "${SUBMISSION_DIR}/hart.v" "${SUBMISSION_DIR}/alu.v" \
    "${SUBMISSION_DIR}/imm.v" "${SUBMISSION_DIR}/rf.v" \
    "${SUBMISSION_DIR}/decoder.v"

echo "Running simulation (this replays 22,661 instructions, may take a bit)..."
(cd "${WORK_DIR}" && vvp sim)

echo "Comparing against trace..."
python3 "${SCRIPT_DIR}/compare_trace.py" "${TRACES_DIR}/hart.trace" "${WORK_DIR}/sim_dump.txt"
