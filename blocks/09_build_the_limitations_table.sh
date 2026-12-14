bedtools intersect -loj -b genes.bed \
  -a test.low_coverage_targets.bed \
  | awk -F'\t' -v OFS='\t' '{ print $1, $2, $3, $11,
      $3 - $2, $6, sprintf("%.2f", $6 / ($3 - $2)) }' \
  | sort -u -k1,1 -k2,2n -k4,4 > test.limitations.tsv
cat test.limitations.tsv

# targets under threshold that are missing from the
# table. Prints nothing when every one is there.
cut -f1-3 test.low_coverage_targets.bed | sort -u > low.txt
cut -f1-3 test.limitations.tsv | sort -u > table.txt
comm -23 low.txt table.txt
# targets under threshold, then targets in the table
wc -l < low.txt
wc -l < table.txt
