/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { SAMTOOLS_INDEX         } from '../modules/local/samtools_index'
include { CNVKIT_BATCH           } from '../modules/local/cnvkit_batch'
include { CORAL_SEED             } from '../modules/local/coral_seed'
include { CORAL_RECONSTRUCT      } from '../modules/local/coral_reconstruct'
include { CORAL_PLOT             } from '../modules/local/coral_plot'
include { CORAL_CYCLE2BED        } from '../modules/local/coral_cycle2bed'
include { CORAL_HSR              } from '../modules/local/coral_hsr'
include { CORAL_PLOT_CN          } from '../modules/local/coral_plot_cn'
include { AMPLICONCLASSIFIER     } from '../modules/local/ampliconclassifier'
include { softwareVersionsToYAML } from '../subworkflows/nf-core/utils_nfcore_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow CORAL {

    take:
    ch_samplesheet // channel: [ val(meta), path(bam), path(bai) or [], path(cns) or [] ]

    main:

    ch_versions = channel.empty()

    // Reference files
    ch_cnvkit_reference = channel.value(file(params.cnvkit_reference, checkIfExists: true))
    ch_centromere_bed   = channel.value(file(params.centromere_bed ?: "${projectDir}/assets/GRCh38_centromere.bed", checkIfExists: true))
    ch_gurobi_license   = params.gurobi_license ? channel.value(file(params.gurobi_license, checkIfExists: true)) : channel.value([])

    //
    // MODULE: Index BAMs that were supplied without a .bai
    //
    ch_samplesheet
        .branch { _meta, _bam, bai, _cns ->
            indexed : bai
            to_index: true
        }
        .set { ch_bam_branch }

    SAMTOOLS_INDEX (
        ch_bam_branch.to_index.map { meta, bam, _bai, _cns -> [ meta, bam ] }
    )
    ch_versions = ch_versions.mix(SAMTOOLS_INDEX.out.versions.first())

    ch_input = ch_bam_branch.indexed
        .mix(
            ch_bam_branch.to_index
                .join(SAMTOOLS_INDEX.out.bai, failOnMismatch: true)
                .map { meta, bam, _bai, cns, bai -> [ meta, bam, bai, cns ] }
        )

    ch_bam = ch_input.map { meta, bam, bai, _cns -> [ meta, bam, bai ] }

    //
    // MODULE: Genome-wide copy number with CNVkit (skipped for samples with a 'cns' column)
    //
    ch_input
        .branch { _meta, _bam, _bai, cns ->
            provided: cns
            to_call : true
        }
        .set { ch_cns_branch }

    CNVKIT_BATCH (
        ch_cns_branch.to_call.map { meta, bam, bai, _cns -> [ meta, bam, bai ] },
        ch_cnvkit_reference
    )
    ch_versions = ch_versions.mix(CNVKIT_BATCH.out.versions.first())

    //
    // MODULE: CoRAL plot_cn - genome-wide CN plot from the CNVkit .cnr
    //
    if (!params.skip_plot_cn) {
        CORAL_PLOT_CN (
            CNVKIT_BATCH.out.cnr
        )
        ch_versions = ch_versions.mix(CORAL_PLOT_CN.out.versions.first())
    }

    ch_cns = ch_cns_branch.provided
        .map { meta, _bam, _bai, cns -> [ meta, cns ] }
        .mix(CNVKIT_BATCH.out.cns)

    ch_bam_cns = ch_bam.join(ch_cns, failOnMismatch: true, failOnDuplicate: true)

    //
    // MODULE: CoRAL seed - focal amplification seed intervals
    //
    CORAL_SEED (
        ch_bam_cns,
        ch_centromere_bed
    )
    ch_versions = ch_versions.mix(CORAL_SEED.out.versions.first())

    // Samples with no seed intervals have no candidate amplicons: skip reconstruction
    CORAL_SEED.out.seeds
        .branch { _meta, seeds ->
            has_seeds: seeds.size() > 0
            no_seeds : true
        }
        .set { ch_seeds }

    ch_seeds.no_seeds.subscribe { meta, _seeds ->
        log.warn "[silkrp/coral] ${meta.id}: no seed amplification intervals passed the CoRAL seed filters (--seed_gain ${params.seed_gain}); skipping reconstruction for this sample."
    }

    //
    // MODULE: CoRAL reconstruct - breakpoint graphs and cycle decomposition
    //
    CORAL_RECONSTRUCT (
        ch_bam_cns.join(ch_seeds.has_seeds, failOnDuplicate: true),
        ch_gurobi_license
    )
    ch_versions = ch_versions.mix(CORAL_RECONSTRUCT.out.versions.first())

    //
    // MODULE: CoRAL cycle2bed - cycles in BED format
    //
    CORAL_CYCLE2BED (
        CORAL_RECONSTRUCT.out.cycles
    )
    ch_versions = ch_versions.mix(CORAL_CYCLE2BED.out.versions.first())

    //
    // MODULE: CoRAL hsr - candidate chromosomal integration sites of ecDNA (experimental)
    //
    if (!params.skip_hsr) {
        CORAL_HSR (
            ch_bam_cns
                .join(CORAL_CYCLE2BED.out.bed, failOnDuplicate: true)
                .join(CORAL_RECONSTRUCT.out.log, failOnDuplicate: true)
        )
        ch_versions = ch_versions.mix(CORAL_HSR.out.versions.first())
    }

    //
    // MODULE: CoRAL plot - graph / cycle plots for each amplicon
    //
    if (!params.skip_plots) {
        ch_plot_input = CORAL_RECONSTRUCT.out.graphs
            .join(CORAL_RECONSTRUCT.out.cycles, remainder: true)
            .filter { _meta, graphs, _cycles -> graphs != null }
            .map { meta, graphs, cycles -> [ meta, graphs, cycles ?: [] ] }

        ch_plot_input = params.plot_with_bam
            ? ch_plot_input.join(ch_bam)
            : ch_plot_input.map { meta, graphs, cycles -> [ meta, graphs, cycles, [], [] ] }

        CORAL_PLOT (
            ch_plot_input,
            params.genome_build
        )
        ch_versions = ch_versions.mix(CORAL_PLOT.out.versions.first())
    }

    //
    // MODULE: AmpliconClassifier - ecDNA / BFB / complex / linear classification
    //
    if (!params.skip_ampliconclassifier) {
        // Only samples with at least one reconstructed cycles file can be classified
        ch_ac_input = CORAL_RECONSTRUCT.out.outdir
            .join(CORAL_RECONSTRUCT.out.cycles)
            .map { meta, outdir, _cycles -> [ meta, outdir ] }

        AMPLICONCLASSIFIER (
            ch_ac_input,
            channel.value(file(params.aa_data_repo, checkIfExists: true, type: 'dir')),
            acReference(params.genome_build)
        )
        ch_versions = ch_versions.mix(AMPLICONCLASSIFIER.out.versions.first())

        // Cohort-level tables merged across samples
        AMPLICONCLASSIFIER.out.profiles
            .map { _meta, tsv -> tsv }
            .collectFile(
                name      : 'all_samples_amplicon_classification_profiles.tsv',
                storeDir  : "${params.outdir}/summary",
                keepHeader: true,
                skip      : 1,
                sort      : { f -> f.name }
            )
        AMPLICONCLASSIFIER.out.result_table
            .map { _meta, tsv -> tsv }
            .collectFile(
                name      : 'all_samples_result_table.tsv',
                storeDir  : "${params.outdir}/summary",
                keepHeader: true,
                skip      : 1,
                sort      : { f -> f.name }
            )
    }

    //
    // Collate and save software versions
    //
    softwareVersionsToYAML(ch_versions)
        .collectFile(
            storeDir: "${params.outdir}/pipeline_info",
            name:  'coral_software_'  + 'versions.yml',
            sort: true,
            newLine: true
        )


    emit:
    cycles   = CORAL_RECONSTRUCT.out.cycles // channel: [ val(meta), path(cycles) ]
    graphs   = CORAL_RECONSTRUCT.out.graphs // channel: [ val(meta), path(graphs) ]
    versions = ch_versions                  // channel: [ path(versions.yml) ]

}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

// CoRAL uses UCSC-style build names; AmpliconClassifier uses AA data repo names
def acReference(String build) {
    return [ hg38: 'GRCh38', hg19: 'hg19', mm10: 'mm10' ][build] ?: build
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
