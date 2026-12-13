#!/usr/bin/env bash
# Step 5. Coverage over the targets with mosdepth.
# Numbers to check: the named list of targets with under 95% of their bases at 20x,
# beside the fraction of all target bases at 20x or more.
# 95% of target bases at 20x is a working convention with no single published source;
# laboratories set their own. The mean alone hides the gaps, and so
# does one overall fraction.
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
# mosdepth's --fast-mode is not used. Its help text reads "dont look at internal cigar
# operations or correct mate overlaps": with it, a base covered by both reads of one
# pair counts as depth 2, although it comes from one fragment. Without it the overlap
# counts once. On the test data fast mode reported fewer targets under threshold
# (VERIFICATION.md, "Review of parts 3 to 9").
mosdepth --by "${TARGETS}" --thresholds 10,20,30 \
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

# What the 95% rule leaves out: bases under 20x inside targets that pass it.
# They are in no list, so the limitations table of step 9 does not name them.
zcat "${OUT_DIR}/${SAMPLE}.thresholds.bed.gz" \
  | awk 'NR>1 && $6/($3-$2) >= 0.95 && $6 < $3-$2 { n++; b += $3 - $2 - $6 }
         END { printf "bases under 20x inside targets that pass the 95%% rule: %d, in %d targets\n", b, n }'
