# silkrp/orbit

[![GitHub Actions CI Status](https://github.com/silkrp/orbit/actions/workflows/ci.yml/badge.svg)](https://github.com/silkrp/orbit/actions/workflows/ci.yml)
[![GitHub Actions Linting Status](https://github.com/silkrp/orbit/actions/workflows/linting.yml/badge.svg)](https://github.com/silkrp/orbit/actions/workflows/linting.yml)[![Cite with Zenodo](http://img.shields.io/badge/DOI-10.5281/zenodo.XXXXXXX-1073c8?labelColor=000000)](https://doi.org/10.5281/zenodo.XXXXXXX)
[![nf-test](https://img.shields.io/badge/unit_tests-nf--test-337ab7.svg)](https://www.nf-test.com)

[![Nextflow](https://img.shields.io/badge/nextflow%20DSL2-%E2%89%A524.04.2-23aa62.svg)](https://www.nextflow.io/)
[![run with conda](http://img.shields.io/badge/run%20with-conda-3EB049?labelColor=000000&logo=anaconda)](https://docs.conda.io/en/latest/)
[![run with docker](https://img.shields.io/badge/run%20with-docker-0db7ed?labelColor=000000&logo=docker)](https://www.docker.com/)
[![run with singularity](https://img.shields.io/badge/run%20with-singularity-1d355c.svg?labelColor=000000)](https://sylabs.io/docs/)
[![Launch on Seqera Platform](https://img.shields.io/badge/Launch%20%F0%9F%9A%80-Seqera%20Platform-%234256e7)](https://cloud.seqera.io/launch?pipeline=https://github.com/silkrp/orbit)

## Introduction

**silkrp/orbit** reconstructs focal amplifications and extrachromosomal DNA (ecDNA) from whole-genome sequencing, and classifies each amplicon (ecDNA, BFB, complex non-cyclic, linear) with [AmpliconClassifier](https://github.com/AmpliconSuite/AmpliconClassifier). The `platform` column in the samplesheet picks the method for each sample:

- **Long reads** (ONT / PacBio): [CoRAL](https://github.com/AmpliconSuite/CoRAL) v3.1.1, then AmpliconClassifier v2.0.1.
- **Short reads** (Illumina): [AmpliconSuite-pipeline](https://github.com/AmpliconSuite/AmpliconSuite-pipeline) v1.6.2, which runs [AmpliconArchitect](https://github.com/AmpliconSuite/AmpliconArchitect) and AmpliconClassifier.

You can mix long- and short-read samples in one run.

> [!IMPORTANT]
> Both methods need **whole-genome** data, not targeted sequencing. CoRAL's authors recommend at least 10x coverage for long reads.

All samples first have their BAM indexed if no `.bai` was given ([`samtools index`](http://www.htslib.org/doc/samtools-index.html)).

For each **long-read** sample the pipeline runs:

1. Call genome-wide copy number ([`CNVkit batch`](https://cnvkit.readthedocs.io/)), using CoRAL's hg38 5 kb reference. This step is skipped when you supply a `cns` file.
2. Find seed amplified intervals (`coral seed`).
3. Build the breakpoint graph and extract cycles (`coral reconstruct`).
4. Convert cycles to BED (`coral cycle2bed`).
5. Plot each amplicon's graph and cycles (`coral plot`), and plot genome-wide copy number from CNVkit (`coral plot_cn`).
6. Look for candidate sites where the ecDNA has integrated into a chromosome (`coral hsr`, experimental).
7. Classify the amplicons ([`AmpliconClassifier`](https://github.com/AmpliconSuite/AmpliconClassifier)), and merge the classification tables across samples.

For each **short-read** sample the pipeline runs `AmpliconSuite-pipeline.py`, which:

1. Calls copy number with CNVkit. This step is skipped when you supply a CNV BED in the `cns` column (for example PURPLE or ASCAT output).
2. Selects and filters seed amplified regions.
3. Reconstructs the amplicons with AmpliconArchitect.
4. Classifies them with AmpliconClassifier (skipped with `--skip_ampliconclassifier`). The classification tables are merged across short-read samples.

## Usage

> [!NOTE]
> If you are new to Nextflow and nf-core, please refer to [this page](https://nf-co.re/docs/usage/installation) on how to set-up Nextflow.

### 1. Samplesheet

`samplesheet.csv`:

```csv
sample,bam,bai,cns,platform
TUMOUR_1,/data/TUMOUR_1.sorted.bam,/data/TUMOUR_1.sorted.bam.bai,,long
TUMOUR_2,/data/TUMOUR_2.sorted.bam,,,long
TUMOUR_3,/data/TUMOUR_3.sorted.bam,,/data/TUMOUR_3.cns,long
TUMOUR_1,/data/TUMOUR_1.illumina.markdups.bam,,/data/TUMOUR_1.purple.cnv.bed,short
```

| Column   | Required | Description |
| -------- | -------- | ----------- |
| `sample` | yes | Unique sample ID (no spaces). Output files are prefixed with it. |
| `bam`    | yes | Coordinate-sorted WGS BAM. |
| `bai`    | no  | BAM index. If you leave it empty, the pipeline indexes the BAM itself. |
| `cns`    | no  | Pre-computed copy number. Long reads: a CNVkit `.cns` file, or a `.bed` file with absolute CN in the last column. Short reads: passed to AmpliconSuite as `--cnv_bed` (a `.bed` with `chrom start end name CN`, or a CNVkit `.cns`). If you leave it empty, the pipeline runs CNVkit. |
| `platform` | no | `long` (CoRAL, the default) or `short` (AmpliconSuite). The same sample ID can appear once per platform. |

### 2. Reference data

- **AmpliconArchitect data repo**, needed for short-read samples and for AmpliconClassifier. Download it once:

  ```bash
  mkdir -p /refs/aa_data_repo
  wget https://refs.ampliconrepository.org/data/module_support_files/AmpliconArchitect/GRCh38.tar.gz
  tar -xzf GRCh38.tar.gz -C /refs/aa_data_repo
  ```

  Use the plain build, not the `_indexed` one. For long-read-only runs you can skip classification with `--skip_ampliconclassifier`. Short-read samples always need the data repo.

- **Gurobi licence** (long reads only), needed for the default `--solver gurobi_direct`. Pass your `gurobi.lic` with `--gurobi_license`.
  - A named-user academic licence is tied to one machine. On HPC or cloud use a WLS or floating licence.
  - Without a licence, use `--solver scip`. SCIP is open-source and included in the container, but slower on large amplicons.

- The CNVkit reference (`--cnvkit_reference`) and centromere BED (`--centromere_bed`) default to the hg38 / GRCh38 files that ship with CoRAL v3.1.1.
  - The CNVkit reference is downloaded from GitHub at run time. On offline clusters, download it once and pass a local copy.

### 3. Run

```bash
nextflow run silkrp/orbit \
   -profile <docker/singularity/.../institute> \
   --input samplesheet.csv \
   --aa_data_repo /refs/aa_data_repo \
   --gurobi_license /path/to/gurobi.lic \
   --outdir results
```

CoRAL's authors recommend raising `--min_bp_support` (for example to `10`) to get a cleaner breakpoint graph dominated by the main ecDNA cycle(s). The pipeline default of `1.0` matches CoRAL's own default.

Short-read samples need no solver licence. Without Mosek, AmpliconArchitect uses the open-source Clarabel solver bundled in the AmpliconSuite container.

See [usage docs](docs/usage.md) for all options and [output docs](docs/output.md) for the results layout.

### Container

CoRAL 3.1.1 and AmpliconClassifier 2.x are not available from Bioconda or BioContainers. The pipeline therefore uses a single image, built from [`containers/coral/Dockerfile`](containers/coral/Dockerfile), that contains CoRAL, CNVkit (with R DNAcopy), samtools, SCIP, gurobipy and AmpliconClassifier.

Build the image and push it to your registry:

```bash
docker build --platform linux/amd64 -t quay.io/silkrp/coral:3.1.1 containers/coral
docker push quay.io/silkrp/coral:3.1.1
```

To use an image stored somewhere else, pass `--coral_container <image>`.

Short-read samples use the BioContainers AmpliconSuite image (`quay.io/biocontainers/ampliconsuite:1.6.2--pyh109da93_0`), which is pulled automatically.

### Test

`-profile test` uses empty placeholder files, so it only works with `-stub`. It checks how samples are routed through the pipeline without running any tools:

```bash
nextflow run . -profile test,docker -stub --outdir test_results
```

> [!WARNING]
> Please provide pipeline parameters via the CLI or Nextflow `-params-file` option. Custom config files including those provided by the `-c` Nextflow option can be used to provide any configuration _**except for parameters**_; see [docs](https://nf-co.re/docs/usage/getting_started/configuration#custom-configuration-files).

## Credits

silkrp/orbit was originally written by Ryan Silk.

We thank the following people for their extensive assistance in the development of this pipeline:


## Contributions and Support

If you would like to contribute to this pipeline, please see the [contributing guidelines](.github/CONTRIBUTING.md).

## Citations

<!-- TODO nf-core: Add citation for pipeline after first release. Uncomment lines below and update Zenodo doi and badge at the top of this file. -->
<!-- If you use silkrp/orbit for your analysis, please cite it using the following doi: [10.5281/zenodo.XXXXXX](https://doi.org/10.5281/zenodo.XXXXXX) -->

If you use this pipeline, please cite CoRAL:

> Zhu K, Jones MG, Luebeck J, Bu X, Yi H, Hung KL, Wong ITL, Zhang S, Mischel PS, Chang HY, Bafna V. CoRAL accurately resolves extrachromosomal DNA genome structures with long-read sequencing. _Genome Research_ 34(9):1344-1354 (2024). doi: [10.1101/gr.279131.124](https://doi.org/10.1101/gr.279131.124)

An extensive list of references for the tools used by the pipeline can be found in the [`CITATIONS.md`](CITATIONS.md) file.

This pipeline uses code and infrastructure developed and maintained by the [nf-core](https://nf-co.re) community, reused here under the [MIT license](https://github.com/nf-core/tools/blob/main/LICENSE).

> **The nf-core framework for community-curated bioinformatics pipelines.**
>
> Philip Ewels, Alexander Peltzer, Sven Fillinger, Harshil Patel, Johannes Alneberg, Andreas Wilm, Maxime Ulysse Garcia, Paolo Di Tommaso & Sven Nahnsen.
>
> _Nat Biotechnol._ 2020 Feb 13. doi: [10.1038/s41587-020-0439-x](https://dx.doi.org/10.1038/s41587-020-0439-x).
