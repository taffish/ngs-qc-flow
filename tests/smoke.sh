#!/bin/sh
set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
project_dir=$(CDPATH= cd "$script_dir/.." && pwd)
bio_apps_dir=$(CDPATH= cd "$project_dir/../.." && pwd)

for target_dir in \
    "$bio_apps_dir/tools/fastqc/target" \
    "$bio_apps_dir/tools/fastp/target" \
    "$bio_apps_dir/tools/multiqc/target" \
    "$bio_apps_dir/tools/seqkit/target"
do
    if [ -d "$target_dir" ]; then
        PATH="$target_dir:$PATH"
    fi
done
export PATH

if ! command -v taf >/dev/null 2>&1; then
    echo "smoke: taf command not found in PATH." >&2
    exit 127
fi

if ! command -v taffish >/dev/null 2>&1; then
    echo "smoke: taffish command not found in PATH." >&2
    exit 127
fi

for dep in \
    taf-fastqc-v0.12.1-r1 \
    taf-fastp-v1.3.3-r3 \
    taf-multiqc-v1.35-r2 \
    taf-seqkit-v2.13.0-r2
do
    if ! command -v "$dep" >/dev/null 2>&1; then
        echo "smoke: dependency wrapper not found in PATH: $dep" >&2
        exit 127
    fi
done

TAFFISH_CONTAINER_BACKEND=${TAFFISH_CONTAINER_BACKEND:-podman}
export TAFFISH_CONTAINER_BACKEND

tmpdir=$(mktemp -d "$project_dir/.taf-smoke.XXXXXX")
cleanup() {
    cd "$project_dir" 2>/dev/null || :
    rm -rf "$tmpdir"
}
trap cleanup EXIT INT TERM HUP

cd "$project_dir"

echo "[SMOKE] taf check"
taf check

echo "[SMOKE] taf build"
taf build

flow_cmd="$project_dir/target/taf-ngs-qc-flow-v0.1.0-r2"
if [ ! -x "$flow_cmd" ]; then
    echo "smoke: built flow command is missing or not executable: $flow_cmd" >&2
    exit 1
fi

echo "[SMOKE] help and version"
"$flow_cmd" --help >/dev/null
"$flow_cmd" --version >/dev/null

echo "[SMOKE] dependency versions"
taf-fastqc-v0.12.1-r1 fastqc --version 2>&1 | grep -F 'FastQC v0.12.1' >/dev/null
taf-fastp-v1.3.3-r3 fastp --version 2>&1 | grep -F 'fastp 1.3.3' >/dev/null
taf-multiqc-v1.35-r2 multiqc --version 2>&1 | grep -F '1.35' >/dev/null
taf-seqkit-v2.13.0-r2 seqkit version 2>&1 | grep -F 'seqkit v2.13.0' >/dev/null

run_dir="$tmpdir/run"
mkdir -p "$run_dir"

echo "[SMOKE] ngs-qc-flow --samples --clean"
(
    cd "$run_dir"
    "$flow_cmd" \
        --samples "$project_dir/testdata/samples.tsv" \
        --outdir smoke-out \
        --threads 1 \
        --clean \
        --qualified-quality-phred 15 \
        --length-required 10 \
        --detect-adapter-for-pe
)
cd "$project_dir"

out="$run_dir/smoke-out"

echo "[SMOKE] output checks"
test -s "$out/00_inputs/samples.normalized.tsv"
test -s "$out/00_inputs/input_files.tsv"
test -s "$out/01_logs/flow.log"
test -s "$out/03_results/raw_seqkit/raw_fastq_stats.tsv"
test -s "$out/03_results/fastp/P1.fastp.html"
test -s "$out/03_results/fastp/P1.fastp.json"
test -s "$out/03_results/fastp/S2.fastp.html"
test -s "$out/03_results/fastp/S2.fastp.json"
test -s "$out/03_results/clean_fastq/P1_R1.clean.fastq.gz"
test -s "$out/03_results/clean_fastq/P1_R2.clean.fastq.gz"
test -s "$out/03_results/clean_fastq/S2.clean.fastq.gz"
test -s "$out/03_results/clean_seqkit/clean_fastq_stats.tsv"
test -s "$out/04_reports/multiqc_report.html"
test -s "$out/04_reports/multiqc_data/multiqc_data.json"
test -s "$out/04_reports/flow_summary.tsv"
test -s "$out/04_reports/versions.tsv"
test -s "$out/04_reports/commands.sh"
test -s "$out/04_reports/methods.txt"
test -s "$out/run.manifest.json"

raw_html_count=$(find "$out/03_results/raw_fastqc" -name '*_fastqc.html' -type f | wc -l | tr -d ' ')
raw_zip_count=$(find "$out/03_results/raw_fastqc" -name '*_fastqc.zip' -type f | wc -l | tr -d ' ')
clean_html_count=$(find "$out/03_results/clean_fastqc" -name '*_fastqc.html' -type f | wc -l | tr -d ' ')
clean_zip_count=$(find "$out/03_results/clean_fastqc" -name '*_fastqc.zip' -type f | wc -l | tr -d ' ')

[ "$raw_html_count" -ge 3 ] || { echo "smoke: expected at least 3 raw FastQC HTML files." >&2; exit 1; }
[ "$raw_zip_count" -ge 3 ] || { echo "smoke: expected at least 3 raw FastQC ZIP files." >&2; exit 1; }
[ "$clean_html_count" -ge 3 ] || { echo "smoke: expected at least 3 clean FastQC HTML files." >&2; exit 1; }
[ "$clean_zip_count" -ge 3 ] || { echo "smoke: expected at least 3 clean FastQC ZIP files." >&2; exit 1; }

grep -F 'taf-fastqc-v0.12.1-r1' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-fastp-v1.3.3-r3' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-multiqc-v1.35-r2' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-seqkit-v2.13.0-r2' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-fastp	1.3.3-r3' "$out/04_reports/versions.tsv" >/dev/null
grep -F '"name": "ngs-qc-flow"' "$out/run.manifest.json" >/dev/null
grep -F '"clean": "true"' "$out/run.manifest.json" >/dev/null
if command -v python3 >/dev/null 2>&1; then
    python3 -m json.tool "$out/run.manifest.json" >/dev/null
fi

stray=$(find "$run_dir" -mindepth 1 -maxdepth 1 ! -name smoke-out -print)
if [ -n "$stray" ]; then
    echo "smoke: flow wrote unexpected files outside outdir:" >&2
    printf '%s\n' "$stray" >&2
    exit 1
fi

echo "[SMOKE] ok"
