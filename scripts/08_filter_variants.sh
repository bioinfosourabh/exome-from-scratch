#!/usr/bin/env bash
# Step 8. Keep rare, protein-altering variants with bcftools.
# Number to check: the count of variant sites before and after the filter.
# A real exome gives tens of survivors, not thousands. Every survivor has at least
# one transcript with HIGH or MODERATE impact, and a frequency below AF_MAX or none.
# Splice-region variants have LOW impact and are dropped by an impact filter,
# so every transcript above MODIFIER is listed as well, before anything is discarded.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
OUT_DIR="${OUT_DIR:-results}"
# Name of the allele frequency subfield inside CSQ.
# gnomAD_AF matches step 7 in gtf mode, the only mode run so far.
AF_FIELD="${AF_FIELD:-gnomAD_AF}"
# Frequency ceiling. 0.01 is a convention, and stricter values are common for dominant disease.
AF_MAX="${AF_MAX:-0.01}"
# Transcript rule.
#   all   Every transcript is tested; a site is kept when any transcript passes
#         (run and verified). The default.
# Do not use "worst" with this filter. "worst" picks one transcript by split-vep's
# own severity scale, which does not list splice_polypyrimidine_tract_variant (and
# some other newer VEP terms) and so ranks it above missense_variant. A site with a
# missense transcript and a LOW-impact splice_polypyrimidine_tract transcript is then
# judged on the LOW one and dropped (tests/run_fixture.sh shows the case).
TRANSCRIPTS="${TRANSCRIPTS:-all}"
if [ "${TRANSCRIPTS}" != "all" ]; then
  echo "TRANSCRIPTS=${TRANSCRIPTS}: only TRANSCRIPTS=all has been run and verified in this repository." >&2
  exit 1
fi

IN_VCF="${IN_VCF:-${OUT_DIR}/${SAMPLE}.vep.vcf.gz}"
OUT_VCF="${OUT_VCF:-${OUT_DIR}/${SAMPLE}.rare_protein_altering.vcf.gz}"

# CSQ subfields to split into INFO tags with the prefix vep_, and the filter on them.
# The prefix matters: VEP declares INFO/gnomAD_AF as a string in the header, and
# without a prefix the numeric comparison fails with
# "cannot use arithmetic operators to compare strings and numbers".
# A variant absent from gnomAD has a missing frequency (".") and is kept as rare.
# The frequency is per allele, so it is the same on every transcript of a site.
COLUMNS="vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_${AF_FIELD}:Float"
FILTER="(vep_IMPACT=\"HIGH\" || vep_IMPACT=\"MODERATE\") && (vep_${AF_FIELD}<${AF_MAX} || vep_${AF_FIELD}=\".\")"

mkdir -p "${OUT_DIR}" "$(dirname "${OUT_VCF}")"

# Keep a site when any selected transcript passes the filter.
bcftools +split-vep "${IN_VCF}" \
  -p vep_ \
  -s "${TRANSCRIPTS}" \
  -c "${COLUMNS}" \
  -i "${FILTER}" \
  -Oz -o "${OUT_VCF}"
tabix -f -p vcf "${OUT_VCF}"

# Count before and after.
echo "variant sites before the filter: $(bcftools view -H "${IN_VCF}" | wc -l)"
echo "variant sites after the filter:  $(bcftools view -H "${OUT_VCF}" | wc -l)"

# Survivors as a table: one row for each transcript that passes the filter
# (-d writes one line per transcript; the filter then applies to each line).
{
  printf 'chrom\tpos\tref\talt\tgene\tconsequence\timpact\tgnomad_af\tgenotype\n'
  bcftools +split-vep "${IN_VCF}" \
    -p vep_ -s "${TRANSCRIPTS}" -d \
    -c "${COLUMNS}" \
    -i "${FILTER}" \
    -f "%CHROM\t%POS\t%REF\t%ALT\t%vep_SYMBOL\t%vep_Consequence\t%vep_IMPACT\t%vep_${AF_FIELD}\t[%GT]\n"
} > "${OUT_DIR}/${SAMPLE}.rare_protein_altering.tsv"
cat "${OUT_DIR}/${SAMPLE}.rare_protein_altering.tsv"

# Splice check: every transcript above MODIFIER, whatever the filter did, so LOW-impact
# splice variants are seen together with the survivors. Review the LOW splice lines by hand.
bcftools +split-vep "${IN_VCF}" -s all -d \
  -f "%POS %SYMBOL %Consequence %IMPACT %${AF_FIELD}\n" \
  | awk '$4 != "MODIFIER"' | sort -u \
  > "${OUT_DIR}/${SAMPLE}.above_modifier.txt"
cat "${OUT_DIR}/${SAMPLE}.above_modifier.txt"
echo "low-impact splice entries set aside for review: $(awk '$4 == "LOW" && $3 ~ /splice/' "${OUT_DIR}/${SAMPLE}.above_modifier.txt" | wc -l)"
