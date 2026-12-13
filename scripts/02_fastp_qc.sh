#!/usr/bin/env bash
# Step 2. Read QC and adapter trimming with fastp.
# Number to check: the fraction of bases at Q30 or above after filtering.
# 0.85 or more is a common acceptance line. It comes from Illumina's instrument
# specifications: at least 85% of bases above Q30 for 2 x 100 and 2 x 150 runs on
# NovaSeq 6000 (v1.5 reagents) and NovaSeq X, averaged over the run. The same
# specifications give 75% for the longest reads (2 x 250, 2 x 300), so state the
# read length. Many labs set their own line from their past runs.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
THREADS="${THREADS:-2}"
R1="${R1:-${DATA_DIR}/${SAMPLE}_1.fastq.gz}"
R2="${R2:-${DATA_DIR}/${SAMPLE}_2.fastq.gz}"

mkdir -p "${OUT_DIR}"

# Trim adapters and write the QC report as JSON and HTML.
fastp \
  -i "${R1}" -I "${R2}" \
  -o "${OUT_DIR}/${SAMPLE}.trimmed_1.fastq.gz" -O "${OUT_DIR}/${SAMPLE}.trimmed_2.fastq.gz" \
  --json "${OUT_DIR}/${SAMPLE}.fastp.json" --html "${OUT_DIR}/${SAMPLE}.fastp.html" \
  --thread "${THREADS}"

# Read the Q30 rate after filtering from the JSON report.
jq '.summary.after_filtering.q30_rate' "${OUT_DIR}/${SAMPLE}.fastp.json"
