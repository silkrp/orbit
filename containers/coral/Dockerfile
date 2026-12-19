# CoRAL container for silkrp/orbit: CoRAL v3.1.1, CNVkit (+ R DNAcopy), samtools,
# SCIP, gurobipy and AmpliconClassifier v2.0.1.
#
# Build (from the pipeline root):
#   docker build --platform linux/amd64 -t quay.io/silkrp/coral:3.1.1 containers/coral
#
# A Gurobi licence is NOT baked in: the pipeline stages --gurobi_license at
# runtime and points GRB_LICENSE_FILE at it.
FROM mambaorg/micromamba:1.5.10

LABEL org.opencontainers.image.title="silkrp/coral" \
      org.opencontainers.image.description="CoRAL v3.1.1 + CNVkit + AmpliconClassifier v2.0.1" \
      org.opencontainers.image.version="3.1.1"

COPY --chown=$MAMBA_USER:$MAMBA_USER environment.yml /tmp/environment.yml
RUN micromamba install -y -n base -f /tmp/environment.yml \
    && micromamba clean -afy \
    && rm -rf /home/$MAMBA_USER/.cache

# Make tools available without the micromamba entrypoint (Singularity/Apptainer
# ignore ENTRYPOINT). Writable caches for matplotlib/numba when run as an
# arbitrary non-root UID.
ENV PATH="/opt/conda/bin:${PATH}" \
    MPLCONFIGDIR=/tmp \
    NUMBA_CACHE_DIR=/tmp \
    PYTHONNOUSERSITE=1

# Fail the build if anything is missing.
RUN coral --version \
    && cnvkit.py version \
    && samtools --version | head -1 \
    && scip --version | head -1 \
    && which amplicon_classifier.py \
    && Rscript -e 'library(DNAcopy)'
