#!/usr/bin/env bash
# Step 8. Sort variants by impact and population frequency with bcftools.
# Numbers to check: the count at every step of the filter, and how many variants
# were found in the frequency file at all.
#   variant sites in
#   found in the frequency file            (0 here means the frequency filter did nothing)
#   with a HIGH or MODERATE transcript
#     of those, frequency below AF_MAX     -> rare, protein-altering
#     of those, not in the frequency file  -> frequency unknown
# A variant that is not in the frequency file is reported as "frequency unknown". It is
# never counted as rare: absence can mean a new variant, and it can equally mean a
# frequency file that is truncated or on another build, which raises no error.
# No number of variants to expect is given: it depends on the sample, the targets and
# the frequency file.
# Splice-region variants have LOW impact and fail an impact filter, so every transcript
# above MODIFIER is listed as well, before anything is discarded.
# Steps 6 to 8 apply no variant quality filter (see the note in step 6).
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
OUT_DIR="${OUT_DIR:-results}"
# Name of the allele frequency subfield inside CSQ.
# gnomAD_AF matches step 7 in gtf mode, the only mode run so far.
AF_FIELD="${AF_FIELD:-gnomAD_AF}"
# Frequency ceiling. Below 0.01 is a working convention, not a rule; laboratories set their
# own. Pedersen et al. 2021 (npj Genom Med 6:60) used 0.01 for recessive and 0.001 for
# dominant and de novo models.
AF_MAX="${AF_MAX:-0.01}"
# Transcript rule.
#   all   Every transcript is tested; a site passes the impact test when any transcript
#         does (run and verified). The default.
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
SPLIT_VCF="${OUT_DIR}/${SAMPLE}.split.vcf.gz"
RARE_VCF="${RARE_VCF:-${OUT_DIR}/${SAMPLE}.rare_protein_altering.vcf.gz}"
UNKNOWN_VCF="${UNKNOWN_VCF:-${OUT_DIR}/${SAMPLE}.frequency_unknown.vcf.gz}"

mkdir -p "${OUT_DIR}"

# Turn CSQ subfields into INFO tags with the prefix vep_, one value per transcript.
# The prefix matters: VEP declares INFO/gnomAD_AF as a string in the header, and
# without a prefix the numeric comparison fails with
# "cannot use arithmetic operators to compare strings and numbers".
# The frequency is per allele, so it is the same on every transcript of a site.
bcftools +split-vep "${IN_VCF}" \
  -p vep_ \
  -s "${TRANSCRIPTS}" \
  -c "vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_${AF_FIELD}:Float" \
  -Oz -o "${SPLIT_VCF}"

IMPACT="vep_IMPACT=\"HIGH\" || vep_IMPACT=\"MODERATE\""
count() { bcftools view -H "$@" "${SPLIT_VCF}" | wc -l; }

n_in=$(count)
n_freq=$(count -i "vep_${AF_FIELD}!=\".\"")
n_impact=$(count -i "${IMPACT}")
bcftools view -i "(${IMPACT}) && vep_${AF_FIELD}<${AF_MAX}" -Oz -o "${RARE_VCF}" "${SPLIT_VCF}"
bcftools view -i "(${IMPACT}) && vep_${AF_FIELD}=\".\"" -Oz -o "${UNKNOWN_VCF}" "${SPLIT_VCF}"
tabix -f -p vcf "${RARE_VCF}"
tabix -f -p vcf "${UNKNOWN_VCF}"
n_rare=$(bcftools view -H "${RARE_VCF}" | wc -l)
n_unknown=$(bcftools view -H "${UNKNOWN_VCF}" | wc -l)

echo "variant sites in:                              ${n_in}"
echo "found in the frequency file:                   ${n_freq}"
echo "with a HIGH or MODERATE transcript:            ${n_impact}"
echo "  of those, frequency below ${AF_MAX}:              ${n_rare}"
echo "  of those, frequency unknown (not in the file): ${n_unknown}"
if [ "${n_in}" -gt 0 ] && [ "${n_freq}" -eq 0 ]; then
  echo "NOTE: no variant was found in the frequency file, so the frequency filter removed nothing and was not exercised."
fi

# Both groups as one table: one row for each transcript of HIGH or MODERATE impact
# (-d writes one line per transcript; the filter then applies to each line).
{
  printf 'chrom\tpos\tref\talt\tgene\tconsequence\timpact\tgnomad_af\tfrequency_status\tgenotype\n'
  bcftools +split-vep "${IN_VCF}" \
    -p vep_ -s "${TRANSCRIPTS}" -d \
    -c "vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_${AF_FIELD}:Float" \
    -i "(${IMPACT}) && (vep_${AF_FIELD}<${AF_MAX} || vep_${AF_FIELD}=\".\")" \
    -f "%CHROM\t%POS\t%REF\t%ALT\t%vep_SYMBOL\t%vep_Consequence\t%vep_IMPACT\t%vep_${AF_FIELD}\t[%GT]\n" \
    | awk -F'\t' -v OFS='\t' -v max="${AF_MAX}" '{ print $1, $2, $3, $4, $5, $6, $7, $8, ($8 == "." ? "unknown" : "below_" max), $9 }'
} > "${OUT_DIR}/${SAMPLE}.protein_altering.tsv"
cat "${OUT_DIR}/${SAMPLE}.protein_altering.tsv"

# Splice check: every transcript above MODIFIER, whatever the filter did, so LOW-impact
# splice variants are seen together with the others. Review the LOW splice lines by hand.
bcftools +split-vep "${IN_VCF}" -s all -d \
  -f "%POS %SYMBOL %Consequence %IMPACT %${AF_FIELD}\n" \
  | awk '$4 != "MODIFIER"' | sort -u \
  > "${OUT_DIR}/${SAMPLE}.above_modifier.txt"
cat "${OUT_DIR}/${SAMPLE}.above_modifier.txt"
echo "low-impact splice entries set aside for review: $(awk '$4 == "LOW" && $3 ~ /splice/' "${OUT_DIR}/${SAMPLE}.above_modifier.txt" | wc -l)"
