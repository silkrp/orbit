# silkrp/orbit: Usage

> _Documentation of pipeline parameters is generated automatically from the pipeline schema and can no longer be found in markdown files._

## Introduction

The pipeline runs [CoRAL](https://github.com/AmpliconSuite/CoRAL) v3.1.1 on coordinate-sorted long-read (ONT / PacBio) whole-genome BAMs to reconstruct focal amplifications and ecDNA. It then classifies the resulting amplicons with [AmpliconClassifier](https://github.com/AmpliconSuite/AmpliconClassifier) v2.0.1.

## Samplesheet input

Pass the samplesheet with `--input`. It must be a comma-separated file with a header row.

```bash
--input '[path to samplesheet file]'
```

```csv title="samplesheet.csv"
sample,bam,bai,cns,platform
TUMOUR_1,/data/TUMOUR_1.sorted.bam,/data/TUMOUR_1.sorted.bam.bai,,long
TUMOUR_2,/data/TUMOUR_2.sorted.bam,,,long
TUMOUR_3,/data/TUMOUR_3.sorted.bam,,/data/TUMOUR_3.cns,long
TUMOUR_1,/data/TUMOUR_1.illumina.markdups.bam,,/data/TUMOUR_1.purple.cnv.bed,short
```

| Column   | Description |
| -------- | ----------- |
| `sample` | Sample name with no spaces. It is used as the CoRAL `--output-prefix` and AmpliconSuite `--sample_name`, so all output files start with it. Each sample may appear once per platform. |
| `bam`    | Coordinate-sorted WGS BAM aligned to `--genome_build`. Extension `.bam`. |
| `bai`    | Optional BAM index (`.bai` or `.bam.bai`). If you leave it empty, the BAM is indexed with `samtools index`. |
| `cns`    | Optional genome-wide copy number. **Long reads:** a CNVkit `.cns` file, or a `.bed` file with absolute CN in the **last** column. If you leave it empty, the pipeline runs `cnvkit.py batch --seq-method wgs --drop-low-coverage` against `--cnvkit_reference`, which mirrors CoRAL's `scripts/call_cnvs.sh`. **Short reads:** passed to AmpliconSuite as `--cnv_bed`: a `.bed` file with `chrom start end name CN` (for example a PURPLE `cnv.bed`), or a CNVkit `.cns`. If you leave it empty, AmpliconSuite runs CNVkit itself. |
| `platform` | `long` (CoRAL; the default if you leave it empty or omit the column) or `short` (AmpliconSuite). |

Existing samplesheets without a `platform` column still work: every sample is treated as long-read.

An [example samplesheet](../assets/samplesheet.csv) has been provided with the pipeline.

## Reference data and licences

| Parameter | Default | Notes |
| --------- | ------- | ----- |
| `--genome_build` | `hg38` | One of `hg38`, `hg19` or `mm10`. Passed to `coral plot --ref`. Mapped to the AmpliconClassifier `--ref` (`hg38` becomes `GRCh38`). |
| `--cnvkit_reference` | CoRAL v3.1.1 `reference/hg38full_ref_5k.cnn` (GitHub URL) | For offline clusters, download it once and pass a local path. Supply your own for other builds. |
| `--centromere_bed` | `assets/GRCh38_centromere.bed` (from CoRAL) | Supply your own for other builds. |
| `--aa_data_repo` | none | AmpliconArchitect data repo directory. It must contain `GRCh38/`, or the folder for your build. Required unless `--skip_ampliconclassifier`. |
| `--gurobi_license` | none | Path to `gurobi.lic`. Exported as `GRB_LICENSE_FILE` in the reconstruct task. |

### Choosing a solver

CoRAL extracts cycles by solving a mixed-integer quadratic program.

- `--solver gurobi_direct` (default) is the fastest option and needs a licence.
  - Named-user academic licences are locked to one host, so they will not work across HPC nodes. Use a WLS (web licence service) or floating licence instead.
  - WLS needs outbound HTTPS from the compute nodes.
- `--solver scip` needs no licence and is included in the container. It is slower on large or complex amplicons. If you use it, consider raising `--solver_time_limit` and `--global_time_limit`.

## Main CoRAL options

| Parameter | Default | CoRAL flag |
| --------- | ------- | ---------- |
| `--seed_gain` | 6.0 | `seed --gain` |
| `--seed_min_size` | 100000 | `seed --min-seed-size` |
| `--seed_max_seg_gap` | 300000 | `seed --max-seg-gap` |
| `--min_bp_support` | 1.0 | `reconstruct --min-bp-support`. CoRAL recommends a larger value such as 10. |
| `--cycle_decomp_mode` | `max_weight` | `reconstruct --cycle-decomp-mode` |
| `--cycle_decomp_alpha` | 0.01 | `reconstruct --cycle-decomp-alpha` |
| `--solver_time_limit` | 7200 | `reconstruct --solver-time-limit` (seconds) |
| `--global_time_limit` | 21600 | `reconstruct --global-time-limit` (seconds) |
| `--output_path_constraints` | `longest` | `reconstruct --output-path-constraints` |
| `--postprocess_greedy_sol` | false | `reconstruct --postprocess-greedy-sol` |
| `--plot_with_bam` | false | Pass the BAM to `coral plot` for read-level coverage. This stages the BAM into the plot task. |
| `--skip_plots` | false | |
| `--skip_plot_cn` | false | Skip `coral plot_cn` |
| `--skip_hsr` | false | Skip `coral hsr`. It scans the whole BAM, so it can take several hours on high-coverage samples. |
| `--hsr_bp_match_cutoff` | 100 | `hsr --bp-match-cutoff` |
| `--hsr_bp_match_cutoff_clustering` | 2000 | `hsr --bp-match-cutoff-clustering` |
| `--skip_ampliconclassifier` | false | |

To pass any other tool option, set `ext.args` in a custom config. For example, to add AmpliconClassifier's `--no_bfbarchitect`:

```groovy
process {
    withName: 'AMPLICONCLASSIFIER' {
        ext.args = '--bfb_threads 2 --no_bfbarchitect'
    }
}
```

`CORAL_RECONSTRUCT` asks for 6 CPUs, 36 GB and 20 h by default (labels `process_medium` and `process_long`). The CPU count is passed to `--solver-threads`.

## Short-read options (AmpliconSuite)

Short-read samples (`platform` = `short`) run [AmpliconSuite-pipeline](https://github.com/AmpliconSuite/AmpliconSuite-pipeline) v1.6.2 with `--run_AA --run_AC`. They need `--aa_data_repo`; the run stops at the start if it is missing. No solver licence is needed: without Mosek, AmpliconArchitect uses the open-source Clarabel solver. CoRAL's options (`--solver`, `--gurobi_license`, `--seed_*`, `--cnvkit_reference`) do not apply to them.

| Parameter | AmpliconSuite flag | Description |
| --------- | ------------------ | ----------- |
| `--aa_cngain` | `--cngain` | Minimum copy number for a seed region (AmpliconSuite default 4.5). |
| `--aa_cnsize_min` | `--cnsize_min` | Minimum seed region size in bp (AmpliconSuite default 50000). |
| `--aa_downsample` | `--downsample` | Target coverage that AmpliconArchitect downsamples to (AmpliconSuite default 10). Use a larger value, or `-1` for no downsampling, for more sensitivity on deep samples. |
| `--skip_ampliconclassifier` | drops `--run_AC` | Run AmpliconArchitect only. |

Leave a parameter unset to use AmpliconSuite's own default. Any other AmpliconSuite flag can be added through `ext.args` for `AMPLICONSUITE` in a custom config.

## Running the pipeline

The typical command for running the pipeline is as follows:

```bash
nextflow run silkrp/orbit --input ./samplesheet.csv --outdir ./results --aa_data_repo /refs/aa_data_repo --gurobi_license ~/gurobi.lic -profile docker
```

This will launch the pipeline with the `docker` configuration profile. See below for more information about profiles.

Note that the pipeline will create the following files in your working directory:

```bash
work                # Directory containing the nextflow working files
<OUTDIR>            # Finished results in specified location (defined with --outdir)
.nextflow_log       # Log file from Nextflow
# Other nextflow hidden files, eg. history of pipeline runs and old logs.
```

If you wish to repeatedly use the same parameters for multiple runs, rather than specifying each flag in the command, you can specify these in a params file.

Pipeline settings can be provided in a `yaml` or `json` file via `-params-file <file>`.

> [!WARNING]
> Do not use `-c <file>` to specify parameters as this will result in errors. Custom config files specified with `-c` must only be used for [tuning process resource specifications](https://nf-co.re/docs/usage/configuration#tuning-workflow-resources), other infrastructural tweaks (such as output directories), or module arguments (args).

The above pipeline run specified with a params file in yaml format:

```bash
nextflow run silkrp/orbit -profile docker -params-file params.yaml
```

with:

```yaml title="params.yaml"
input: './samplesheet.csv'
outdir: './results/'
aa_data_repo: '/refs/aa_data_repo'
<...>
```

You can also generate such `YAML`/`JSON` files via [nf-core/launch](https://nf-co.re/launch).

### Updating the pipeline

When you run the above command, Nextflow automatically pulls the pipeline code from GitHub and stores it as a cached version. When running the pipeline after this, it will always use the cached version if available - even if the pipeline has been updated since. To make sure that you're running the latest version of the pipeline, make sure that you regularly update the cached version of the pipeline:

```bash
nextflow pull silkrp/orbit
```

### Reproducibility

It is a good idea to specify the pipeline version when running the pipeline on your data. This ensures that a specific version of the pipeline code and software are used when you run your pipeline. If you keep using the same tag, you'll be running the same version of the pipeline, even if there have been changes to the code since.

First, go to the [silkrp/orbit releases page](https://github.com/silkrp/orbit/releases) and find the latest pipeline version - numeric only (eg. `1.3.1`). Then specify this when running the pipeline with `-r` (one hyphen) - eg. `-r 1.3.1`. Of course, you can switch to another version by changing the number after the `-r` flag.

This version number will be logged in reports when you run the pipeline, so that you'll know what you used when you look back in the future.

To further assist in reproducibility, you can use share and reuse [parameter files](#running-the-pipeline) to repeat pipeline runs with the same settings without having to write out a command with every single parameter.

> [!TIP]
> If you wish to share such profile (such as upload as supplementary material for academic publications), make sure to NOT include cluster specific paths to files, nor institutional specific profiles.

## Core Nextflow arguments

> [!NOTE]
> These options are part of Nextflow and use a _single_ hyphen (pipeline parameters use a double-hyphen)

### `-profile`

Use this parameter to choose a configuration profile. Profiles can give configuration presets for different compute environments.

Several generic profiles are bundled with the pipeline which instruct the pipeline to use software packaged using different methods (Docker, Singularity, Podman, Shifter, Charliecloud, Apptainer, Conda) - see below.

> [!IMPORTANT]
> We highly recommend the use of Docker or Singularity containers for full pipeline reproducibility, however when this is not possible, Conda is also supported.

The pipeline also dynamically loads configurations from [https://github.com/nf-core/configs](https://github.com/nf-core/configs) when it runs, making multiple config profiles for various institutional clusters available at run time. For more information and to check if your system is supported, please see the [nf-core/configs documentation](https://github.com/nf-core/configs#documentation).

Note that multiple profiles can be loaded, for example: `-profile test,docker` - the order of arguments is important!
They are loaded in sequence, so later profiles can overwrite earlier profiles.

If `-profile` is not specified, the pipeline will run locally and expect all software to be installed and available on the `PATH`. This is _not_ recommended, since it can lead to different results on different machines dependent on the computer environment.

- `test`
  - A profile with a complete configuration for automated testing
  - Includes links to test data so needs no other parameters
- `docker`
  - A generic configuration profile to be used with [Docker](https://docker.com/)
- `singularity`
  - A generic configuration profile to be used with [Singularity](https://sylabs.io/docs/)
- `podman`
  - A generic configuration profile to be used with [Podman](https://podman.io/)
- `shifter`
  - A generic configuration profile to be used with [Shifter](https://nersc.gitlab.io/development/shifter/how-to-use/)
- `charliecloud`
  - A generic configuration profile to be used with [Charliecloud](https://hpc.github.io/charliecloud/)
- `apptainer`
  - A generic configuration profile to be used with [Apptainer](https://apptainer.org/)
- `wave`
  - A generic configuration profile to enable [Wave](https://seqera.io/wave/) containers. Use together with one of the above (requires Nextflow ` 24.03.0-edge` or later).
- `conda`
  - A generic configuration profile to be used with [Conda](https://conda.io/docs/). Please only use Conda as a last resort i.e. when it's not possible to run the pipeline with Docker, Singularity, Podman, Shifter, Charliecloud, or Apptainer.

### `-resume`

Specify this when restarting a pipeline. Nextflow will use cached results from any pipeline steps where the inputs are the same, continuing from where it got to previously. For input to be considered the same, not only the names must be identical but the files' contents as well. For more info about this parameter, see [this blog post](https://www.nextflow.io/blog/2019/demystifying-nextflow-resume.html).

You can also supply a run name to resume a specific run: `-resume [run-name]`. Use the `nextflow log` command to show previous run names.

### `-c`

Specify the path to a specific config file (this is a core Nextflow command). See the [nf-core website documentation](https://nf-co.re/usage/configuration) for more information.

## Custom configuration

### Resource requests

Whilst the default requirements set within the pipeline will hopefully work for most people and with most input data, you may find that you want to customise the compute resources that the pipeline requests. Each step in the pipeline has a default set of requirements for number of CPUs, memory and time. For most of the pipeline steps, if the job exits with any of the error codes specified [here](https://github.com/nf-core/rnaseq/blob/4c27ef5610c87db00c3c5a3eed10b1d161abf575/conf/base.config#L18) it will automatically be resubmitted with higher resources request (2 x original, then 3 x original). If it still fails after the third attempt then the pipeline execution is stopped.

To change the resource requests, please see the [max resources](https://nf-co.re/docs/usage/configuration#max-resources) and [tuning workflow resources](https://nf-co.re/docs/usage/configuration#tuning-workflow-resources) section of the nf-core website.

### Custom Containers

In some cases, you may wish to change the container or conda environment used by a pipeline steps for a particular tool. By default, nf-core pipelines use containers and software from the [biocontainers](https://biocontainers.pro/) or [bioconda](https://bioconda.github.io/) projects. However, in some cases the pipeline specified version maybe out of date.

To use a different container from the default container or conda environment specified in a pipeline, please see the [updating tool versions](https://nf-co.re/docs/usage/configuration#updating-tool-versions) section of the nf-core website.

### Custom Tool Arguments

A pipeline might not always support every possible argument or option of a particular tool used in pipeline. Fortunately, nf-core pipelines provide some freedom to users to insert additional parameters that the pipeline does not include by default.

To learn how to provide additional arguments to a particular tool of the pipeline, please see the [customising tool arguments](https://nf-co.re/docs/usage/configuration#customising-tool-arguments) section of the nf-core website.

### nf-core/configs

In most cases, you will only need to create a custom config as a one-off but if you and others within your organisation are likely to be running nf-core pipelines regularly and need to use the same settings regularly it may be a good idea to request that your custom config file is uploaded to the `nf-core/configs` git repository. Before you do this please can you test that the config file works with your pipeline of choice using the `-c` parameter. You can then create a pull request to the `nf-core/configs` repository with the addition of your config file, associated documentation file (see examples in [`nf-core/configs/docs`](https://github.com/nf-core/configs/tree/master/docs)), and amending [`nfcore_custom.config`](https://github.com/nf-core/configs/blob/master/nfcore_custom.config) to include your custom profile.

See the main [Nextflow documentation](https://www.nextflow.io/docs/latest/config.html) for more information about creating your own configuration files.

If you have any questions or issues please send us a message on [Slack](https://nf-co.re/join/slack) on the [`#configs` channel](https://nfcore.slack.com/channels/configs).

## Running in the background

Nextflow handles job submissions and supervises the running jobs. The Nextflow process must run until the pipeline is finished.

The Nextflow `-bg` flag launches Nextflow in the background, detached from your terminal so that the workflow does not stop if you log out of your session. The logs are saved to a file.

Alternatively, you can use `screen` / `tmux` or similar tool to create a detached session which you can log back into at a later time.
Some HPC setups also allow you to run nextflow within a cluster job submitted your job scheduler (from where it submits more jobs).

## Nextflow memory requirements

In some cases, the Nextflow Java virtual machines can start to request a large amount of memory.
We recommend adding the following line to your environment to limit this (typically in `~/.bashrc` or `~./bash_profile`):

```bash
NXF_OPTS='-Xms1g -Xmx4g'
```
