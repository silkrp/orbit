#!/usr/bin/env python
"""Run `coral hsr` with a workaround for a CoRAL 3.1.1 plotting bug.

`coral hsr` draws its integration-site plot with one x-axis tick per
chromosome taken from the BAM header (chr1-22, X, Y and chrM), but hard-codes
24 labels (1-22, X, Y). A header containing chrM (or missing chrY) therefore
crashes with "The number of FixedLocator locations (25) ... does not match the
number of labels (24)" after the analysis has finished.

In hsr the chromosome sizes are only used for plot positions, so this wrapper
gives coral exactly chr1-22, X, Y (in that order, filling any missing one with
its hg38 length) and then runs `coral hsr` unchanged with the given arguments.
"""

import sys

import coral.cli as cli
from coral.constants import CHR_SIZES

_build_chr_sizes_from_bam = cli.build_chr_sizes_from_bam
PLOT_CHROMS = [str(i) for i in range(1, 23)] + ["X", "Y"]


def plot_safe_chr_sizes(bam_path, extra_contigs_path=None):
    sizes = _build_chr_sizes_from_bam(bam_path, extra_contigs_path)
    out = {}
    for c in PLOT_CHROMS:
        for name in (f"chr{c}", c):
            if name in sizes:
                out[name] = sizes[name]
                break
        else:
            out[f"chr{c}"] = CHR_SIZES.get(f"chr{c}", 1)
    return out


cli.build_chr_sizes_from_bam = plot_safe_chr_sizes

if __name__ == "__main__":
    sys.argv = ["coral", "hsr", *sys.argv[1:]]
    cli.coral_app()
