/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { SAMTOOLS_INDEX         } from '../modules/local/samtools_index'
include { LONG_READ              } from '../subworkflows/local/long_read'
include { SHORT_READ             } from '../subworkflows/local/short_read'
include { softwareVersionsToYAML } from '../subworkflows/nf-core/utils_nfcore_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow ORBIT {

    take:
    ch_samplesheet // channel: [ val(meta), path(bam), path(bai) or [], path(cns) or [] ]; meta.platform = long / short

    main:

    ch_versions = channel.empty()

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

    //
    // Route each sample by sequencing platform
    //
    ch_input
        .branch { meta, _bam, _bai, _cns ->
            long_read : meta.platform == 'long'
            short_read: meta.platform == 'short'
        }
        .set { ch_platform }

    //
    // SUBWORKFLOW: Long reads - CoRAL
    //
    LONG_READ (
        ch_platform.long_read
    )
    ch_versions = ch_versions.mix(LONG_READ.out.versions)

    //
    // SUBWORKFLOW: Short reads - AmpliconSuite (AmpliconArchitect + AmpliconClassifier)
    //
    SHORT_READ (
        ch_platform.short_read
    )
    ch_versions = ch_versions.mix(SHORT_READ.out.versions)

    //
    // Collate and save software versions
    //
    softwareVersionsToYAML(ch_versions)
        .collectFile(
            storeDir: "${params.outdir}/pipeline_info",
            name:  'orbit_software_'  + 'versions.yml',
            sort: true,
            newLine: true
        )


    emit:
    cycles   = LONG_READ.out.cycles     // channel: [ val(meta), path(cycles) ]
    graphs   = LONG_READ.out.graphs     // channel: [ val(meta), path(graphs) ]
    aa       = SHORT_READ.out.results   // channel: [ val(meta), path(outdir) ]
    versions = ch_versions              // channel: [ path(versions.yml) ]

}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
