# the first read
zcat test_1.fastq.gz | head -n 4

# reads in R1 and R2: the numbers must match
echo $(( $(zcat test_1.fastq.gz | wc -l) / 4 ))
echo $(( $(zcat test_2.fastq.gz | wc -l) / 4 ))

# BED chromosome names missing from the reference
comm -23 <(cut -f1 targets.bed | sort -u) \
         <(cut -f1 genome.fasta.fai | sort -u)
