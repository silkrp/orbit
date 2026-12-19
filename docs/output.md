# silkrp/orbit: Output

## Introduction

This document describes the output produced by the pipeline. Results are organised per sample under `<outdir>/<sample>/`, with cohort-level tables in `<outdir>/summary/`.

```
<outdir>/
├── <sample>/
│   ├── cnvkit/                 # only when CNVkit was run for this sample
│   ├── coral_seed/
│   ├── coral_reconstruct/
│   ├── coral_cycles_bed/
│   ├── coral_plots/
│   ├── coral_hsr/
│   ├── ampliconclassifier/
│   └── ampliconsuite/          # short-read samples
├── summary/
└── pipeline_info/
```

Long-read samples produce the `cnvkit/` and `coral_*/` folders and `ampliconclassifier/`. Short-read samples produce only `ampliconsuite/`. If one sample ID has both, both sets of folders appear under it.

Long-read samples whose copy number profile has no seed interval (no segment with CN >= `--seed_gain` spanning >= `--seed_min_size`) stop after `coral_seed`, and the log shows a warning for them. Samples whose reconstruction produced no cycles are not passed to AmpliconClassifier.

## Pipeline overview

- [CNVkit](#cnvkit) - genome-wide copy number
- [CoRAL seed](#coral-seed) - seed amplified intervals
- [CoRAL reconstruct](#coral-reconstruct) - breakpoint graphs and cycles
- [CoRAL cycle2bed](#coral-cycle2bed) - cycles as BED
- [CoRAL plot](#coral-plot) - amplicon plots and genome-wide CN plot
- [CoRAL hsr](#coral-hsr) - candidate ecDNA integration sites
- [AmpliconClassifier](#ampliconclassifier) - ecDNA / BFB / complex / linear calls
- [AmpliconSuite](#ampliconsuite) - short-read reconstruction and classification
- [Pipeline information](#pipeline-information)

### CNVkit

<details markdown="1">
<summary>Output files</summary>

- `<sample>/cnvkit/`
  - `<sample>.cns`: segmented log2 copy ratios. This file is passed to CoRAL.
  - `<sample>.cnr`: bin-level copy ratios.
  - `<sample>.call.cns`: segments with integer copy number calls.
  - `<sample>-scatter.png`, `<sample>-diagram.pdf`: genome-wide plots.

</details>

### CoRAL seed

<details markdown="1">
<summary>Output files</summary>

- `<sample>/coral_seed/`
  - `<sample>_CNV_SEEDS.bed`: seed amplification intervals used by `reconstruct`.
  - `<sample>_CNV_CALLS.bed`: all CN segments with absolute copy number (used by AmpliconRepository for CN plots).

</details>

### CoRAL reconstruct

<details markdown="1">
<summary>Output files</summary>

- `<sample>/coral_reconstruct/`
  - `<sample>_amplicon<N>_graph.txt`: breakpoint graph for each amplicon, in AmpliconArchitect format. It holds sequence, concordant and discordant edges with predicted CN, plus path constraints and amplicon intervals.
  - `<sample>_amplicon<N>_cycles.txt`: reconstructed cycles and paths with copy counts.
  - `<sample>_summary.txt`: per-amplicon summary.
  - `<sample>_reconstruct.log`: CoRAL log.
  - `<sample>_amplicon<N>_model.lp` / `.log`, `models/`: solver models and logs, for diagnostics only.

</details>

These files are interchangeable with AmpliconArchitect output, so they can be used directly with `coral cycle`, `coral plot` and AmpliconClassifier.

### CoRAL cycle2bed

<details markdown="1">
<summary>Output files</summary>

- `<sample>/coral_cycles_bed/<sample>_amplicon<N>_cycles.bed`: one row per cycle segment. Columns: `chr, start, end, orientation, cycle_id, iscyclic, weight`.

</details>

### CoRAL plot

<details markdown="1">
<summary>Output files</summary>

- `<sample>/coral_plots/`
  - `<sample>_amplicon<N>_graph.{png,pdf}`: breakpoint graph with a coverage track. Coverage comes from the BAM when `--plot_with_bam` is set, otherwise from the graph file.
  - `<sample>_amplicon<N>_cycles.{png,pdf}`: reconstructed cycles and paths.
  - Legend figures for the graph plots.
  - `<sample>_cn.pdf`: genome-wide copy number from the CNVkit `.cnr` file (`coral plot_cn`). Only for samples where the pipeline ran CNVkit.

</details>

### CoRAL hsr

Experimental. Looks for long reads that join the ecDNA to a chromosome, which could mark where the ecDNA has integrated as a homogeneously staining region (HSR). Treat any hits as candidates for follow-up.

<details markdown="1">
<summary>Output files</summary>

- `<sample>/coral_hsr/`
  - `<sample>_ecdna_cycles.bed`: the cyclic (ecDNA) segments from all amplicons of the sample, used as input.
  - `<sample>_hsr.txt`: CoRAL's report. Each `Breakpoint ... Support = N` line is a candidate integration point with its long-read support.
  - `<sample>_integration_sites.png`: genome-wide plot of the candidate integration points.

</details>

The step runs once per sample, because it reads the whole BAM. It uses the diploid coverage that `coral reconstruct` estimated, taken from the reconstruct log. Samples with no cyclic structures only get `<sample>_ecdna_cycles.bed`.

### AmpliconClassifier

<details markdown="1">
<summary>Output files</summary>

- `<sample>/ampliconclassifier/`
  - `<sample>_amplicon_classification_profiles.tsv`: **the main result**. For each amplicon it gives `amplicon_decomposition_class` and the `ecDNA+`, `BFB+` and `FAN+` flags.
  - `<sample>_result_table.tsv` / `_result_data.json`: summary table per focal amplification, in the format AmpliconRepository uses.
  - `<sample>_gene_list.tsv`, `<sample>_lncRNA_list.tsv`: genes on each feature.
  - `<sample>_feature_basic_properties.tsv`, `_feature_complexity.tsv`, `_ecDNA_counts.tsv`, `_ecDNA_context_calls.tsv`, `_feature_similarity_scores.tsv`, `_fan_calls.tsv`
  - `<sample>_classification_bed_files/`, `<sample>_SV_summaries/`, `<sample>_annotated_cycles_files/`
  - `<sample>.log`

- `summary/`
  - `all_samples_amplicon_classification_profiles.tsv`: classification profiles merged across all long-read samples.
  - `all_samples_result_table.tsv`: result tables merged across all long-read samples.

</details>

### AmpliconSuite

Short-read samples only.

<details markdown="1">
<summary>Output files</summary>

- `<sample>/ampliconsuite/`: the AmpliconSuite-pipeline output directory.
  - `<sample>_cnvkit_output/`: CNVkit copy number (only when no `cns` was given).
  - `<sample>_CNV_CALLS.bed` (when CNVkit was run) and `<sample>_AA_CNV_SEEDS.bed`: copy number calls and the filtered seed regions passed to AmpliconArchitect.
  - `<sample>_AA_results/`: AmpliconArchitect output: `<sample>_amplicon<N>_graph.txt` and `_cycles.txt` (breakpoint graph and decomposition), `<sample>_amplicon<N>.png/.pdf` (amplicon plots), `<sample>_summary.txt`.
  - `<sample>_classification/`: AmpliconClassifier output, with the same files as [AmpliconClassifier](#ampliconclassifier) above. **`<sample>_amplicon_classification_profiles.tsv` is the main result.**
  - `<sample>_run_metadata.json`, `<sample>_sample_metadata.json`, `<sample>_finish_flag.txt`, plus the run and timing logs.

- `summary/`
  - `ampliconsuite_all_samples_amplicon_classification_profiles.tsv`: classification profiles merged across all short-read samples.
  - `ampliconsuite_all_samples_result_table.tsv`: result tables merged across all short-read samples.

</details>

### Pipeline information

<details markdown="1">
<summary>Output files</summary>

- `pipeline_info/`
  - Reports generated by Nextflow: `execution_report.html`, `execution_timeline.html`, `execution_trace.txt` and `pipeline_dag.dot`/`pipeline_dag.svg`.
  - Reformatted samplesheet files used as input to the pipeline: `samplesheet.valid.csv`.
  - Parameters used by the pipeline run: `params.json`.
  - `coral_software_versions.yml`: versions of all tools used.

</details>

[Nextflow](https://www.nextflow.io/docs/latest/tracing.html) provides excellent functionality for generating various reports relevant to the running and execution of the pipeline. This will allow you to troubleshoot errors with the running of the pipeline, and also provide you with other information such as launch commands, run times and resource usage.
