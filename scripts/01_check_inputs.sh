#!/usr/bin/env bash
# Step 1. Check the inputs before any compute is spent on them.
# Number to check: read pairs in R1 equal read pairs in R2, and no chromosome
# name in the target BED is missing from the reference index.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
R1="${R1:-${DATA_DIR}/${SAMPLE}_1.fastq.gz}"
R2="${R2:-${DATA_DIR}/${SAMPLE}_2.fastq.gz}"
REF="${REF:-${DATA_DIR}/genome.fasta}"
TARGETS="${TARGETS:-${DATA_DIR}/targets.bed}"

# Look at the first two records of R1.
# In an interactive shell this is: zcat test_1.fastq.gz | head -n 8
# Inside a script with "set -o pipefail" that pipe exits 141, because head
# closes the pipe while zcat is still writing. Process substitution avoids it.
head -n 8 <(zcat "${R1}")

# Count reads in each file. A FASTQ record is four lines.
n1=$(( $(zcat "${R1}" | wc -l) / 4 ))
n2=$(( $(zcat "${R2}" | wc -l) / 4 ))
echo "reads in R1: ${n1}"
echo "reads in R2: ${n2}"
if [ "${n1}" -ne "${n2}" ]; then
  echo "R1 and R2 have different read counts" >&2
  exit 1
fi

# List chromosome names used in the BED that are absent from the reference index.
# An empty list is the result you want. A full list usually means a build mismatch
# (for example "21" in the BED and "chr21" in the reference).
missing=$(comm -23 <(cut -f1 "${TARGETS}" | sort -u) <(cut -f1 "${REF}.fai" | sort -u))
echo "BED chromosome names missing from ${REF}.fai: $(echo "${missing}" | grep -c . || true)"
if [ -n "${missing}" ]; then
  echo "${missing}" >&2
  exit 1
fi
