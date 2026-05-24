# ngs-qc-flow

`taf-ngs-qc-flow` is a foundation TAFFISH flow for short-read FASTQ quality
control before downstream analysis. It validates a single sample or a
multi-sample TSV, computes raw FASTQ statistics, runs raw FastQC, optionally
cleans reads with fastp, runs clean-read QC, and creates a MultiQC report with
provenance files.

Package identity:

- name: `ngs-qc-flow`
- command: `taf-ngs-qc-flow`
- kind: `flow`
- version: `0.1.0-r2`
- license: Apache-2.0

## Scope

r2 is intentionally small and stable. It supports:

- single-end FASTQ
- paired-end FASTQ
- multi-sample `samples.tsv`
- raw `seqkit stats`
- raw FastQC
- optional fastp cleaning with `--clean`
- clean `seqkit stats`
- clean FastQC
- MultiQC report generation
- fixed output tree under `<outdir>/`
- provenance files: `commands.sh`, `versions.tsv`, `methods.txt`,
  `flow_summary.tsv`, and `run.manifest.json`

r2 does not perform SRA download, FastQ Screen contamination screening,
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
`dirname`, `mkdir`, and `chmod`) for validation, tabular bookkeeping, and
provenance. It does not call host-installed `fastqc`, `fastp`, `multiqc`, or
`seqkit`.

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

## Sample Table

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

## Parameters

Required input/output:

- `--samples PATH`: multi-sample TSV.
- `--reads1 PATH`: single-sample read 1 FASTQ.
- `--reads2 PATH`: optional single-sample read 2 FASTQ.
- `--sample NAME`: sample name for `--reads1` mode.
- `--outdir PATH`: output directory; r2 refuses to run if it already exists.

Common controls:

- `--threads N`: threads passed to SeqKit, FastQC, and fastp; default `1`.
- `--clean`: run fastp and clean-read QC.
- `--keep-intermediate`: keep internal JSON helper files under
  `02_intermediate/`.

Advanced passthrough:

- `--extra-fastqc-args "ARGS"`: append extra FastQC arguments.
- `--extra-fastp-args "ARGS"`: append extra fastp arguments.
- `--extra-multiqc-args "ARGS"`: append extra MultiQC arguments.
- `--qualified-quality-phred N`: pass fastp `--qualified_quality_phred N`.
- `--length-required N`: pass fastp `--length_required N`.
- `--detect-adapter-for-pe`: pass fastp `--detect_adapter_for_pe` for
  paired-end samples.

Extra argument strings are appended to the underlying command and are recorded
in `04_reports/commands.sh` and `run.manifest.json`. Avoid putting secrets in
extra argument strings.

## Outputs

All flow-created outputs are written under `<outdir>/`:

```text
<outdir>/
  00_inputs/
    samples.normalized.tsv
    input_files.tsv
  01_logs/
    flow.log
    steps/
  02_intermediate/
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
    multiqc_report.html
    multiqc_data/
    flow_summary.tsv
    versions.tsv
    commands.sh
    methods.txt
  run.manifest.json
```

Key files:

- `04_reports/multiqc_report.html`: the main report to open first.
- `04_reports/flow_summary.tsv`: per-sample input and clean-output summary.
- `04_reports/commands.sh`: exact commands executed by the flow.
- `04_reports/versions.tsv`: flow and dependency version pins.
- `run.manifest.json`: machine-readable parameters, dependencies, samples, and
  key output paths.

## Data Flow

1. Validate command-line inputs and normalize the sample table.
2. Run `taf-seqkit-v2.13.0-r2 seqkit stats` on raw FASTQ files.
3. Run `taf-fastqc-v0.12.1-r1 fastqc` on raw FASTQ files.
4. If `--clean` is set, run `taf-fastp-v1.3.3-r3 fastp`.
5. If `--clean` is set, run clean-read SeqKit stats and FastQC.
6. Run `taf-multiqc-v1.35-r2 multiqc` on `03_results/`.
7. Write reports and provenance files.

## Resource Notes

For small projects, `--threads 2` to `--threads 4` is usually enough. FastQC and
fastp can benefit from more threads for many samples, but this r2 flow runs
samples serially to keep logging and outputs simple. Disk usage is roughly the
size of the input FASTQ plus FastQC/MultiQC reports; with `--clean`, budget for
an additional cleaned FASTQ set.

The flow has no GPU requirement and does not download reference data or online
resources during the main path. Platform support follows the four dependency
apps listed above; r2 itself is a shell-native flow.

## Troubleshooting

If the flow stops early, check `01_logs/flow.log` first and then the matching
file under `01_logs/steps/`. Step names match the data-flow stages, such as
`raw_seqkit_stats`, `raw_fastqc.<sample_id>`, `fastp.<sample_id>`, and
`multiqc`.

If a dependency wrapper such as `taf-fastqc-v0.12.1-r1` is missing, install or
expose the dependency app before running the flow. If `<outdir>` already exists,
choose a new output directory; r2 does not implement `--resume` or `--force`.

## Smoke Test

`tests/smoke.sh` builds the flow and runs a tiny fixture containing one
paired-end sample and one single-end sample through `--clean`. It checks help,
dependency versions, raw stats, raw FastQC reports, fastp reports, cleaned
FASTQ files, clean FastQC reports, MultiQC output, provenance files, and current
directory cleanliness. It is a packaging and integration smoke test, not a full
scientific validation of QC metrics.
