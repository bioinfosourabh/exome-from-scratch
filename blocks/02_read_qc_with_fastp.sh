fastp -i test_1.fastq.gz -I test_2.fastq.gz \
      -o test.trimmed_1.fastq.gz \
      -O test.trimmed_2.fastq.gz \
      --json test.fastp.json \
      --html test.fastp.html --thread 2

# fraction of bases at Q30 or above
jq '.summary.after_filtering.q30_rate' \
   test.fastp.json
