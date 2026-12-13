#!/usr/bin/env bash
# Test for step 8: a real missense variant must survive the filter even when the
# same site also carries a LOW-impact splice_polypyrimidine_tract_variant transcript.
#
# Fixture: tests/fixtures/review_nrip1_extra_splice_csq.vcf.gz, from the independent
# review of this repository. It is the NRIP1 missense record of the test run
# (chr21:14965206 T>G, MODERATE, not in gnomAD) with one extra CSQ entry added:
# BACH1 splice_polypyrimidine_tract_variant&intron_variant, LOW impact.
#
# The test runs scripts/08_filter_variants.sh itself on the fixture, with the
# default variables, and checks that the record is kept.
# Usage, from the repository root: bash tests/run_fixture.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "${HERE}/.." && pwd)"
FIXTURE="${HERE}/fixtures/review_nrip1_extra_splice_csq.vcf.gz"
OUT_DIR="${OUT_DIR:-results/fixture}"
EXPECT_POS="14965206"

mkdir -p "${OUT_DIR}"

# Step 8 exactly as shipped, with only the input and output paths changed.
IN_VCF="${FIXTURE}" OUT_DIR="${OUT_DIR}" SAMPLE=fixture \
  bash "${REPO}/scripts/08_filter_variants.sh"

kept=$(bcftools view -H "${OUT_DIR}/fixture.rare_protein_altering.vcf.gz" | wc -l)
pos=$(bcftools query -f '%POS\n' "${OUT_DIR}/fixture.rare_protein_altering.vcf.gz")
echo "fixture records kept by step 8: ${kept} of 1"

# For information only, not asserted: the earlier "-s worst" rule on the same record.
# It judges the site on the BACH1 LOW transcript and drops it (0 of 1 with bcftools 1.23.1).
worst=$(bcftools +split-vep "${FIXTURE}" -p vep_ -s worst \
  -c vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_gnomAD_AF:Float \
  -i '(vep_IMPACT="HIGH" || vep_IMPACT="MODERATE") && (vep_gnomAD_AF<0.01 || vep_gnomAD_AF=".")' \
  | grep -vc '^#' || true)
echo "for information, kept with the old -s worst rule: ${worst} of 1"

if [ "${kept}" -eq 1 ] && [ "${pos}" = "${EXPECT_POS}" ]; then
  echo "PASS: chr21:${EXPECT_POS} kept"
else
  echo "FAIL: chr21:${EXPECT_POS} was not kept" >&2
  exit 1
fi
