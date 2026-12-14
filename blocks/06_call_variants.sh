gatk --java-options -Xmx4g HaplotypeCaller \
  -R genome.fasta -I test.markdup.bam -O test.g.vcf.gz \
  -ERC GVCF -L targets.bed --interval-padding 100
gatk --java-options -Xmx4g GenotypeGVCFs \
  -R genome.fasta -V test.g.vcf.gz -O test.vcf.gz \
  -L targets.bed --interval-padding 100

# SNV count, then Ti/Tv (column 5 of the TSTV line)
bcftools stats test.vcf.gz > test.bcftools_stats.txt
grep '^SN.*number of SNPs:' test.bcftools_stats.txt
awk -F'\t' '$1 == "TSTV" { print "Ti/Tv", $5 }' \
  test.bcftools_stats.txt
