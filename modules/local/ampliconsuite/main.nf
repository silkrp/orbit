process AMPLICONSUITE {
    tag "$meta.id"
    label 'process_high'
    label 'process_long'

    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/ampliconsuite:1.6.2--pyh109da93_0' :
        'quay.io/biocontainers/ampliconsuite:1.6.2--pyh109da93_0' }"

    input:
    tuple val(meta), path(bam), path(bai), path(cnv_bed)
    path aa_data_repo
    val ref

    output:
    tuple val(meta), path("${prefix}")                                                                          , emit: outdir
    tuple val(meta), path("${prefix}/${prefix}_classification/${prefix}_amplicon_classification_profiles.tsv"), emit: profiles    , optional: true
    tuple val(meta), path("${prefix}/${prefix}_classification/${prefix}_result_table.tsv")                    , emit: result_table, optional: true
    path "versions.yml"                                                                                         , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args    = task.ext.args ?: ''
    prefix      = task.ext.prefix ?: "${meta.id}"
    // Without a CNV BED / CNVkit .cns, AmpliconSuite runs CNVkit itself (CNVkit and R are in the container)
    def cnv_arg = cnv_bed ? "--cnv_bed ${cnv_bed}" : ''
    def ac_arg  = params.skip_ampliconclassifier ? '' : '--run_AC'
    """
    export AA_DATA_REPO="\$(readlink -f ${aa_data_repo})/"
    export AS_NO_REPO_CHECK=1
    export MPLCONFIGDIR="\$PWD/.matplotlib"
    # R (CNVkit segmentation via DNAcopy) cannot create its temp dir as a non-root container user
    mkdir -p tmp
    export TMPDIR="\$PWD/tmp"
    export XDG_CACHE_HOME="\$PWD/.cache"

    # --no_cstats: do not write coverage.stats into the (shared, possibly read-only) data repo.
    # No Mosek licence needed: without Mosek, AmpliconArchitect uses the open-source Clarabel solver.
    AmpliconSuite-pipeline.py \\
        --sample_name ${prefix} \\
        --nthreads ${task.cpus} \\
        --bam ${bam} \\
        ${cnv_arg} \\
        --ref ${ref} \\
        --run_AA \\
        ${ac_arg} \\
        --no_cstats \\
        --no_repo_check \\
        --output_directory ${prefix} \\
        ${args}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        ampliconsuite: \$(AmpliconSuite-pipeline.py --version 2>&1 | sed 's/AmpliconSuite-pipeline version //')
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    mkdir -p ${prefix}/${prefix}_AA_results ${prefix}/${prefix}_classification
    printf 'sample_name\\tamplicon_number\\tamplicon_decomposition_class\\tecDNA+\\tBFB+\\n${prefix}\\tamplicon1\\tecDNA\\tPositive\\tNone detected\\n' > ${prefix}/${prefix}_classification/${prefix}_amplicon_classification_profiles.tsv
    printf 'Sample name\\tAA amplicon number\\tClassification\\n${prefix}\\t1\\tecDNA\\n' > ${prefix}/${prefix}_classification/${prefix}_result_table.tsv
    touch ${prefix}/${prefix}_run_metadata.json

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        ampliconsuite: stub
    END_VERSIONS
    """
}
