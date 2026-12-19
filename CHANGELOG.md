# silkrp/orbit: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v1.0.0dev - [date]

Initial release of silkrp/orbit, created with the [nf-core](https://nf-co.re/) template.

### `Added`

- Renamed from silkrp/coral to silkrp/orbit, to make room for short-read ecDNA reconstruction (AmpliconSuite) alongside CoRAL. The CoRAL steps, parameters, output folders and container (`quay.io/silkrp/coral:3.1.1`) keep their names.
- CoRAL v3.1.1 workflow: samtools index (if needed) -> CNVkit (unless `cns` supplied) -> `coral seed` -> `coral reconstruct` -> `coral cycle2bed` / `coral plot` -> AmpliconClassifier v2.0.1 (per-sample + merged tables).
- Samplesheet `sample,bam[,bai,cns,platform]`. `platform` is `long` (default) or `short`; one sample ID can appear once per platform.
- Short-read subworkflow (`SHORT_READ`): AmpliconSuite-pipeline v1.6.2 (CNVkit unless `cns` is given, then AmpliconArchitect and AmpliconClassifier), using the BioContainers image and the open-source Clarabel solver (no Mosek licence). Cohort tables are written to `summary/ampliconsuite_all_samples_*.tsv`. New options `--aa_cngain`, `--aa_cnsize_min` and `--aa_downsample`.
- The CoRAL steps moved into a long-read subworkflow (`LONG_READ`). Process names now start with `ORBIT:LONG_READ:` or `ORBIT:SHORT_READ:`.
- Docker image definition in `containers/coral/` (CoRAL, CNVkit + DNAcopy, samtools, SCIP, gurobipy, AmpliconClassifier).
- Gurobi licence staging (`--gurobi_license`) and SCIP alternative (`--solver scip`).
- Stub-based `-profile test`.
- `coral hsr` (candidate ecDNA integration sites, once per sample on cyclic segments) and `coral plot_cn` (genome-wide CN plot from the CNVkit .cnr), both on by default (`--skip_hsr`, `--skip_plot_cn`).

### `Fixed`

### `Dependencies`

### `Deprecated`
