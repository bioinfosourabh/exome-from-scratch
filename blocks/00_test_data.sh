# nf-core/test-datasets, branch modules, pinned commit
base=https://raw.githubusercontent.com/nf-core/test-datasets/5c30c7272b4e3483236e6d5ab3afeb2d457ed0b0/data/genomics/homo_sapiens
curl -fLO $base/illumina/fastq/test_1.fastq.gz
curl -fLO $base/illumina/fastq/test_2.fastq.gz
curl -fLO $base/genome/chr21/sequence/genome.fasta
curl -fLO $base/genome/chr21/sequence/genome.fasta.fai
curl -fLO $base/genome/chr21/sequence/genome.dict
curl -fLO $base/genome/chr21/sequence/chr21_gencode.gtf
curl -fLO $base/genome/chr21/germlineresources/gnomAD.r2.1.1.vcf.gz
curl -fLO $base/genome/chr21/germlineresources/gnomAD.r2.1.1.vcf.gz.tbi

# every line must end in OK
sha256sum -c <<'EOF'
bae22d1ab233d9a746d7f6413dbc99f3c4a24b278eba97286940b3460f4dac97  test_1.fastq.gz
d89ff7b7009e29c31f7722646dfec7fe6dd1ac90c2a82e631e59685065c9dddf  test_2.fastq.gz
634829fe7eba3074f481818a448f7e504e19bdcb992d3388aad4de034739e0b2  genome.fasta
2e601331315e6e04fc6c56b6ccce82676cb829b1025f87111d2932605101a420  genome.fasta.fai
f6368abd435eb3cc59cc6f0ab0cc9e7895e6de8d7d74461de7c84c92bad3a629  genome.dict
41372960a6f4d57bd41249f85051e16615ccb5f48dfe50a41aa9082d6f07c0a0  chr21_gencode.gtf
2a003b515958a07a3e026a7f32809ac1f144865d24cf8efa2970be2002da9d0b  gnomAD.r2.1.1.vcf.gz
f08f1dba78efd928f62a1965f06244d5110d51cd81ded56670b0d53ecea02bc1  gnomAD.r2.1.1.vcf.gz.tbi
EOF

# targets.bed: the coding exons (CDS) of the annotation, merged
awk -F'\t' -v OFS='\t' '$3 == "CDS" {
  match($0, /gene_name "[^"]+"/)
  print $1, $4 - 1, $5, substr($0, RSTART + 11, RLENGTH - 12)
}' chr21_gencode.gtf \
  | sort -k1,1 -k2,2n \
  | bedtools merge -i - -c 4 -o distinct > targets.bed

# genes.bed: one line per coding gene (GENCODE types
# protein_coding, IG_*_gene and TR_*_gene)
awk -F'\t' -v OFS='\t' '$3 == "gene" &&
  /gene_type "(protein_coding|IG_._gene|TR_._gene)"/ {
  match($0, /gene_name "[^"]+"/)
  print $1, $4 - 1, $5, substr($0, RSTART + 11, RLENGTH - 12)
}' chr21_gencode.gtf \
  | sort -k1,1 -k2,2n > genes.bed
wc -l targets.bed genes.bed
