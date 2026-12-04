process CORAL_PLOT {
    tag "$meta.id"
    label 'process_single'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(graphs), path(cycles), path(bam), path(bai)  // bam/bai optional: pass [] to plot from graph coverage
    val ref

    output:
    tuple val(meta), path("*.png"), emit: png
    tuple val(meta), path("*.pdf"), emit: pdf
    path "versions.yml"           , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args    = task.ext.args ?: ''
    def bam_arg = bam ? "--bam ${bam}" : ''
    """
    for graph in *_graph.txt; do
        amplicon="\${graph%_graph.txt}"
        cycles_arg=""
        if [ -s "\${amplicon}_cycles.txt" ]; then
            cycles_arg="--cycles \${amplicon}_cycles.txt"
        fi
        coral plot \\
            --ref ${ref} \\
            --graph "\${graph}" \\
            \${cycles_arg} \\
            ${bam_arg} \\
            --output-prefix "\${amplicon}" \\
            ${args}
    done

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: \$(coral --version | sed 's/^CoRAL //')
    END_VERSIONS
    """

    stub:
    """
    for graph in *_graph.txt; do
        amplicon="\${graph%_graph.txt}"
        touch "\${amplicon}_graph.png" "\${amplicon}_graph.pdf" "\${amplicon}_cycles.png" "\${amplicon}_cycles.pdf"
    done
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: stub
    END_VERSIONS
    """
}
