#!/usr/bin/env bash
# Step 6. Call germline variants with GATK HaplotypeCaller in GVCF mode,
# then genotype the GVCF.
# Number to check: the transition to transversion ratio (Ti/Tv) of the SNVs.
# Near 3.0 to 3.3 is the value GATK's documentation gives for a human exome, and 2.0 to
# 2.1 for a whole genome ("Evaluating the quality of a germline short variant callset",
# gatk.broadinstitute.org, read 13 December 2026). The same page says the exome value
# moves with the length of the flanking sequence, and the 100-base padding used below
# takes in intronic flanks. General background from that page, not measured here:
# a ratio that is too low suggests more false positive calls. The ratio is defined on
# SNVs only, so it says nothing about indels, and it needs the thousands of SNVs of a
# real exome; the test data gives only 7.
# No variant quality filter is applied in steps 6 to 8: the raw calls of GenotypeGVCFs
# go straight to annotation, whatever their depth or quality (the test data has calls
# at depth 2 and 4). That keeps the steps short; it is not a recommended route for a
# real sample.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
REF="${REF:-${DATA_DIR}/genome.fasta}"
TARGETS="${TARGETS:-${DATA_DIR}/targets.bed}"
PADDING="${PADDING:-100}"
JAVA_MEM="${JAVA_MEM:--Xmx4g}"

# GATK needs genome.fasta.fai and genome.dict next to the reference.
[ -s "${REF}.fai" ] || samtools faidx "${REF}"
[ -s "${REF%.fasta}.dict" ] || samtools dict -o "${REF%.fasta}.dict" "${REF}"

# Call per-sample, restricted to the targets plus padding on each side.
gatk --java-options "${JAVA_MEM}" HaplotypeCaller \
  -R "${REF}" \
  -I "${OUT_DIR}/${SAMPLE}.markdup.bam" \
  -O "${OUT_DIR}/${SAMPLE}.g.vcf.gz" \
  -ERC GVCF \
  -L "${TARGETS}" --interval-padding "${PADDING}"

# Turn the GVCF into genotypes.
gatk --java-options "${JAVA_MEM}" GenotypeGVCFs \
  -R "${REF}" \
  -V "${OUT_DIR}/${SAMPLE}.g.vcf.gz" \
  -O "${OUT_DIR}/${SAMPLE}.vcf.gz" \
  -L "${TARGETS}" --interval-padding "${PADDING}"

# Summary statistics. On the TSTV line, column 5 is Ti/Tv.
bcftools stats "${OUT_DIR}/${SAMPLE}.vcf.gz" > "${OUT_DIR}/${SAMPLE}.bcftools_stats.txt"
grep '^SN' "${OUT_DIR}/${SAMPLE}.bcftools_stats.txt" | cut -f3-
awk -F'\t' '$1 == "TSTV" { print "Ti/Tv", $5 }' "${OUT_DIR}/${SAMPLE}.bcftools_stats.txt"

# Not run in this repository: benchmarking against a truth set with hap.py.
# It needs a sample with a published truth VCF and confident-region BED
# (for example a Genome in a Bottle sample), which this test data does not have.
# The benchmarking command will be added here once it has been run.
