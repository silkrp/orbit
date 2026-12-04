process AMPLICONCLASSIFIER {
    tag "$meta.id"
    label 'process_low'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(coral_dir, stageAs: 'coral_results/*')
    path aa_data_repo
    val ref

    output:
    tuple val(meta), path("${prefix}_amplicon_classification_profiles.tsv"), emit: profiles
    tuple val(meta), path("${prefix}_result_table.tsv")                    , emit: result_table, optional: true
    tuple val(meta), path("${prefix}_gene_list.tsv")                       , emit: gene_list   , optional: true
    tuple val(meta), path("${prefix}_*")                                   , emit: results
    tuple val(meta), path("${prefix}.log")                                 , emit: log         , optional: true
    path "versions.yml"                                                    , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix   = task.ext.prefix ?: "${meta.id}"
    """
    export AA_DATA_REPO="\$(readlink -f ${aa_data_repo})/"

    # AC's make_input.sh uses 'find' without following symlinks, so hand it the
    # resolved CoRAL output directory rather than Nextflow's staged symlink.
    amplicon_classifier.py \\
        --ref ${ref} \\
        --AA_results "\$(readlink -f coral_results/*)" \\
        -o ${prefix} \\
        ${args}

    # Inputs only reach this process when CoRAL wrote cycles files, so an empty
    # AC.input means discovery failed: fail rather than emit empty tables.
    if [ ! -s AC.input ]; then
        echo "ERROR: AmpliconClassifier found no CoRAL graph/cycles pairs in coral_results/" >&2
        exit 1
    fi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        ampliconclassifier: \$(python -c 'import ampclasslib._version as v; print(v.__ampliconclassifier_version__)' 2>/dev/null || pip show AmpliconClassifier 2>/dev/null | sed -n 's/^Version: //p')
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    printf 'sample_name\\tamplicon_number\\tamplicon_decomposition_class\\tecDNA+\\tBFB+\\n${prefix}\\tamplicon1\\tecDNA\\tPositive\\tNone detected\\n' > ${prefix}_amplicon_classification_profiles.tsv
    touch ${prefix}_result_table.tsv ${prefix}_gene_list.tsv ${prefix}.log
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        ampliconclassifier: stub
    END_VERSIONS
    """
}
