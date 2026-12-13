#!/usr/bin/env bash
# Step 9. Build the limitations table: every target that missed the coverage
# threshold, with the gene it belongs to.
# Number to check: the count of targets under threshold. Every one is a gap the report must name.
# A region that was not seen is written as not assessed, never as normal.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
GENES="${GENES:-${DATA_DIR}/genes.bed}"
LOW="${LOW:-${OUT_DIR}/${SAMPLE}.low_coverage_targets.bed}"

# Join the low-coverage targets from step 5 to the gene BED. data/get_test_data.sh
# builds genes.bed from coding genes only, so a coding gap is not labelled with an
# overlapping antisense or other non-coding gene.
# The -loj flag keeps a target even when no gene overlaps it (gene shown as ".").
# Input columns 1 to 7 are the mosdepth thresholds columns, 8 to 11 the gene BED.
{
  printf 'chrom\tstart\tend\tgene\ttarget_bases\tbases_20x\tfraction_20x\n'
  bedtools intersect -loj -a "${LOW}" -b "${GENES}" \
    | awk -F'\t' -v OFS='\t' '{ printf "%s\t%s\t%s\t%s\t%d\t%d\t%.2f\n", $1, $2, $3, $11, $3 - $2, $6, $6 / ($3 - $2) }' \
    | sort -u -k1,1 -k2,2n -k4,4
} > "${OUT_DIR}/${SAMPLE}.limitations.tsv"

cat "${OUT_DIR}/${SAMPLE}.limitations.tsv"
# A target that overlaps two genes gives two rows, so rows can exceed targets.
echo "targets under threshold: $(wc -l < "${LOW}")"
echo "rows (target and gene pairs): $(( $(wc -l < "${OUT_DIR}/${SAMPLE}.limitations.tsv") - 1 ))"

# Per-gene summary: how many targets of each gene missed the threshold.
tail -n +2 "${OUT_DIR}/${SAMPLE}.limitations.tsv" | cut -f4 | sort | uniq -c | sort -k1,1nr
