process CORAL_HSR {
    tag "$meta.id"
    label 'process_single'

    conda "${projectDir}/containers/coral/environment.yml"
    container "${params.coral_container}"

    input:
    tuple val(meta), path(bam), path(bai), path(cns), path(cycle_beds), path(reconstruct_log)

    output:
    tuple val(meta), path("${prefix}_integration_sites.png"), emit: png     , optional: true
    tuple val(meta), path("${prefix}_hsr.txt")              , emit: txt     , optional: true
    tuple val(meta), path("${prefix}_ecdna_cycles.bed")     , emit: bed
    path "versions.yml"                                     , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix   = task.ext.prefix ?: "${meta.id}"
    """
    # Cyclic (ecDNA) segments from all amplicons of this sample. coral hsr scans
    # the whole BAM, so it is run once per sample on these combined intervals.
    {
        echo -e "#chr\\tstart\\tend\\torientation\\tcycle_id\\tiscyclic\\tweight"
        cat ${cycle_beds} | awk -F'\\t' '!/^#/ && \$6 == "True"' | sort -k1,1V -k2,2n
    } > ${prefix}_ecdna_cycles.bed

    # Diploid long-read coverage estimated by coral reconstruct
    normal_cov=\$(grep -m1 -oE 'LR normal cov =[0-9.eE+-]+' ${reconstruct_log} | sed 's/.*=//')
    if [ -z "\${normal_cov}" ]; then
        echo "ERROR: could not read 'LR normal cov' from ${reconstruct_log}" >&2
        exit 1
    fi

    if [ \$(grep -vc '^#' ${prefix}_ecdna_cycles.bed) -gt 0 ]; then
        # bin/coral_hsr.py = `coral hsr` with a fix for CoRAL 3.1.1's plot crashing
        # on BAM headers that contain chrM (see the script for details)
        coral_hsr.py \\
            --lr-bam ${bam} \\
            --cn-seg ${cns} \\
            --cycles ${prefix}_ecdna_cycles.bed \\
            --normal-cov \${normal_cov} \\
            --output-prefix ${prefix} \\
            ${args} \\
            | tee ${prefix}_hsr.txt
    else
        echo "No cyclic (ecDNA) structures for ${prefix}; skipping coral hsr."
    fi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: \$(coral --version | sed 's/^CoRAL //')
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}_integration_sites.png ${prefix}_hsr.txt ${prefix}_ecdna_cycles.bed
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        coral: stub
    END_VERSIONS
    """
}
