process CORAL_CYCLE2BED {
    tag "$meta.id"
    label 'process_single'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(cycles)

    output:
    tuple val(meta), path("*_cycles.bed"), emit: bed
    path "versions.yml"                  , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    """
    for cycles in *_cycles.txt; do
        coral cycle2bed \\
            --cycle-file "\${cycles}" \\
            --output-file "\${cycles%_cycles.txt}_cycles.bed" \\
            ${args}
    done

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: \$(coral --version | sed 's/^CoRAL //')
    END_VERSIONS
    """

    stub:
    """
    for cycles in *_cycles.txt; do touch "\${cycles%_cycles.txt}_cycles.bed"; done
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: stub
    END_VERSIONS
    """
}
