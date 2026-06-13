# ngs-qc-flow

`taf-ngs-qc-flow` is a foundation TAFFISH flow for short-read FASTQ quality
control before downstream analysis. It validates a single sample or a
multi-sample TSV, computes raw FASTQ statistics, runs raw FastQC, optionally
cleans reads with fastp, runs clean-read QC, aggregates evidence with MultiQC,
and writes a TAFFISH standalone project-level QC report.

Package identity:

- name: `ngs-qc-flow`
- command: `taf-ngs-qc-flow`
- kind: `flow`
- version: `0.2.0-r1`
- license: Apache-2.0
- repository: <https://github.com/taffish/ngs-qc-flow>

## Flow Position

`ngs-qc-flow` is meant to be the first reusable checkpoint for short-read NGS
FASTQ data:

```text
FASTQ files or samples.tsv
-> input validation
-> raw SeqKit stats and FastQC
-> optional fastp cleaning
-> clean SeqKit stats and FastQC
-> MultiQC and TAFFISH standalone QC report
-> downstream RNA-seq, variant calling, assembly, metagenomics, or other flows
```

It is intentionally reference-free. It tells you whether the FASTQ files are
technically plausible and how cleaning changed them; it does not decide whether
the reads map well to a genome or support a specific biological conclusion.

## Scope

This flow supports:

- single-end FASTQ
- paired-end FASTQ
- multi-sample `samples.tsv`
- raw `seqkit stats`
- raw FastQC
- optional fastp cleaning with `--clean`
- clean `seqkit stats`
- clean FastQC
- native MultiQC report generation
- TAFFISH standalone QC report with embedded local HTML payloads
- shared `taffish-flow-report` template shell, navigation, bilingual text,
  report manifest, quality gates, module status, warnings, methods, and
  glossary layers
- fixed output tree under `<outdir>/`
- provenance files: `commands.sh`, `versions.tsv`, `methods.txt`,
  `flow_summary.tsv`, `report.manifest.json`, `quality_gates.tsv`,
  `module_status.tsv`, `parameters.tsv`, `warnings.tsv`,
  `methods_summary.tsv`, `glossary.tsv`, `html_reports.tsv`,
  `embedded_html_reports.tsv`, and `run.manifest.json`

This flow does not perform SRA download, FastQ Screen contamination screening,
reference-genome QC, lane merging, UMI-specific processing, long-read QC,
complex adapter-library management, or automatic platform detection.

## Dependencies

The flow depends only on version-pinned TAFFISH tool apps for biological work:

| Dependency | Version | Role |
| --- | --- | --- |
| `taf-fastqc` | `0.12.1-r1` | raw and clean FastQC reports |
| `taf-fastp` | `1.3.3-r3` | optional read cleaning |
| `taf-multiqc` | `1.35-r2` | final report aggregation |
| `taf-seqkit` | `2.13.0-r2` | FASTQ statistics |

The script also uses ordinary shell utilities (`sh`, `awk`, `sed`, `date`,
`dirname`, `mkdir`, `chmod`, `find`, `sort`, `wc`, and `tr`) for validation,
tabular bookkeeping, report assembly, and provenance. It does not call
host-installed `fastqc`, `fastp`, `multiqc`, or `seqkit`.

## Input Formats

### `samples.tsv`

`samples.tsv` must be tab-delimited with exactly this header:

```text
sample_id	read1	read2
S1	data/S1_R1.fastq.gz	data/S1_R2.fastq.gz
S2	data/S2_R1.fastq.gz	data/S2_R2.fastq.gz
S3	data/S3.fastq.gz
```

Rules:

- `sample_id` is required and must be unique.
- `sample_id` may contain only letters, digits, `.`, `_`, and `-`.
- `read1` is required.
- `read2` may be empty; an empty `read2` means single-end.
- Relative read paths are resolved relative to the directory containing
  `samples.tsv`.
- Read files must already exist and be readable.

For a one-off single sample, use `--reads1`, optional `--reads2`, and
`--sample` instead of `--samples`.

## Usage

Single paired-end sample:

