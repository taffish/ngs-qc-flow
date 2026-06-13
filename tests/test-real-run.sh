#!/bin/sh

set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
project_dir=$(CDPATH= cd "$script_dir/.." && pwd)

OUT="${TAFFISH_NGS_QC_REAL_OUT:-$script_dir/test-real-run-out}"
THREADS="${TAFFISH_NGS_QC_REAL_THREADS:-4}"

TAFFISH_CONTAINER_BACKEND="${TAFFISH_CONTAINER_BACKEND:-podman}"
TAF_HISTORY_MODE="${TAF_HISTORY_MODE:-off}"
export TAFFISH_CONTAINER_BACKEND TAF_HISTORY_MODE

flow_cmd="$project_dir/target/taf-ngs-qc-flow-v0.2.0-r1"
samples="$project_dir/testdata/samples.tsv"

need_file() {
    if [ ! -s "$1" ]; then
        echo "test-real-run: missing required file: $1" >&2
        exit 1
    fi
}

need_file "$samples"

if [ -e "$OUT" ]; then
    if [ "${TAFFISH_NGS_QC_REAL_OVERWRITE:-0}" = "1" ]; then
        rm -rf "$OUT"
    else
        echo "test-real-run: output already exists: $OUT" >&2
        echo "test-real-run: set TAFFISH_NGS_QC_REAL_OVERWRITE=1 to replace it, or set TAFFISH_NGS_QC_REAL_OUT to another directory." >&2
        exit 1
    fi
fi

cd "$project_dir"

echo "[REAL] taf check"
taf check

echo "[REAL] taf build"
taf build

if [ ! -x "$flow_cmd" ]; then
    echo "test-real-run: built wrapper not executable: $flow_cmd" >&2
    exit 1
fi

echo "[REAL] run ngs-qc-flow"
"$flow_cmd" \
    --samples "$samples" \
    --outdir "$OUT" \
    --threads "$THREADS" \
    --clean \
    --qualified-quality-phred 20 \
    --length-required 15 \
    --detect-adapter-for-pe \
    @raw-seqkit-stats-step: -a @: \
    @raw-fastqc-step: --nogroup @: \
    @clean-seqkit-stats-step: -a @: \
    @clean-fastqc-step: --nogroup @: \
    @multiqc-step: --title ngs-qc-real-run @:

echo "[REAL] done"
echo "  outdir: $OUT"
echo "  report: $OUT/04_reports/ngs_qc_report.html"
echo "  multiqc: $OUT/04_reports/multiqc_report.html"
