#!/usr/bin/env bash
# Download the public test data used by every script in this repository.
# Source: nf-core/test-datasets, branch "modules", pinned to one commit.
# Usage: bash data/get_test_data.sh [destination folder]
# Needs: curl, sha256sum, awk, sort, bedtools (for the derived BED files).
set -euo pipefail

# Variables.
COMMIT="5c30c7272b4e3483236e6d5ab3afeb2d457ed0b0"
BASE="https://raw.githubusercontent.com/nf-core/test-datasets/${COMMIT}/data/genomics/homo_sapiens"
DEST="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"

mkdir -p "${DEST}"
cd "${DEST}"

# Each line is: file name to save, path under BASE, expected SHA-256.
FILES="
test_1.fastq.gz      illumina/fastq/test_1.fastq.gz               bae22d1ab233d9a746d7f6413dbc99f3c4a24b278eba97286940b3460f4dac97
test_2.fastq.gz      illumina/fastq/test_2.fastq.gz               d89ff7b7009e29c31f7722646dfec7fe6dd1ac90c2a82e631e59685065c9dddf
genome.fasta         genome/chr21/sequence/genome.fasta           634829fe7eba3074f481818a448f7e504e19bdcb992d3388aad4de034739e0b2
genome.fasta.fai     genome/chr21/sequence/genome.fasta.fai       2e601331315e6e04fc6c56b6ccce82676cb829b1025f87111d2932605101a420
genome.dict          genome/chr21/sequence/genome.dict            f6368abd435eb3cc59cc6f0ab0cc9e7895e6de8d7d74461de7c84c92bad3a629
chr21_gencode.gtf    genome/chr21/sequence/chr21_gencode.gtf      41372960a6f4d57bd41249f85051e16615ccb5f48dfe50a41aa9082d6f07c0a0
gnomAD.r2.1.1.vcf.gz     genome/chr21/germlineresources/gnomAD.r2.1.1.vcf.gz      2a003b515958a07a3e026a7f32809ac1f144865d24cf8efa2970be2002da9d0b
gnomAD.r2.1.1.vcf.gz.tbi genome/chr21/germlineresources/gnomAD.r2.1.1.vcf.gz.tbi  f08f1dba78efd928f62a1965f06244d5110d51cd81ded56670b0d53ecea02bc1
"

# Download each file and check its checksum.
echo "${FILES}" | while read -r name path sum; do
  [ -z "${name}" ] && continue
  if [ ! -s "${name}" ]; then
    curl --fail --silent --show-error --location --output "${name}" "${BASE}/${path}"
  fi
  echo "${sum}  ${name}" | sha256sum --check --quiet -
  echo "ok  ${name}"
done

# The test-datasets repository has no capture BED that matches these reads.
# Build a teaching target file from the pinned annotation instead:
# the coding exons (CDS records) on chr21, merged, with the gene name in column 4.
# GENCODE CDS records stop before the stop codon, and canonical splice sites are
# intronic, so neither is inside targets.bed.
awk -F'\t' -v OFS='\t' '$3 == "CDS" {
  match($0, /gene_name "[^"]+"/)
  print $1, $4 - 1, $5, substr($0, RSTART + 11, RLENGTH - 12)
}' chr21_gencode.gtf \
  | sort -k1,1 -k2,2n \
  | bedtools merge -i - -c 4 -o distinct > targets.bed

# Gene BED for the limitations table in step 9: one line per coding gene, that is
# a gene record of GENCODE gene_type protein_coding, IG_*_gene or TR_*_gene.
# Non-coding genes (antisense RNAs, lncRNAs, pseudogenes) are left out: they overlap
# coding exons and would otherwise label a coding gap with a non-coding gene name.
awk -F'\t' -v OFS='\t' '$3 == "gene" &&
  /gene_type "(protein_coding|IG_._gene|TR_._gene)"/ {
  match($0, /gene_name "[^"]+"/)
  print $1, $4 - 1, $5, substr($0, RSTART + 11, RLENGTH - 12)
}' chr21_gencode.gtf \
  | sort -k1,1 -k2,2n > genes.bed

echo "targets.bed: $(wc -l < targets.bed) intervals, $(awk '{s += $3 - $2} END {print s}' targets.bed) bases"
echo "genes.bed:   $(wc -l < genes.bed) coding genes"
