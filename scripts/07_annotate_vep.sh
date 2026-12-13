#!/usr/bin/env bash
# Step 7. Annotate variants with Ensembl VEP.
# Number to check: every variant line carries a CSQ annotation.
#
# Two modes:
#   gtf    Run and verified on the test data. Transcripts come from the pinned
#          GENCODE GTF and allele frequencies from the public gnomAD subset.
#          No download from Ensembl is needed.
#   cache  The usual route for a real exome (Ensembl cache, MANE Select, gnomAD
#          exome frequencies). Not yet run for this repository, because the
#          Ensembl cache download was not reachable from the verification machine.
#          It will be added here once it has been run on the test data.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
REF="${REF:-${DATA_DIR}/genome.fasta}"
VEP_MODE="${VEP_MODE:-gtf}"
GTF="${GTF:-${DATA_DIR}/chr21_gencode.gtf}"
GNOMAD="${GNOMAD:-${DATA_DIR}/gnomAD.r2.1.1.vcf.gz}"

IN_VCF="${OUT_DIR}/${SAMPLE}.vcf.gz"
OUT_VCF="${OUT_DIR}/${SAMPLE}.vep.vcf.gz"

if [ "${VEP_MODE}" = "gtf" ]; then
  # VEP reads a GTF only when it is sorted, bgzip-compressed and tabix-indexed.
  SORTED_GTF="${OUT_DIR}/$(basename "${GTF%.gtf}").sorted.gtf.gz"
  grep -v '^#' "${GTF}" | sort -t$'\t' -k1,1 -k4,4n -k5,5n | bgzip -c > "${SORTED_GTF}"
  tabix -f -p gff "${SORTED_GTF}"

  # Annotate against the GTF, and look up each allele in the gnomAD file.
  # The frequency lands in the CSQ subfield gnomAD_AF.
  vep \
    --input_file "${IN_VCF}" \
    --output_file "${OUT_VCF}" \
    --vcf --compress_output bgzip --force_overwrite \
    --gtf "${SORTED_GTF}" \
    --fasta "${REF}" \
    --symbol \
    --custom "file=${GNOMAD},short_name=gnomAD,format=vcf,type=exact,coords=0,fields=AF"
else
  echo "VEP_MODE=${VEP_MODE}: only VEP_MODE=gtf has been run and verified in this repository." >&2
  exit 1
fi

tabix -f -p vcf "${OUT_VCF}"

# List the CSQ subfields, then count variant lines with and without CSQ.
bcftools +split-vep -l "${OUT_VCF}"
echo "variant lines:          $(bcftools view -H "${OUT_VCF}" | wc -l)"
echo "variant lines with CSQ: $(bcftools view -H -i 'INFO/CSQ!="."' "${OUT_VCF}" | wc -l)"
