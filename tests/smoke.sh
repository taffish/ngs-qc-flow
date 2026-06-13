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
    if [ "${TAFFISH_KEEP_SMOKE_TMP:-0}" = "1" ]; then
        echo "smoke: preserving temporary directory: $tmpdir" >&2
        return 0
    fi
    rm -rf "$tmpdir"
}
trap cleanup EXIT INT TERM HUP

cd "$project_dir"

echo "[SMOKE] taf check"
taf check

echo "[SMOKE] taf build"
taf build

flow_cmd="$project_dir/target/taf-ngs-qc-flow-v0.2.0-r1"
if [ ! -x "$flow_cmd" ]; then
    echo "smoke: built flow command is missing or not executable: $flow_cmd" >&2
    exit 1
fi

echo "[SMOKE] help and version"
"$flow_cmd" --help >/dev/null
"$flow_cmd" --version >/dev/null
"$flow_cmd" --help | grep -F 'taf-ngs-qc-flow 0.2.0-r1' >/dev/null
"$flow_cmd" --version | grep -F '0.2.0-r1' >/dev/null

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
        --detect-adapter-for-pe \
        @raw-seqkit-stats-step: -a @: \
        @raw-fastqc-step: --nogroup @: \
        @fastp-pe-step: --cut_front @: \
        @fastp-se-step: --cut_tail @: \
        @clean-seqkit-stats-step: -a @: \
        @clean-fastqc-step: --nogroup @: \
        @multiqc-step: --title ngs-qc-smoke @:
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
test -s "$out/04_reports/ngs_qc_report.html"
test -s "$out/04_reports/html_reports.tsv"
test -s "$out/04_reports/embedded_html_reports.tsv"
test -s "$out/04_reports/report_files.tsv"
test -s "$out/04_reports/report.manifest.json"
test -s "$out/04_reports/quality_gates.tsv"
test -s "$out/04_reports/module_status.tsv"
test -s "$out/04_reports/parameters.tsv"
test -s "$out/04_reports/warnings.tsv"
test -s "$out/04_reports/methods_summary.tsv"
test -s "$out/04_reports/glossary.tsv"
test -s "$out/04_reports/report_template_version.txt"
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
grep -F -- '-a' "$out/02_intermediate/step_scripts/raw_seqkit_stats.sh" >/dev/null
grep -F -- '--nogroup' "$out/02_intermediate/step_scripts/raw_fastqc.P1.sh" >/dev/null
grep -F -- '--cut_front' "$out/02_intermediate/step_scripts/fastp.P1.sh" >/dev/null
grep -F -- '--cut_tail' "$out/02_intermediate/step_scripts/fastp.S2.sh" >/dev/null
grep -F -- '--title ngs-qc-smoke' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-fastp	1.3.3-r3' "$out/04_reports/versions.tsv" >/dev/null
grep -F 'ngs-qc-flow	0.2.0-r1	taffish flow' "$out/04_reports/versions.tsv" >/dev/null
grep -F '"name": "ngs-qc-flow"' "$out/run.manifest.json" >/dev/null
grep -F '"version": "0.2.0-r1"' "$out/run.manifest.json" >/dev/null
grep -F '"clean": "true"' "$out/run.manifest.json" >/dev/null
grep -F '"raw_seqkit_stats_step": "-a"' "$out/run.manifest.json" >/dev/null
grep -F '"raw_fastqc_step": "--nogroup"' "$out/run.manifest.json" >/dev/null
grep -F '"fastp_pe_step": "--cut_front"' "$out/run.manifest.json" >/dev/null
grep -F '"fastp_se_step": "--cut_tail"' "$out/run.manifest.json" >/dev/null
grep -F '"clean_seqkit_stats_step": "-a"' "$out/run.manifest.json" >/dev/null
grep -F '"clean_fastqc_step": "--nogroup"' "$out/run.manifest.json" >/dev/null
grep -F '"multiqc_step": "--title ngs-qc-smoke"' "$out/run.manifest.json" >/dev/null
grep -F 'data-template="taffish-flow-report"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'data-template-version="0.1.0"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'class="report-shell"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'class="section-nav"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'class="nav-group"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F '<img src="data:image/png;base64,' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'https://github.com/taffish' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'data-lang-toggle="zh"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'data-subreport-browser' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'data-open-subreport=' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'id="embedded-report-libraries"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'id="embedded-subreports-data"' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'href="#taffish-subreport=' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'renderSubreportFromLocation' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'renderFastpSubreport(entry,data.libs)' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'appendScriptToCurrentDocument(libs.fastpPlotlyJs,"fastp-plotly")' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F 'document.write(htmlWithLibraries(entry,data.libs))' "$out/04_reports/ngs_qc_report.html" >/dev/null
grep -F '<a class="subreport-open-link"' "$out/04_reports/ngs_qc_report.html" >/dev/null
if grep -F 'href="about:blank"' "$out/04_reports/ngs_qc_report.html" >/dev/null; then
    echo "smoke: embedded report controls must not open about:blank." >&2
    exit 1
