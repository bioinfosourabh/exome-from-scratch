#!/usr/bin/env bash
# Step 9. Build the limitations table: every target that missed the coverage
# threshold, with the gene it belongs to.
# Check: the set of targets under threshold equals the set of targets in the table,
# compared by coordinates. Counting rows is not enough: a target over two genes adds a
# row, a dropped target removes one, and the two cancel.
# What the table cannot show: bases under 20x inside targets that pass the 95% rule
# (step 5 prints how many), and anything outside targets.bed.
# A region that was not seen is written as not assessed, never as normal.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
GENES="${GENES:-${DATA_DIR}/genes.bed}"
LOW="${LOW:-${OUT_DIR}/${SAMPLE}.low_coverage_targets.bed}"
# -loj keeps a target even when no gene overlaps it (gene shown as "."). On the test
# data every low-coverage target lies in a gene, so the option changes nothing here;
# tests/run_limitations_plant.sh shows the case where it matters.
JOIN_OPTS="${JOIN_OPTS:--loj}"
TABLE="${OUT_DIR}/${SAMPLE}.limitations.tsv"

# Join the low-coverage targets from step 5 to the gene BED. data/get_test_data.sh
# builds genes.bed from coding genes only, so a coding gap is not labelled with an
# overlapping antisense or other non-coding gene.
# Input columns 1 to 7 are the mosdepth thresholds columns, 8 to 11 the gene BED.
{
  printf 'chrom\tstart\tend\tgene\ttarget_bases\tbases_20x\tfraction_20x\n'
  bedtools intersect ${JOIN_OPTS} -a "${LOW}" -b "${GENES}" \
    | awk -F'\t' -v OFS='\t' '{ printf "%s\t%s\t%s\t%s\t%d\t%d\t%.2f\n", $1, $2, $3, $11, $3 - $2, $6, $6 / ($3 - $2) }' \
    | sort -u -k1,1 -k2,2n -k4,4
} > "${TABLE}"

cat "${TABLE}"

# Compare the two sets of targets by chromosome, start and end.
missing=$(comm -23 <(cut -f1-3 "${LOW}" | sort -u) <(tail -n +2 "${TABLE}" | cut -f1-3 | sort -u))
extra=$(comm -13 <(cut -f1-3 "${LOW}" | sort -u) <(tail -n +2 "${TABLE}" | cut -f1-3 | sort -u))
echo "targets under threshold: $(wc -l < "${LOW}")"
echo "distinct targets in the table: $(tail -n +2 "${TABLE}" | cut -f1-3 | sort -u | wc -l)"
# A target that overlaps two genes gives two rows, so rows can exceed targets.
echo "rows (target and gene pairs): $(( $(wc -l < "${TABLE}") - 1 ))"
echo "targets under threshold that are missing from the table: $(echo "${missing}" | grep -c . || true)"
if [ -n "${missing}" ] || [ -n "${extra}" ]; then
  echo "CHECK failed: the table does not hold exactly the targets under threshold." >&2
  [ -n "${missing}" ] && { echo "missing from the table:" >&2; echo "${missing}" >&2; }
  [ -n "${extra}" ] && { echo "in the table but not under threshold:" >&2; echo "${extra}" >&2; }
  exit 1
fi

# Per-gene summary: how many targets of each gene missed the threshold.
tail -n +2 "${TABLE}" | cut -f4 | sort | uniq -c | sort -k1,1nr
