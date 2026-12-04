process CORAL_SEED {
    tag "$meta.id"
    label 'process_single'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(bam), path(bai), path(cns)
    path centromere_bed

    output:
    tuple val(meta), path("${prefix}_CNV_SEEDS.bed"), emit: seeds
    tuple val(meta), path("${prefix}_CNV_CALLS.bed"), emit: calls
    path "versions.yml"                             , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix   = task.ext.prefix ?: "${meta.id}"
    """
    coral seed \\
        --cn-seg ${cns} \\
        --lr-bam ${bam} \\
        --centromere-file ${centromere_bed} \\
        --output-prefix ${prefix} \\
        ${args}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: \$(coral --version | sed 's/^CoRAL //')
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    printf 'chr7\\t54000000\\t56000000\\n' > ${prefix}_CNV_SEEDS.bed
    touch ${prefix}_CNV_CALLS.bed
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: stub
    END_VERSIONS
    """
}
