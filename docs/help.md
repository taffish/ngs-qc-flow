taf-ngs-qc-flow 0.2.0-r1

Purpose:
  FASTQ quality-control flow for short-read NGS data. It validates sample
  inputs, runs raw SeqKit statistics and FastQC, optionally cleans reads with
  fastp, runs clean-read QC, aggregates evidence with MultiQC, and writes a
  TAFFISH standalone QC report.

Usage:
  taf-ngs-qc-flow --samples samples.tsv --outdir qc-out [options]

  taf-ngs-qc-flow \
    --reads1 sample_R1.fastq.gz \
    --reads2 sample_R2.fastq.gz \
    --sample sample1 \
    --outdir qc-out \
    [options]

Required inputs:
  --samples PATH              TSV with columns: sample_id, read1, read2.
                              Use either --samples or --reads1 mode.
  --reads1 PATH               Single-sample read 1 FASTQ. Requires --sample.
  --reads2 PATH               Optional read 2 FASTQ for paired-end input.
  --sample NAME               Sample name for --reads1 mode.
  --outdir DIR, -o DIR        Dedicated output directory. Existing paths are
                              refused.

Common options:
  --threads N, -t N           Threads for SeqKit, FastQC, and fastp. Default: 1.
  --clean                     Enable fastp cleaning and clean-read QC.
  --keep-intermediate         Keep helper files under 02_intermediate/.
  --qualified-quality-phred N Pass fastp --qualified_quality_phred N.
  --length-required N         Pass fastp --length_required N.
  --detect-adapter-for-pe     Pass fastp --detect_adapter_for_pe for PE data.

Compatibility passthrough:
  --extra-fastqc-args "ARGS"  Legacy extra arguments for FastQC.
  --extra-fastp-args "ARGS"   Legacy extra arguments for fastp.
  --extra-multiqc-args "ARGS" Legacy extra arguments for MultiQC.

Advanced step passthrough:
  Optional expert syntax:
    @step-name: --native-tool-option value @:

  Available slots:
    Raw QC:
      @raw-seqkit-stats-step:
      @raw-fastqc-step:
    Cleaning:
      @fastp-pe-step:
      @fastp-se-step:
    Clean QC:
      @clean-seqkit-stats-step:
      @clean-fastqc-step:
    Aggregation:
      @multiqc-step:

  These slots are empty by default and are not needed for normal runs. They
  are appended to the named native tool call site and are recorded in
  commands.sh and run.manifest.json.

Sample table:
  sample_id<TAB>read1<TAB>read2
  S1<TAB>data/S1_R1.fastq.gz<TAB>data/S1_R2.fastq.gz
  S2<TAB>data/S2.fastq.gz<TAB>

Rules:
  sample_id is required, unique, and may contain only letters, digits, dot,
  underscore, and dash. read1 is required. Empty read2 means single-end.
  Relative read paths are resolved from the samples.tsv directory.

Key outputs:
  <outdir>/03_results/raw_seqkit/raw_fastq_stats.tsv
  <outdir>/03_results/raw_fastqc/
  <outdir>/03_results/fastp/                 only with --clean
  <outdir>/03_results/clean_seqkit/          only with --clean
  <outdir>/03_results/clean_fastqc/          only with --clean
  <outdir>/04_reports/ngs_qc_report.html     standalone TAFFISH QC report
  <outdir>/04_reports/multiqc_report.html    native MultiQC report
  <outdir>/04_reports/report.manifest.json   report-template manifest
  <outdir>/04_reports/quality_gates.tsv      report-level QC checks
  <outdir>/04_reports/module_status.tsv      status per report module
  <outdir>/04_reports/parameters.tsv         parameters used by the report
  <outdir>/04_reports/warnings.tsv           interpretation warnings
  <outdir>/04_reports/methods_summary.tsv    report methods layer
  <outdir>/04_reports/glossary.tsv           reader-support glossary
  <outdir>/04_reports/flow_summary.tsv
  <outdir>/04_reports/commands.sh
  <outdir>/04_reports/versions.tsv
  <outdir>/04_reports/methods.txt
  <outdir>/run.manifest.json

Report notes:
  ngs_qc_report.html follows the shared TAFFISH flow-report template contract.
  It is designed as a standalone HTML entry point with the real TAFFISH logo,
  inline CSS/JS, and embedded native MultiQC/FastQC/fastp HTML payloads that
  open as separate local pages from the single report.
  fastp Plotly rendering JavaScript is bundled into the report library payload,
  so fastp native charts remain viewable offline. Any future native HTML page
  that still declares external render resources is marked warn in
  embedded_html_reports.tsv and in the report quality gates.

Example:
  taf-ngs-qc-flow \
    --samples samples.tsv \
    --outdir qc-out \
    --threads 8 \
    --clean \
    @fastp-pe-step: --cut_front @: \
    @multiqc-step: --title ngs-qc @:

Dependencies:
  taf-fastqc 0.12.1-r1
  taf-fastp 1.3.3-r3
  taf-multiqc 1.35-r2
  taf-seqkit 2.13.0-r2

Boundaries:
  This flow does not download SRA data, run FastQ Screen, use a reference
  genome, merge lanes, apply UMI-specific logic, process long reads, manage
  complex adapter libraries, or infer sequencing platforms.

Detailed documentation:
  https://github.com/taffish/ngs-qc-flow

Wrapper options:
  taf-ngs-qc-flow --help       Show this TAFFISH help.
  taf-ngs-qc-flow --version    Show TAFFISH wrapper version.
  taf-ngs-qc-flow --compile    Compile the TAFFISH wrapper.
