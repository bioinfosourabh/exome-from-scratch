#!/usr/bin/env bash
# Planted faults for the checks of steps 3, 7 and 9. Each fault is planted on a copy,
# the step's own script is run on it, and the test passes only if the script stops
# with exit code 1 and a "CHECK failed" line. A control run on the unchanged files
# must exit 0.
#
# Needs a finished run: data/ and results/ as written by data/get_test_data.sh and
# scripts 01 to 09. Nothing in data/ or results/ is changed; the copies go to
# results/plants/.
# Usage, from the repository root: bash tests/run_plants.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "${HERE}/.." && pwd)"
DATA_DIR="${DATA_DIR:-data}"
OUT_DIR="${OUT_DIR:-results}"
SAMPLE="${SAMPLE:-test}"
P="${OUT_DIR}/plants"
rm -rf "${P}"
mkdir -p "${P}"
fail=0

expect() {
  # expect NAME WANTED_EXIT LOGSTEM  (reads the exit code from LOGSTEM.exit)
  local name="$1" want="$2" stem="$3" got
  got=$(cat "${stem}.exit")
  if [ "${got}" -eq "${want}" ] && { [ "${want}" -eq 0 ] || grep -q '^CHECK failed' "${stem}.err"; }; then
    echo "ok    ${name}: exit ${got}$( [ "${want}" -ne 0 ] && echo ", $(grep -m1 '^CHECK failed' "${stem}.err")" )"
  else
    echo "WRONG ${name}: exit ${got}, wanted ${want}"
    fail=1
  fi
}
run() {
  # run LOGSTEM CMD...
  local stem="$1"; shift
  "$@" > "${stem}.out" 2> "${stem}.err"
  echo $? > "${stem}.exit"
}

# ---- Step 3: the contig check, on a BAM whose header carries another length.
# The header is rewritten to the GRCh37 length of chr21 (48,129,895 bases). The reads
# are untouched: this plants only what the check reads. Aligning the test reads to
# GRCh37 itself is recorded in VERIFICATION.md.
samtools view -H "${OUT_DIR}/${SAMPLE}.sorted.bam" \
  | sed 's/\(SN:chr21\tLN:\)[0-9]*/\148129895/' > "${P}/header37.sam"
samtools reheader "${P}/header37.sam" "${OUT_DIR}/${SAMPLE}.sorted.bam" > "${P}/len37.sorted.bam"
run "${P}/s3_control" env SKIP_ALIGN=1 OUT_DIR="${P}" BAM="${OUT_DIR}/${SAMPLE}.sorted.bam" REF_FAI="${DATA_DIR}/genome.fasta.fai" bash "${REPO}/scripts/03_align.sh"
expect "step 3 control (unchanged BAM)" 0 "${P}/s3_control"
run "${P}/s3_len37" env SKIP_ALIGN=1 OUT_DIR="${P}" BAM="${P}/len37.sorted.bam" REF_FAI="${DATA_DIR}/genome.fasta.fai" bash "${REPO}/scripts/03_align.sh"
expect "step 3 plant (header length of another build)" 1 "${P}/s3_len37"

# ---- Step 7: one extra variant on a sequence the annotation does not have.
{
  bcftools view -h "${OUT_DIR}/${SAMPLE}.vcf.gz" | grep -v '^#CHROM'
  echo '##contig=<ID=chrPLANT,length=1000000>'
  bcftools view -h "${OUT_DIR}/${SAMPLE}.vcf.gz" | grep '^#CHROM'
  bcftools view -H "${OUT_DIR}/${SAMPLE}.vcf.gz"
  bcftools view -H "${OUT_DIR}/${SAMPLE}.vcf.gz" | head -n 1 | awk -F'\t' -v OFS='\t' '{ $1 = "chrPLANT"; $2 = 5000; print }'
} | bgzip -c > "${P}/extra_contig.vcf.gz"
tabix -f -p vcf "${P}/extra_contig.vcf.gz"
run "${P}/s7_control" env OUT_DIR="${P}" IN_VCF="${OUT_DIR}/${SAMPLE}.vcf.gz" OUT_VCF="${P}/control.vep.vcf.gz" bash "${REPO}/scripts/07_annotate_vep.sh"
expect "step 7 control (unchanged VCF)" 0 "${P}/s7_control"
run "${P}/s7_extra" env OUT_DIR="${P}" IN_VCF="${P}/extra_contig.vcf.gz" OUT_VCF="${P}/extra_contig.vep.vcf.gz" bash "${REPO}/scripts/07_annotate_vep.sh"
expect "step 7 plant (variant on a sequence missing from the annotation)" 1 "${P}/s7_extra"

# ---- Step 9: a gap outside every gene, plus a target that lies in two genes.
# Without -loj the gap is dropped and the two-gene target adds a row, so the row count
# still equals the target count. The set comparison must stop the script.
LOW="${OUT_DIR}/${SAMPLE}.low_coverage_targets.bed"
first=$(head -n 1 "${LOW}")
{
  cat "${LOW}"
  printf 'chr21\t5000000\t5000100\tPLANT_NO_GENE\t0\t0\t0\n'
} | sort -k1,1 -k2,2n > "${P}/low_plus_gap.bed"
{
  cat "${DATA_DIR}/genes.bed"
  echo "${first}" | awk -F'\t' -v OFS='\t' '{ print $1, $2, $3, "PLANT_SECOND_GENE" }'
} | sort -k1,1 -k2,2n > "${P}/genes_plus_overlap.bed"
run "${P}/s9_control" env OUT_DIR="${P}" SAMPLE=control LOW="${LOW}" GENES="${DATA_DIR}/genes.bed" bash "${REPO}/scripts/09_limitations_table.sh"
expect "step 9 control (unchanged files)" 0 "${P}/s9_control"
run "${P}/s9_loj" env OUT_DIR="${P}" SAMPLE=plant_loj LOW="${P}/low_plus_gap.bed" GENES="${P}/genes_plus_overlap.bed" bash "${REPO}/scripts/09_limitations_table.sh"
expect "step 9 plant with -loj (gap kept, shown with gene '.')" 0 "${P}/s9_loj"
run "${P}/s9_noloj" env OUT_DIR="${P}" SAMPLE=plant_noloj JOIN_OPTS="-wa -wb" LOW="${P}/low_plus_gap.bed" GENES="${P}/genes_plus_overlap.bed" bash "${REPO}/scripts/09_limitations_table.sh"
expect "step 9 plant without -loj (gap dropped, two-gene target adds a row)" 1 "${P}/s9_noloj"
echo "step 9 plant without -loj: targets $(wc -l < "${P}/low_plus_gap.bed"), table rows $(( $(wc -l < "${P}/plant_noloj.limitations.tsv") - 1 )) (equal counts, different sets)"

if [ "${fail}" -eq 0 ]; then
  echo "PASS: every planted fault stopped its script, and every control ran clean"
else
  echo "FAIL: see the WRONG lines above" >&2
  exit 1
fi
