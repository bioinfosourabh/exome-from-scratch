#!/usr/bin/env bash
# Step 4. Mark duplicate read pairs with GATK MarkDuplicates (Picard).
# Numbers to check, for every library row of the metrics file: PERCENT_DUPLICATION,
# a fraction from 0 to 1, and ESTIMATED_LIBRARY_SIZE beside it.
# Under about 0.10 to 0.20 is a working convention with no single published source;
# laboratories set their own.
# What the fraction cannot catch:
#   - A library with few distinct fragments that is sequenced shallowly. The fraction
#     rises with depth, so the same thin library passes at low depth and fails at high
#     depth. ESTIMATED_LIBRARY_SIZE stays about the same at both depths.
#   - The same fragments sequenced under two library names. MarkDuplicates only
#     compares reads within one library (the LB tag of the read group).
# Both cases were planted and measured: VERIFICATION.md, "Review of parts 3 to 9".
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
OUT_DIR="${OUT_DIR:-results}"
JAVA_MEM="${JAVA_MEM:--Xmx4g}"
IN_BAM="${IN_BAM:-${OUT_DIR}/${SAMPLE}.sorted.bam}"

# Mark duplicates. Reads are flagged, not removed.
gatk --java-options "${JAVA_MEM}" MarkDuplicates \
  -I "${IN_BAM}" \
  -O "${OUT_DIR}/${SAMPLE}.markdup.bam" \
  -M "${OUT_DIR}/${SAMPLE}.markdup.metrics.txt" \
  --CREATE_INDEX true

# Print one line per library. Columns are found by name in the header line, so the
# command still works if a Picard release adds columns. The metrics rows end at the
# first empty line; a histogram follows it.
awk -F'\t' '
  $1 == "LIBRARY" { for (i = 1; i <= NF; i++) c[$i] = i; next }
  c["LIBRARY"] && !NF { exit }
  c["LIBRARY"] { print $1, "PERCENT_DUPLICATION", $c["PERCENT_DUPLICATION"], "ESTIMATED_LIBRARY_SIZE", $c["ESTIMATED_LIBRARY_SIZE"] }
' "${OUT_DIR}/${SAMPLE}.markdup.metrics.txt"
