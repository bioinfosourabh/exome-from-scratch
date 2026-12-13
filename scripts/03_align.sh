#!/usr/bin/env bash
# Step 3. Align reads with bwa-mem2, sort and index with samtools.
# Number to check: the percentage on the "primary mapped" line of samtools flagstat.
# (The "mapped" line also counts secondary and supplementary alignments.)
# No published pass mark is quoted here: read it against your laboratory's past runs
# of the same kit. It falls when reads that do not belong to this reference are mixed in.
# It cannot catch a wrong genome build: the test reads aligned to GRCh37 chr21 print the
# same 100.00% (VERIFICATION.md, "Review of parts 3 to 9"). The contig check at the end
# of this script compares the BAM header with the reference index named in REF_FAI. It
# stops when a BAM from one build is used with the reference of another. It prints
# nothing when the reads were aligned to the wrong build and REF_FAI is that same wrong
# reference: know the build from the reference's source and checksum
# (VERIFICATION.md, "Second review of parts 3 to 9").
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
# Threads for samtools sort. The sorted output does not depend on this number.
THREADS="${THREADS:-2}"
# Threads for bwa-mem2 mem, and the number of input bases it reads per batch (-K).
# The bwa-mem2 help describes -K as "process INT input bases in each batch regardless
# of nThreads (for reproducibility)". That is not a promise that two runs give the same
# file. What was observed on the verification machine with bwa-mem2 2.2.1
# (VERIFICATION.md, "Second review of parts 3 to 9"):
# - The trimmed test reads hold 53,367,550 bases, so with -K 100000000 they fit in one
#   batch, and every one-batch run on record gave identical alignment records (25 test
#   runs: one thread or two, idle machine or busy).
# - With more than one batch the records differed from run to run when the machine was
#   busy, with -K or without: with both cores kept busy, -K 10000000 (6 batches) gave 2
#   record sets in 4 runs and no -K (6 batches) gave 4 in 4. On an idle machine each of
#   those settings gave one record set in 4 runs.
# - Downstream, the duplicate count of step 4 moved between 142, 143 and 144 pairs
#   (0.000532, 0.000536, 0.00054); the numbers of steps 5 and 6 did not move.
# A real exome is many batches: do not expect two runs to give identical BAM files.
# Compare the numbers of the later steps within a tolerance you set beforehand. Why the
# output varies was not investigated.
ALIGN_THREADS="${ALIGN_THREADS:-1}"
BATCH_BASES="${BATCH_BASES:-100000000}"
REF="${REF:-${DATA_DIR}/genome.fasta}"
# The reference index that the later steps (targets, calling, annotation) are built on.
# Normally the index of REF itself. Point it elsewhere to compare a BAM that came from
# another run or another laboratory.
REF_FAI="${REF_FAI:-${REF}.fai}"
R1="${R1:-${OUT_DIR}/${SAMPLE}.trimmed_1.fastq.gz}"
R2="${R2:-${OUT_DIR}/${SAMPLE}.trimmed_2.fastq.gz}"
READ_GROUP="@RG\tID:${SAMPLE}\tSM:${SAMPLE}\tPL:ILLUMINA\tLB:${SAMPLE}_lib1\tPU:${SAMPLE}_unit1"
BAM="${BAM:-${OUT_DIR}/${SAMPLE}.sorted.bam}"

mkdir -p "${OUT_DIR}"

if [ -z "${SKIP_ALIGN:-}" ]; then
  # Build the bwa-mem2 index once. It is written next to the reference.
  if [ ! -s "${REF}.bwt.2bit.64" ]; then
    bwa-mem2 index "${REF}"
  fi

  # Align with a read group, and pipe straight into a coordinate sort.
  # GATK refuses a BAM without a read group, so it is set here.
  bwa-mem2 mem -t "${ALIGN_THREADS}" -K "${BATCH_BASES}" -R "${READ_GROUP}" "${REF}" "${R1}" "${R2}" \
    | samtools sort -@ "${THREADS}" -o "${BAM}" -

  samtools index "${BAM}"
fi

# Mapping summary. The "primary mapped" line carries the number to check.
samtools flagstat "${BAM}" | tee "${OUT_DIR}/${SAMPLE}.flagstat.txt"

# Contig check: every sequence name and length in the BAM header must equal the
# reference index that the later steps use. Two builds can name a chromosome the same
# way (GRCh37 and GRCh38 both have "chr21" in UCSC naming) and differ in length.
# A BED file has no lengths, so this cannot check the target file: a target file on
# another build shows up in step 5 instead, as almost no target reaching 20x.
# Equal names and lengths do not prove equal sequence.
header_contigs=$(samtools view -H "${BAM}" | awk -F'\t' '$1 == "@SQ" {
  name = ""; len = ""
  for (i = 2; i <= NF; i++) { if ($i ~ /^SN:/) name = substr($i, 4); if ($i ~ /^LN:/) len = substr($i, 4) }
  print name "\t" len }')
if diff <(echo "${header_contigs}") <(cut -f1,2 "${REF_FAI}") > "${OUT_DIR}/${SAMPLE}.contig_check.txt"; then
  echo "contig names and lengths: BAM header equals ${REF_FAI}; contigs compared: $(echo "${header_contigs}" | wc -l)"
else
  echo "CHECK failed: contig names or lengths differ between the BAM header (<) and ${REF_FAI} (>)" >&2
  cat "${OUT_DIR}/${SAMPLE}.contig_check.txt" >&2
  exit 1
fi
