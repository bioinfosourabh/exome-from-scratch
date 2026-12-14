# CSQ fields as INFO tags, from every transcript
bcftools +split-vep test.vep.vcf.gz -p vep_ -s all \
  -c vep_IMPACT,vep_gnomAD_AF:Float \
  -Oz -o test.split.vcf.gz
hm='vep_IMPACT="HIGH" || vep_IMPACT="MODERATE"'
n() { bcftools view -H "$@" test.split.vcf.gz | wc -l; }
n                                   # variants in
n -i 'vep_gnomAD_AF!="."'           # in the frequency file
n -i "$hm"                          # HIGH or MODERATE
n -i "($hm) && vep_gnomAD_AF<0.01"  # ... and below 1%
n -i "($hm) && vep_gnomAD_AF=\".\"" # ... frequency unknown
bcftools view -i "($hm) && vep_gnomAD_AF<0.01" -Oz \
  -o test.rare_protein_altering.vcf.gz test.split.vcf.gz
bcftools view -i "($hm) && vep_gnomAD_AF=\".\"" -Oz \
  -o test.frequency_unknown.vcf.gz test.split.vcf.gz
# every transcript above MODIFIER, splice variants included
bcftools +split-vep test.vep.vcf.gz -s all -d \
  -f '%POS %SYMBOL %Consequence %IMPACT %gnomAD_AF\n' \
  | awk '$4 != "MODIFIER"' | sort -u
