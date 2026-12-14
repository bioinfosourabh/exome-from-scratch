bwa-mem2 index genome.fasta
bwa-mem2 mem -t 1 -K 100000000 \
  -R '@RG\tID:test\tSM:test\tPL:ILLUMINA\tLB:test_lib1' \
  genome.fasta \
  test.trimmed_1.fastq.gz test.trimmed_2.fastq.gz \
  | samtools sort -@ 2 -o test.sorted.bam -
samtools index test.sorted.bam

# the "primary mapped" line holds the number to check
samtools flagstat test.sorted.bam

# contig names and lengths: BAM header against the
# reference index. Prints nothing when they agree.
samtools view -H test.sorted.bam | awk '$1 == "@SQ" {
  print substr($2, 4), substr($3, 4) }' > bam.contigs
awk '{ print $1, $2 }' genome.fasta.fai > ref.contigs
diff bam.contigs ref.contigs
