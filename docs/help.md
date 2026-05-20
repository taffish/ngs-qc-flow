ngs-qc-flow 0.1.0-r1

Purpose:
  Standard FASTQ quality-control flow for short-read NGS data before downstream
  analysis. r1 validates inputs, computes raw FASTQ statistics, runs raw FastQC,
  optionally cleans reads with fastp, runs clean-read QC, and creates a MultiQC
  report with provenance.

Usage:
  taf-ngs-qc-flow --samples samples.tsv --outdir qc-out [options]

  taf-ngs-qc-flow \
    --reads1 sample_R1.fastq.gz \
    --reads2 sample_R2.fastq.gz \
    --sample sample1 \
    --outdir qc-out \
    [options]

Required input:
  --samples PATH
      Tab-delimited sample table with columns: sample_id, read1, read2.
      Use either --samples or --reads1/--reads2/--sample.

  --reads1 PATH
      Single-sample read 1 FASTQ. Requires --sample.

  --reads2 PATH
      Optional single-sample read 2 FASTQ. If omitted, the sample is treated as
      single-end.

  --sample NAME
      Sample name for --reads1 mode. Allowed characters are letters, digits,
      dot, underscore, and dash.

  --outdir PATH, -o PATH
      Output directory. r1 refuses to run if PATH already exists.

Common options:
  --threads N, -t N
      Threads passed to SeqKit, FastQC, and fastp. Default: 1.

  --clean
      Enable fastp cleaning and clean-read statistics/FastQC. By default the
      flow runs raw QC only.

  --keep-intermediate
      Keep internal helper files under 02_intermediate/.

fastp options:
  --qualified-quality-phred N
      Pass fastp --qualified_quality_phred N.

  --length-required N
      Pass fastp --length_required N.

  --detect-adapter-for-pe
      Pass fastp --detect_adapter_for_pe for paired-end samples.

Advanced passthrough:
  --extra-fastqc-args "ARGS"
      Append extra arguments to each FastQC command.

  --extra-fastp-args "ARGS"
      Append extra arguments to each fastp command.

  --extra-multiqc-args "ARGS"
      Append extra arguments to the MultiQC command.

Sample table format:
  sample_id<TAB>read1<TAB>read2
  S1<TAB>data/S1_R1.fastq.gz<TAB>data/S1_R2.fastq.gz
  S2<TAB>data/S2.fastq.gz<TAB>

Rules:
  sample_id is required and unique.
  sample_id may contain only letters, digits, dot, underscore, and dash.
  read1 is required.
  read2 may be empty for single-end samples.
  Relative read paths in samples.tsv are resolved from the samples.tsv directory.

Output tree:
  <outdir>/00_inputs/
  <outdir>/01_logs/
  <outdir>/02_intermediate/
  <outdir>/03_results/raw_seqkit/
  <outdir>/03_results/raw_fastqc/
  <outdir>/03_results/clean_fastq/
  <outdir>/03_results/clean_seqkit/
  <outdir>/03_results/clean_fastqc/
  <outdir>/03_results/fastp/
  <outdir>/04_reports/
  <outdir>/run.manifest.json

Primary reports:
  <outdir>/04_reports/multiqc_report.html
  <outdir>/04_reports/flow_summary.tsv
  <outdir>/04_reports/versions.tsv
  <outdir>/04_reports/commands.sh
  <outdir>/04_reports/methods.txt

Dependencies:
  taf-fastqc 0.12.1-r1
  taf-fastp 1.3.3-r3
  taf-multiqc 1.35-r2
  taf-seqkit 2.13.0-r1

Boundaries:
  r1 does not download SRA data, run FastQ Screen, use a reference genome,
  merge lanes, process UMI-specific data, support long-read QC, manage complex
  adapter libraries, or infer sequencing platforms.

Wrapper options:
  -h, --help       Show this help.
  -v, --version    Show package and command version.
  --compile        Print generated shell code instead of running it.
