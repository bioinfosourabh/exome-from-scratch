#!/usr/bin/env bash
# Step 7. Annotate variants with Ensembl VEP.
# Numbers to check: variant lines in the input VCF, and variant lines in the output
# that carry a CSQ annotation. They must be equal. The first count comes from the
# input because VEP can skip a variant (for example one on a sequence that the
# annotation does not have): a skipped variant is in no output line at all.
# What the two counts cannot catch: an annotation file that is incomplete (a variant
# then gets a CSQ entry such as intergenic_variant where a gene should be), and a
# frequency file that does not match (step 8 counts how many variants received a
# frequency).
#
# Two modes:
#   gtf    Run and verified on the test data. Transcripts come from the pinned
#          GENCODE GTF and allele frequencies from the public gnomAD subset.
#          No download from Ensembl is needed.
#   cache  VEP's Ensembl cache with MANE Select and gnomAD exome frequencies.
#          Not yet run for this repository, because the Ensembl cache download was
#          not reachable from the verification machine. It will be added here once
#          it has been run on the test data.
#
# Frequencies: this command copies one field, AF, the overall gnomAD frequency, and the
# records of the test gnomAD file carry only AC and AF. On a full gnomAD file, use the
# highest frequency across continental population groups, not only the global figure
# (Gudmundsson et al. 2022, Hum Mutat 43:1012-1030, doi:10.1002/humu.24309; Ghosh et al.
# 2018, Hum Mutat 39:1525-1530, doi:10.1002/humu.23642). That was not run here.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
REF="${REF:-${DATA_DIR}/genome.fasta}"
VEP_MODE="${VEP_MODE:-gtf}"
GTF="${GTF:-${DATA_DIR}/chr21_gencode.gtf}"
GNOMAD="${GNOMAD:-${DATA_DIR}/gnomAD.r2.1.1.vcf.gz}"

IN_VCF="${IN_VCF:-${OUT_DIR}/${SAMPLE}.vcf.gz}"
OUT_VCF="${OUT_VCF:-${OUT_DIR}/${SAMPLE}.vep.vcf.gz}"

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

# List the CSQ subfields, then compare variant lines in with annotated lines out.
bcftools +split-vep -l "${OUT_VCF}"
n_in=$(bcftools view -H "${IN_VCF}" | wc -l)
n_out=$(bcftools view -H "${OUT_VCF}" | wc -l)
n_csq=$(bcftools view -H -i 'INFO/CSQ!="."' "${OUT_VCF}" | wc -l)
echo "variant lines in the input:      ${n_in}"
echo "variant lines in the output:     ${n_out}"
echo "output lines with CSQ:           ${n_csq}"
if [ "${n_in}" -ne "${n_csq}" ]; then
  echo "CHECK failed: ${n_in} variant lines went in and ${n_csq} came out with an annotation." >&2
  echo "VEP's own messages are in ${OUT_VCF}_warnings.txt, if it wrote that file." >&2
  exit 1
fi
