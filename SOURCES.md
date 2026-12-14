# Sources

Sources for the numbers in the posts and slides that go with this repository. Thresholds marked "convention" have no single published source; laboratories set their own.

## The exome pipeline in ten slides

- Q30 on at least 85% of bases: Illumina's NovaSeq specifications for 2 x 100 and 2 x 150 runs, NovaSeq 6000 (v1.5 reagents) and NovaSeq X, measured on a PhiX control library (75% for the longest read lengths; other instruments differ).
  https://www.illumina.com/systems/sequencing-platforms/novaseq/specifications.html
  https://emea.illumina.com/systems/sequencing-platforms/novaseq-x-plus/specifications.html
- Q30 as 1 error in 1,000: https://www.illumina.com/science/technology/next-generation-sequencing/plan-experiments/quality-scores.html
- chr21 lengths: NCBI, GRCh38.p14 https://www.ncbi.nlm.nih.gov/nuccore/NC_000021.9 and GRCh37.p13 https://www.ncbi.nlm.nih.gov/nuccore/NC_000021.8
- Ti/Tv 3.0 to 3.3 for an exome, 2.0 to 2.1 for a genome, and about 41,000 variants per exome: GATK, https://gatk.broadinstitute.org/hc/en-us/articles/360035531572 . This is GATK's expected range, not a pass mark.
- Protein-altering variants per person: 1000 Genomes Project 2015, https://doi.org/10.1038/nature15393
- About 200 to 500 variants left after removing those in public databases (2011): Stitziel et al. 2011, https://pmc.ncbi.nlm.nih.gov/articles/PMC3308043
- Candidates per inheritance model in trio exomes: Pedersen et al. 2021, https://doi.org/10.1038/s41525-021-00227-3
- Variant classification: Richards et al. 2015 (ACMG/AMP), https://doi.org/10.1038/gim.2015.30
- Which frequency to read (slide 8): the highest among the continental population groups, not only the global figure: Gudmundsson et al. 2022, https://doi.org/10.1002/humu.24309 . Founder populations are handled apart: Ghosh et al. 2018, https://doi.org/10.1002/humu.23642
- The duplication and coverage thresholds are working conventions.

## Why a genome is read as millions of short pieces

- Genome length, about 3.1 billion letters: Ensembl, GRCh38.p14, https://mart.ensembl.org/Homo_sapiens/Info/Annotation
- Read length of about 150 letters: Illumina, https://support.illumina.com/support-content/WGS-on-NovaSeq.html
- 620 million reads is 310 million read pairs at 2 x 150. The sum assumes every read is kept and placed, and counts depth against the 3.1-billion-letter reference.

## Allele balance

- Windows of 20 to 80% and 30 to 70% for heterozygous calls (conventions): Pedersen et al. 2021, https://doi.org/10.1038/s41525-021-00227-3
- Reference bias: Chen et al. 2021, https://pmc.ncbi.nlm.nih.gov/articles/PMC7780692
- Mapping, capture and copy-number causes of skew: Muyas et al. 2019, https://pmc.ncbi.nlm.nih.gov/articles/PMC6587442
- Contamination: Jun et al. 2012, https://pmc.ncbi.nlm.nih.gov/articles/PMC3487130
- Mosaicism: Acuna-Hidalgo et al. 2015, https://pmc.ncbi.nlm.nih.gov/articles/PMC4571017
- The figure is simulated (seeded binomial sampling: 400 heterozygous calls with 40 reads each, plus one added call at 15%).

## Spot the artefact 1: strand bias

- FS above 60 and SOR above 3 as generic hard-filter lines for SNVs: GATK, "Hard-filtering germline short variants", https://gatk.broadinstitute.org/hc/en-us/articles/360035890471-Hard-filtering-germline-short-variants . GATK calls these generic starting points and advises tuning them to the data.
- The picture is a drawn example, not data. For its counts (variant on 10 forward and 0 reverse reads; reference on 0 forward and 10 reverse reads): Fisher's exact test, two-sided, p = 1.0825e-5, so FS = 49.66; SOR, with GATK's pseudocount of 1 per cell, = 4.796.
