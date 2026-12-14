gatk --java-options -Xmx4g MarkDuplicates \
  -I test.sorted.bam -O test.markdup.bam \
  -M test.markdup.metrics.txt --CREATE_INDEX true

# one line per library: duplicate fraction, library size
awk -F'\t' '$1 == "LIBRARY" {
  for (i = 1; i <= NF; i++) c[$i] = i; next }
c["LIBRARY"] && !NF { exit }
c["LIBRARY"] { print $1,
  "PERCENT_DUPLICATION", $c["PERCENT_DUPLICATION"],
  "ESTIMATED_LIBRARY_SIZE", $c["ESTIMATED_LIBRARY_SIZE"] }
' test.markdup.metrics.txt
