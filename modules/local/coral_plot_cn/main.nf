process CORAL_PLOT_CN {
    tag "$meta.id"
    label 'process_single'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(cnr)

    output:
    tuple val(meta), path("${prefix}_cn.pdf"), emit: pdf
    path "versions.yml"                      , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix   = task.ext.prefix ?: "${meta.id}"
    // coral plot_cn treats --output-prefix as an output directory and writes <name>.pdf
    """
    coral plot_cn \\
        --cnr ${cnr} \\
        --output-prefix . \\
        --name ${prefix}_cn \\
        ${args}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: \$(coral --version | sed 's/^CoRAL //')
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}_cn.pdf
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: stub
    END_VERSIONS
    """
}
