process CNVKIT_BATCH {
    tag "$meta.id"
    label 'process_medium'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(bam), path(bai)
    path reference_cnn

    output:
    tuple val(meta), path("${prefix}.cns")     , emit: cns
    tuple val(meta), path("${prefix}.cnr")     , emit: cnr
    tuple val(meta), path("${prefix}.call.cns"), emit: call_cns, optional: true
    tuple val(meta), path("*.{png,pdf}")       , emit: plots   , optional: true
    path "versions.yml"                        , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix   = task.ext.prefix ?: "${meta.id}"
    // CNVkit names every output after the BAM basename, so link the BAM (and
    // its index) under the sample prefix to get predictable file names.
    """
    mkdir -p input
    ln -s "\$PWD/${bam}" input/${prefix}.bam
    ln -s "\$PWD/${bai}" input/${prefix}.bam.bai

    cnvkit.py batch \\
        input/${prefix}.bam \\
        --seq-method wgs \\
        --reference ${reference_cnn} \\
        --output-dir . \\
        --processes ${task.cpus} \\
        ${args}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        cnvkit: \$(cnvkit.py version | sed 's/^cnvkit //')
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.cns ${prefix}.cnr ${prefix}.call.cns ${prefix}-scatter.png ${prefix}-diagram.pdf
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        cnvkit: stub
    END_VERSIONS
    """
}
