# silkrp/coral: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v1.0.0dev - [date]

Initial release of silkrp/coral, created with the [nf-core](https://nf-co.re/) template.

### `Added`

- CoRAL v3.1.1 workflow: samtools index (if needed) -> CNVkit (unless `cns` supplied) -> `coral seed` -> `coral reconstruct` -> `coral cycle2bed` / `coral plot` -> AmpliconClassifier v2.0.1 (per-sample + merged tables).
- Samplesheet `sample,bam[,bai,cns]`.
- Docker image definition in `containers/coral/` (CoRAL, CNVkit + DNAcopy, samtools, SCIP, gurobipy, AmpliconClassifier).
- Gurobi licence staging (`--gurobi_license`) and SCIP alternative (`--solver scip`).
- Stub-based `-profile test`.
- `coral hsr` (candidate ecDNA integration sites, once per sample on cyclic segments) and `coral plot_cn` (genome-wide CN plot from the CNVkit .cnr), both on by default (`--skip_hsr`, `--skip_plot_cn`).

### `Fixed`

### `Dependencies`

### `Deprecated`
