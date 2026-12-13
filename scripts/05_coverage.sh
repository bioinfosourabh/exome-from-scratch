#!/usr/bin/env bash
# Step 5. Coverage over the targets with mosdepth.
# Number to check: the fraction of target bases at 20x or more.
# 0.95 or more is a common laboratory target. The mean alone hides the gaps.
# The test targets.bed holds coding bases only (GENCODE CDS records), so stop codons
# and splice sites are outside it and their coverage is not reported here.
# Laboratory target files usually add a margin around each exon.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
TARGETS="${TARGETS:-${DATA_DIR}/targets.bed}"

# Per-target depth, and for each target the number of bases at 10x, 20x and 30x.
# The --fast-mode flag skips per-base mate-overlap correction.
mosdepth --by "${TARGETS}" --thresholds 10,20,30 --fast-mode \
  "${OUT_DIR}/${SAMPLE}" "${OUT_DIR}/${SAMPLE}.markdup.bam"

# Columns of the thresholds file: chrom, start, end, region, 10X, 20X, 30X.
# Column 6 is the count of bases at 20x or more, so $6 / ($3 - $2) is the fraction.
# List every target with under 95% of its bases at 20x.
zcat "${OUT_DIR}/${SAMPLE}.thresholds.bed.gz" \
  | awk 'NR>1 && $6/($3-$2) < 0.95' \
  > "${OUT_DIR}/${SAMPLE}.low_coverage_targets.bed"
echo "targets under 95% at 20x: $(wc -l < "${OUT_DIR}/${SAMPLE}.low_coverage_targets.bed")"

# The single number for the whole target set.
zcat "${OUT_DIR}/${SAMPLE}.thresholds.bed.gz" \
  | awk 'NR>1 { len += $3 - $2; b20 += $6 } END { printf "fraction of target bases at 20x or more: %.4f\n", b20 / len }'
