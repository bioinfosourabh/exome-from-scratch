#!/usr/bin/env bash
# Step 4. Mark duplicate read pairs with GATK MarkDuplicates (Picard).
# Number to check: PERCENT_DUPLICATION in the metrics file, a fraction from 0 to 1.
# Under about 0.10 to 0.20 is a convention for exomes, not a law.
set -euo pipefail

# Variables.
SAMPLE="${SAMPLE:-test}"
OUT_DIR="${OUT_DIR:-results}"
JAVA_MEM="${JAVA_MEM:--Xmx4g}"

# Mark duplicates. Reads are flagged, not removed.
gatk --java-options "${JAVA_MEM}" MarkDuplicates \
  -I "${OUT_DIR}/${SAMPLE}.sorted.bam" \
  -O "${OUT_DIR}/${SAMPLE}.markdup.bam" \
  -M "${OUT_DIR}/${SAMPLE}.markdup.metrics.txt" \
  --CREATE_INDEX true

# Print PERCENT_DUPLICATION. The column is found by name in the header line,
# so the command still works if a Picard release adds columns.
awk -F'\t' '
  $1 == "LIBRARY" { for (i = 1; i <= NF; i++) if ($i == "PERCENT_DUPLICATION") col = i; next }
  col && NF >= col { print "PERCENT_DUPLICATION", $col; exit }
' "${OUT_DIR}/${SAMPLE}.markdup.metrics.txt"
