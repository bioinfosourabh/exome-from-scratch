mosdepth --by targets.bed --thresholds 10,20,30 \
  test test.markdup.bam
# targets under 95% of bases at 20x (column 6)
zcat test.thresholds.bed.gz \
  | awk 'NR>1 && $6/($3-$2) < 0.95' \
  > test.low_coverage_targets.bed
wc -l < test.low_coverage_targets.bed

# fraction of all target bases at 20x or more
zcat test.thresholds.bed.gz | awk 'NR>1 {
  len += $3 - $2; b20 += $6 }
  END { printf "%.4f\n", b20 / len }'
