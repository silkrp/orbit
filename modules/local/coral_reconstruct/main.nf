process CORAL_RECONSTRUCT {
    tag "$meta.id"
    label 'process_medium'
    label 'process_long'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(bam), path(bai), path(cns), path(seeds)
    path gurobi_license   // optional: pass [] when not using Gurobi / no licence file

    output:
    // Whole output directory: consumed by AmpliconClassifier (--AA_results)
    tuple val(meta), path("${prefix}", type: 'dir')           , emit: outdir
    tuple val(meta), path("${prefix}/*_graph.txt")            , emit: graphs , optional: true
    tuple val(meta), path("${prefix}/*_cycles.txt")           , emit: cycles , optional: true
    tuple val(meta), path("${prefix}/*summary.txt")           , emit: summary, optional: true
    tuple val(meta), path("${prefix}/${prefix}_reconstruct.log"), emit: log
    path "versions.yml"                                       , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args        = task.ext.args ?: ''
    prefix          = task.ext.prefix ?: "${meta.id}"
    def license_cmd = gurobi_license ? "export GRB_LICENSE_FILE=\"\$PWD/${gurobi_license}\"" : ''
    """
    ${license_cmd}
    mkdir -p ${prefix}

    coral reconstruct \\
        --lr-bam ${bam} \\
        --cnv-seed ${seeds} \\
        --cn-seg ${cns} \\
        --output-prefix ${prefix}/${prefix} \\
        --solver-threads ${task.cpus} \\
        ${args}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: \$(coral --version | sed 's/^CoRAL //')
        gurobipy: \$(python -c 'import gurobipy; print(".".join(map(str, gurobipy.gurobi.version())))' 2>/dev/null || echo NA)
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    mkdir -p ${prefix}
    touch ${prefix}/${prefix}_amplicon1_graph.txt ${prefix}/${prefix}_amplicon1_cycles.txt
    touch ${prefix}/${prefix}_summary.txt ${prefix}/${prefix}_reconstruct.log
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: stub
    END_VERSIONS
    """
}
