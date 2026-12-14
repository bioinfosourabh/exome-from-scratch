# VEP reads a GTF only sorted, bgzipped and indexed
grep -v '^#' chr21_gencode.gtf \
  | sort -t$'\t' -k1,1 -k4,4n -k5,5n \
  | bgzip -c > chr21_gencode.sorted.gtf.gz
tabix -f -p gff chr21_gencode.sorted.gtf.gz
vep --input_file test.vcf.gz --force_overwrite \
  --output_file test.vep.vcf.gz --vcf --symbol \
  --compress_output bgzip --fasta genome.fasta \
  --gtf chr21_gencode.sorted.gtf.gz \
  --custom gnomAD.r2.1.1.vcf.gz,gnomAD,vcf,exact,0,AF
# variant lines in, then lines out with an annotation
bcftools view -H test.vcf.gz | wc -l
bcftools view -H -i 'INFO/CSQ!="."' test.vep.vcf.gz | wc -l