```sh
taf-ngs-qc-flow \
  --reads1 sample_R1.fastq.gz \
  --reads2 sample_R2.fastq.gz \
  --sample sample1 \
  --outdir qc-out \
  --threads 4
```

Multi-sample raw QC:

```sh
taf-ngs-qc-flow \
  --samples samples.tsv \
  --outdir qc-out \
  --threads 8
```

Run optional fastp cleaning:

```sh
taf-ngs-qc-flow \
  --samples samples.tsv \
  --outdir qc-out \
  --threads 8 \
  --clean
```

The default is raw QC only. Cleaned FASTQ files are produced only when
`--clean` is set.

## Parameters

Required input/output:

- `--samples PATH`: multi-sample TSV.
- `--reads1 PATH`: single-sample read 1 FASTQ.
- `--reads2 PATH`: optional single-sample read 2 FASTQ.
- `--sample NAME`: sample name for `--reads1` mode.
- `--outdir PATH`: output directory; existing paths are refused.

Common controls:

- `--threads N`: threads passed to SeqKit, FastQC, and fastp; default `1`.
- `--clean`: run fastp and clean-read QC.
- `--keep-intermediate`: keep helper files under `02_intermediate/`.
- `--qualified-quality-phred N`: pass fastp `--qualified_quality_phred N`.
- `--length-required N`: pass fastp `--length_required N`.
- `--detect-adapter-for-pe`: pass fastp `--detect_adapter_for_pe` for
  paired-end samples.

Compatibility passthrough retained from `0.1.0-r2`:

- `--extra-fastqc-args "ARGS"`: append extra FastQC arguments.
- `--extra-fastp-args "ARGS"`: append extra fastp arguments.
- `--extra-multiqc-args "ARGS"`: append extra MultiQC arguments.

Extra argument strings are appended to the underlying command and are recorded
in `04_reports/commands.sh` and `run.manifest.json`. Avoid putting secrets in
extra argument strings.

## Advanced Per-Step Passthrough

Version `0.2.0-r1` adds TAFFISH step-scoped passthrough slots. These slots are
empty by default, are not required for normal use, and only affect the named
native call site when explicitly supplied.

Syntax:

```sh
taf-ngs-qc-flow \
  --samples samples.tsv \
  --outdir qc-out \
  --clean \
  @fastp-pe-step: --cut_front @: \
  @multiqc-step: --title ngs-qc @:
```

Slots:

| Slot | Native call site | Typical use | Risk |
| --- | --- | --- | --- |
| `@raw-seqkit-stats-step: ... @:` | raw `seqkit stats` | Add SeqKit stats switches such as `-a` | Do not change output redirection. |
| `@raw-fastqc-step: ... @:` | raw FastQC for each sample | Add FastQC switches such as `--nogroup` | Do not change output directories. |
| `@fastp-pe-step: ... @:` | paired-end fastp call | Tune native fastp filtering/trimming options | Overly strict trimming can remove too many reads. |
| `@fastp-se-step: ... @:` | single-end fastp call | Tune native fastp filtering/trimming options | Keep SE and PE behavior intentionally separate. |
| `@clean-seqkit-stats-step: ... @:` | clean `seqkit stats` | Add SeqKit stats switches for cleaned FASTQ | Only runs with `--clean`. |
| `@clean-fastqc-step: ... @:` | clean FastQC for each sample | Add FastQC switches for cleaned FASTQ | Only runs with `--clean`. |
| `@multiqc-step: ... @:` | MultiQC aggregation | Add native MultiQC options such as `--title` | The flow forces `--filename multiqc_report.html` after passthrough arguments to protect the report contract. |