fi
if grep -F 'window.open("about:blank","_blank")' "$out/04_reports/ngs_qc_report.html" >/dev/null; then
    echo "smoke: embedded report renderer must not use about:blank document.write." >&2
    exit 1
fi
if grep -F 'https://opengene.org/plotly-1.2.0.min.js' "$out/04_reports/ngs_qc_report.html" >/dev/null; then
    echo "smoke: embedded fastp payload still references opengene Plotly CDN." >&2
    exit 1
fi
if grep -F 'https://cdn.plot.ly/plotly-1.2.0.min.js' "$out/04_reports/ngs_qc_report.html" >/dev/null; then
    echo "smoke: embedded fastp payload still references Plotly CDN fallback." >&2
    exit 1
fi
grep -F 'multiqc_report.html' "$out/04_reports/html_reports.tsv" >/dev/null
grep -F 'ok' "$out/04_reports/embedded_html_reports.tsv" >/dev/null
grep -F 'fastp' "$out/04_reports/embedded_html_reports.tsv" | grep -F 'ok' >/dev/null
if grep -F '	warn	' "$out/04_reports/embedded_html_reports.tsv" >/dev/null; then
    echo "smoke: embedded HTML reports should not have unresolved resources in the smoke fixture." >&2
    cat "$out/04_reports/embedded_html_reports.tsv" >&2
    exit 1
fi
grep -F '"template": {"name": "taffish-flow-report", "version": "0.1.0"}' "$out/04_reports/report.manifest.json" >/dev/null
grep -F 'Standalone report	ok' "$out/04_reports/quality_gates.tsv" >/dev/null
grep -F 'Standalone report	ok' "$out/04_reports/module_status.tsv" >/dev/null
grep -F 'Native HTML resources	ok' "$out/04_reports/quality_gates.tsv" >/dev/null
grep -F 'Native HTML resources	ok' "$out/04_reports/module_status.tsv" >/dev/null
grep -F 'advanced_step_args	set' "$out/04_reports/parameters.tsv" >/dev/null
if awk '/<script type="application\/json" id="embedded-subreports-data">/{exit} {print}' "$out/04_reports/ngs_qc_report.html" | grep -E '<link[^>]+rel="stylesheet"|<script[^>]+src=' >/dev/null; then
    echo "smoke: standalone report still depends on external CSS/JS." >&2
    exit 1
fi
if awk '/<script type="application\/json" id="embedded-subreports-data">/{exit} {print}' "$out/04_reports/ngs_qc_report.html" | grep -E 'createObjectURL|new Blob|srcdoc|<iframe' >/dev/null; then
    echo "smoke: standalone report uses a disallowed embedded-report opening strategy." >&2
    exit 1
fi
if command -v python3 >/dev/null 2>&1; then
    python3 -m json.tool "$out/run.manifest.json" >/dev/null
    python3 -m json.tool "$out/04_reports/report.manifest.json" >/dev/null
    python3 - "$out/04_reports/ngs_qc_report.html" <<'PY'
import json
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
libraries_match = re.search(r'<script type="application/json" id="embedded-report-libraries">\s*(.*?)\s*</script>', text, re.S)
if not libraries_match:
    raise SystemExit("missing embedded-report-libraries payload")
libraries = json.loads(libraries_match.group(1))
if "plotly.js v1.2.0" not in libraries.get("fastpPlotlyJs", ""):
    raise SystemExit("missing embedded fastp Plotly library")
match = re.search(r'<script type="application/json" id="embedded-subreports-data">\s*(.*?)\s*</script>', text, re.S)
if not match:
    raise SystemExit("missing embedded-subreports-data payload")
payload = json.loads(match.group(1))
if not payload:
    raise SystemExit("empty embedded subreport payload")
if not any(item.get("group") == "multiqc" for item in payload):
    raise SystemExit("missing embedded MultiQC payload")
if not all(item.get("html") for item in payload):
    raise SystemExit("one or more embedded reports have empty HTML payloads")
if any("plotly-1.2.0.min.js" in item.get("html", "") for item in payload if item.get("group") == "fastp"):
    raise SystemExit("fastp embedded payload still contains external Plotly loader")
PY
fi

stray=$(find "$run_dir" -mindepth 1 -maxdepth 1 ! -name smoke-out -print)
if [ -n "$stray" ]; then
    echo "smoke: flow wrote unexpected files outside outdir:" >&2
    printf '%s\n' "$stray" >&2
    exit 1
fi

echo "[SMOKE] ok"
