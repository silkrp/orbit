/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    SHORT_READ: ecDNA / focal amplification reconstruction from short-read WGS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    AmpliconSuite-pipeline: CNVkit (unless 'cns' is given) -> seed filtering ->
    AmpliconArchitect -> AmpliconClassifier (per sample + cohort tables)
----------------------------------------------------------------------------------------
*/

include { AMPLICONSUITE } from '../../../modules/local/ampliconsuite'
include { acReference   } from '../utils_nfcore_orbit_pipeline'

workflow SHORT_READ {

    take:
    ch_input // channel: [ val(meta), path(bam), path(bai), path(cnv_bed or cns) or [] ]

    main:

    ch_versions = channel.empty()

    //
    // MODULE: AmpliconSuite-pipeline (CNVkit, AmpliconArchitect, AmpliconClassifier)
    //
    AMPLICONSUITE (
        ch_input,
        // Required for short-read samples (checked when the samplesheet is read)
        channel.value(params.aa_data_repo ? file(params.aa_data_repo, checkIfExists: true, type: 'dir') : []),
        acReference(params.genome_build)
    )
    ch_versions = ch_versions.mix(AMPLICONSUITE.out.versions.first())

    // Cohort-level tables merged across samples
    AMPLICONSUITE.out.profiles
        .map { _meta, tsv -> tsv }
        .collectFile(
            name      : 'ampliconsuite_all_samples_amplicon_classification_profiles.tsv',
            storeDir  : "${params.outdir}/summary",
            keepHeader: true,
            skip      : 1,
            sort      : { f -> f.name }
        )
    AMPLICONSUITE.out.result_table
        .map { _meta, tsv -> tsv }
        .collectFile(
            name      : 'ampliconsuite_all_samples_result_table.tsv',
            storeDir  : "${params.outdir}/summary",
            keepHeader: true,
            skip      : 1,
            sort      : { f -> f.name }
        )

    emit:
    results  = AMPLICONSUITE.out.outdir // channel: [ val(meta), path(outdir) ]
    versions = ch_versions              // channel: [ path(versions.yml) ]
}