The general syntax is documented in the
[TAFFISH Flow Developer Guide (English)](https://github.com/taffish/taffish-docs/blob/main/en/taf-flow-developer-guide.en.md)
and [TAFFISH Flow 开发者指南（中文）](https://github.com/taffish/taffish-docs/blob/main/zh/taf-flow-developer-guide.cn.md).

Compatibility order is:

```text
stable flow arguments -> legacy --extra-* arguments -> @step: arguments
```

Prefer stable top-level parameters for routine work. Use `@step:` when a native
tool option is needed for a special dataset, an edge-case resource constraint,
or expert-level QC tuning.

## Output Layout

All flow-created outputs are written under `<outdir>/`:

```text
qc-out/
  00_inputs/
    samples.normalized.tsv
    input_files.tsv
  01_logs/
    flow.log
    steps/
  02_intermediate/
    clean_files.tsv
    step_scripts/
  03_results/
    raw_seqkit/
      raw_fastq_stats.tsv
    raw_fastqc/
      <sample_id>/
    clean_fastq/
    clean_seqkit/
      clean_fastq_stats.tsv        # only with --clean
    clean_fastqc/
      <sample_id>/                 # only with --clean
    fastp/
      <sample_id>.fastp.html       # only with --clean
      <sample_id>.fastp.json       # only with --clean
  04_reports/
    ngs_qc_report.html
    multiqc_report.html
    multiqc_data/
    flow_summary.tsv
    html_reports.tsv
    embedded_html_reports.tsv
    report_files.tsv
    report.manifest.json
    quality_gates.tsv
    module_status.tsv
    parameters.tsv
    warnings.tsv
    methods_summary.tsv
    glossary.tsv
    report_template_version.txt
    versions.tsv
    commands.sh
    methods.txt
  run.manifest.json
```

Key outputs:

- `04_reports/ngs_qc_report.html`: TAFFISH standalone project-level QC report.
  It is rendered against the shared `taffish-flow-report` template contract,
  embeds the real TAFFISH logo, CSS, and JavaScript, includes bilingual report
  sections, and stores local HTML payloads for MultiQC/FastQC/fastp reports
  when present.
- `04_reports/multiqc_report.html`: native MultiQC report retained for audit
  and direct inspection.
- `04_reports/report.manifest.json`: template-compatible report manifest
  listing sections, assets, and embedded native HTML reports.
- `04_reports/quality_gates.tsv`, `module_status.tsv`, `parameters.tsv`,
  `warnings.tsv`, `methods_summary.tsv`, and `glossary.tsv`: report support
  layers used by the HTML and retained for audit.
- `04_reports/flow_summary.tsv`: per-sample input and clean-output summary.
- `04_reports/html_reports.tsv`: index of local HTML reports discovered by the
  flow.
- `04_reports/embedded_html_reports.tsv`: source path, source bytes, embedded
  bytes, and bundling status for HTML payloads stored in the standalone report.
  fastp Plotly JavaScript is bundled once into the standalone report library
  payload and injected when fastp native pages are opened. If a future native
  HTML page still declares unresolved external render resources, the row is
  marked `warn` and the `unresolved_resources` column records the resource
  instead of hiding the limitation.
- `04_reports/commands.sh`: exact commands and helper scripts used by the flow.
- `04_reports/versions.tsv`: flow and dependency version pins.
- `run.manifest.json`: machine-readable parameters, dependencies, samples,
  advanced step arguments, report template version, and key output paths.

## Data Flow and Contracts

1. Validate command-line inputs and normalize the sample table.
2. Run `taf-seqkit-v2.13.0-r2 seqkit stats` on raw FASTQ files.
3. Run `taf-fastqc-v0.12.1-r1 fastqc` on raw FASTQ files.
4. If `--clean` is set, run `taf-fastp-v1.3.3-r3 fastp`.
5. If `--clean` is set, run clean-read SeqKit stats and FastQC.
6. Run `taf-multiqc-v1.35-r2 multiqc` on `03_results/`.
7. Render `04_reports/ngs_qc_report.html` from the shared
   `taffish-flow-report` template contract, including nested navigation,
   bilingual labels, quality gates, and embedded native QC subreports.
8. Write provenance and manifest files.

The flow manages all standard output paths. Do not use advanced passthrough to
override output file names or output directories unless the flow explicitly
protects that contract. For MultiQC, `ngs-qc-flow` appends
`--filename multiqc_report.html` after passthrough arguments so options such as
`--title` do not move the expected report.

## Resource Notes

For small projects, `--threads 2` to `--threads 4` is usually enough. FastQC
and fastp can benefit from more threads for many samples, but this flow runs
samples serially to keep logging and outputs simple. Disk usage is roughly the
size of the input FASTQ plus FastQC/MultiQC reports; with `--clean`, budget for
an additional cleaned FASTQ set.

The standalone report embeds native HTML report payloads, so it is larger than
a plain HTML index. For large projects, keep the full output directory for
audit and downstream use even though `ngs_qc_report.html` is intended to remain
readable as a single file.

Native HTML subreports are preserved as original program-generated payloads.
Most MultiQC/FastQC pages are already self-contained. fastp HTML normally
declares external Plotly CDN resources, so `ngs-qc-flow` strips those loaders
from the embedded fastp payload and stores Plotly 1.2.0 once inside
`ngs_qc_report.html`. If another upstream report declares unresolved external
resources, the flow records the issue as `warn` in `embedded_html_reports.tsv`
and in the report quality gates instead of hiding it.

The flow has no GPU requirement and does not download reference data or online
resources during the main path. Platform support follows the four dependency
apps listed above; the flow itself is shell-native.

## Report Interpretation

Open `04_reports/ngs_qc_report.html` first. It gives a project-level view of
sample counts, FASTQ layout, cleaning status, embedded native reports, and
main deliverables. Then open the embedded MultiQC report for module-level
plots and per-sample details.

QC warnings are screening signals, not final biological conclusions. Common
FastQC warnings can be expected for some library types, organisms, read
lengths, or targeted protocols. Interpret warnings together with experimental
design and downstream needs.

## Troubleshooting

- If the flow stops early, check `01_logs/flow.log` first and then the matching
  file under `01_logs/steps/`.
- Step names match the data-flow stages, such as `raw_seqkit_stats`,
  `raw_fastqc.<sample_id>`, `fastp.<sample_id>`, `multiqc`, and report output
  checks in the manifest.
- If `<outdir>` already exists, choose a new output directory. This flow does
  not implement `--resume` or `--force`.
- If an advanced `@step:` option causes an upstream tool error, remove that
  passthrough and rerun with only stable flow parameters.

## Testing

`tests/smoke.sh` builds the flow and runs a tiny fixture containing one
paired-end sample and one single-end sample through `--clean`. It checks help,
dependency versions, raw stats, raw FastQC reports, fastp reports, cleaned
FASTQ files, clean FastQC reports, MultiQC output, the TAFFISH standalone
report, the shared report-template markers, embedded HTML payload JSON,
report manifest/support TSVs, advanced `@step:` provenance, `commands.sh`,
`versions.tsv`, `methods.txt`, `flow_summary.tsv`, and `run.manifest.json`.

The smoke test is a packaging and integration check. It is not a full
scientific validation of QC metrics.

`tests/test-real-run.sh` is a maintainer-facing local inspection run. It builds
the current wrapper and writes a reusable output tree to
`tests/test-real-run-out/` so the TAFFISH report and native QC reports can be
opened manually:

```sh
tests/test-real-run.sh
```

The directory is ignored by Git. Re-run with
`TAFFISH_NGS_QC_REAL_OVERWRITE=1 tests/test-real-run.sh` to replace the local
inspection output, or set `TAFFISH_NGS_QC_REAL_OUT=/path/to/outdir` to write
elsewhere.

## License and Citation

TAFFISH app packaging: Apache-2.0.

Upstream tools keep their own license and citation requirements. See each
dependency app and upstream project for details:

- FastQC: <https://www.bioinformatics.babraham.ac.uk/projects/fastqc/>
- fastp: <https://github.com/OpenGene/fastp>
- MultiQC: <https://multiqc.info/>
- SeqKit: <https://bioinf.shenwei.me/seqkit/>

The standalone report bundles Plotly.js 1.2.0 for offline rendering of native
fastp charts. Plotly.js is distributed under the MIT license, and the bundled
minified library retains its upstream license header inside the generated
report payload.
