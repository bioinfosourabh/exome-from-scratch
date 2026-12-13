#!/usr/bin/env bash
# Step 3. Align reads with bwa-mem2, sort and index with samtools.
# Number to check: the percentage on the "primary mapped" line of samtools flagstat.
# (The "mapped" line also counts secondary and supplementary alignments.)
# More than 99% is a common convention when the reads and the reference are the
# same species and build.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
# Threads for samtools sort. The sorted output does not depend on this number.
THREADS="${THREADS:-2}"
# Threads for bwa-mem2 mem. The default is 1 because 2-thread runs of bwa-mem2 2.2.1
# were not reproducible on the verification machine: reads that map equally well to
# several places (mapping quality 0) were placed differently from run to run, and
# PERCENT_DUPLICATION in step 4 changed in 2 of 9 runs (VERIFICATION.md, correction 10).
# The expected values in expected/ were produced with 1 thread. More threads are
# faster; set ALIGN_THREADS=8, for example, and accept small run-to-run differences.
ALIGN_THREADS="${ALIGN_THREADS:-1}"
REF="${REF:-${DATA_DIR}/genome.fasta}"
R1="${R1:-${OUT_DIR}/${SAMPLE}.trimmed_1.fastq.gz}"
R2="${R2:-${OUT_DIR}/${SAMPLE}.trimmed_2.fastq.gz}"
READ_GROUP="@RG\tID:${SAMPLE}\tSM:${SAMPLE}\tPL:ILLUMINA\tLB:${SAMPLE}_lib1\tPU:${SAMPLE}_unit1"

mkdir -p "${OUT_DIR}"

# Build the bwa-mem2 index once. It is written next to the reference.
if [ ! -s "${REF}.bwt.2bit.64" ]; then
  bwa-mem2 index "${REF}"
fi

# Align with a read group, and pipe straight into a coordinate sort.
# GATK refuses a BAM without a read group, so it is set here.
bwa-mem2 mem -t "${ALIGN_THREADS}" -R "${READ_GROUP}" "${REF}" "${R1}" "${R2}" \
  | samtools sort -@ "${THREADS}" -o "${OUT_DIR}/${SAMPLE}.sorted.bam" -

samtools index "${OUT_DIR}/${SAMPLE}.sorted.bam"

# Mapping summary. The "primary mapped" line carries the number to check.
samtools flagstat "${OUT_DIR}/${SAMPLE}.sorted.bam" | tee "${OUT_DIR}/${SAMPLE}.flagstat.txt"
