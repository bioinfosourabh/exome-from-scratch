# Exome from scratch

A germline exome pipeline in nine short scripts, from FASTQ to a limitations table. Each script runs one stage, prints one number to check, and has been run on public test data with pinned tool versions.

No patient data. Not validated for clinical use. Educational.

This is teaching material. It runs on public test data whose reads appear to be simulated (see "Test data"), and nothing here is clinical advice.

## What you need

- Linux (the scripts were run on Ubuntu 24.04 with 2 CPU cores and 7 GB of memory).
- The tools at the versions in `expected/VERSIONS.txt`: fastp 1.0.1, jq 1.7, bwa-mem2 2.2.1, samtools, bcftools and htslib 1.23.1, GATK 4.6.2.0 (with Java), mosdepth 0.3.11, bedtools 2.31.1 and Ensembl VEP 115.2.
- About 135 MB of downloads for the test data, and about one minute of compute.

## Quick start

### Tested route: the pinned tools on your PATH

This is the route that was run and verified (`VERIFICATION.md`). Put the tools listed above on your PATH at those versions. How they were obtained for the verification run is recorded in `VERIFICATION.md`, under "How the tools were obtained". Then, from the repository root:

```bash
bash data/get_test_data.sh                 # downloads into data/ and checks SHA-256 sums

bash scripts/01_check_inputs.sh
bash scripts/02_fastp_qc.sh
bash scripts/03_align.sh
bash scripts/04_mark_duplicates.sh
bash scripts/05_coverage.sh
bash scripts/06_call_variants.sh
bash scripts/07_annotate_vep.sh
bash scripts/08_filter_variants.sh
bash scripts/09_limitations_table.sh

bash tests/run_fixture.sh                  # step 8 must keep a missense site that also has a LOW-impact splice transcript
```

Compare what each script prints with the files in `expected/`.

### Not yet tested: a conda environment

`envs/environment.yml` pins the same versions, but it has not been solved or installed: the conda channels were not reachable from the verification machine, and whether every pin exists on bioconda and conda-forge for your platform was not checked. If you try it, report what happens rather than loosening a pin silently.

```bash
# not yet tested
conda env create -f envs/environment.yml
conda activate exome-from-scratch
```

### Running the scripts

Run the scripts from the repository root. Inputs are read from `data/` and outputs are written to `results/`. Every variable sits at the top of its script and can be overridden from the environment, for example `SAMPLE=mysample THREADS=8 bash scripts/02_fastp_qc.sh`.

Step 3 aligns with one bwa-mem2 thread by default (`ALIGN_THREADS=1`), because 2-thread runs of bwa-mem2 2.2.1 were not reproducible on the verification machine and the expected values were produced with 1 thread. For speed on your own data, `ALIGN_THREADS=8 bash scripts/03_align.sh` works, but reads with low mapping quality may then be placed differently from run to run.

## The nine steps

"Run here" means the script was run on the test data on 13 December 2026 and exited with code 0. The exact commands, exit codes and version strings are in `VERIFICATION.md` and `expected/`.

| Step | Script | Tool and pinned version | Run here | Number to check | Observed on the test data |
|---|---|---|---|---|---|
| 1 Check inputs | `scripts/01_check_inputs.sh` | zcat, wc, comm (GNU coreutils 9.4) | yes | Reads in R1 equal reads in R2. No BED chromosome name missing from the `.fai` | 266,736 and 266,736. 0 missing |
| 2 Read QC | `scripts/02_fastp_qc.sh` | fastp 1.0.1, jq 1.7 | yes | `q30_rate` after filtering, a fraction. 0.85 or more is a common line, from Illumina's specifications for 2 x 100 and 2 x 150 runs (lower for the longest reads) | 0 (see the note on the test reads) |
| 3 Align | `scripts/03_align.sh` | bwa-mem2 2.2.1 (1 thread), samtools 1.23.1 | yes | Percentage on the `primary mapped` line. More than 99% is a common convention | 100.00% (533,472 of 533,472) |
| 4 Mark duplicates | `scripts/04_mark_duplicates.sh` | GATK 4.6.2.0 MarkDuplicates (Picard 3.4.0) | yes | `PERCENT_DUPLICATION`, a fraction. Under about 0.10 to 0.20 is a convention | 0.000532 |
| 5 Coverage | `scripts/05_coverage.sh` | mosdepth 0.3.11 | yes | Fraction of target bases at 20x or more. 0.95 or more is a common laboratory target | 0.9669. 33 of 338 targets under 95% at 20x |
| 6 Call variants | `scripts/06_call_variants.sh` | GATK 4.6.2.0 HaplotypeCaller and GenotypeGVCFs, bcftools 1.23.1 | yes | Ti/Tv of the SNVs. Near 3.0 to 3.3 is a common convention for the coding targets of a real exome; the 100-base padding used here lowers it | 0.00 from 7 SNVs (see the note on the test reads) |
| 6 Benchmark | comment in `scripts/06_call_variants.sh` | hap.py | no, not yet run | Precision and recall against a truth set | none. The test sample has no truth set |
| 7 Annotate | `scripts/07_annotate_vep.sh` | Ensembl VEP 115.2 | gtf mode: yes. cache mode: no, not yet run | Every variant line has a CSQ annotation | 7 of 7 |
| 8 Filter | `scripts/08_filter_variants.sh` | bcftools 1.23.1 with the split-vep plugin | yes, on the gtf-mode output of step 7 | Count of sites before and after. Tens of rare, protein-altering survivors for a real exome, not thousands | 7 before, 4 after. 2 low-impact splice variants listed for review |
| 8 Test | `tests/run_fixture.sh` | bcftools 1.23.1 with the split-vep plugin | yes | The review's NRIP1 test record is kept | kept, 1 of 1 |
| 9 Limitations table | `scripts/09_limitations_table.sh` | bedtools 2.31.1 | yes | Count of targets under the coverage threshold, each one named | 33 targets, 33 target and gene rows |

### Two numbers that the test data cannot show

The test reads appear to be simulated (see "Test data"), and two checks do not behave as they would on a real exome.

- Step 2. Every base quality in the test FASTQ files is below Q30, so `q30_rate` is exactly 0. The command and the JSON key are correct. The value says nothing about how a real library would score.
- Step 6. The test sample carries only 7 SNVs inside the padded targets, and all 7 are transversions, so Ti/Tv is 0.00. Seven variants are far too few for the ratio to mean anything.

Both commands still need a run on a real public exome before their expected values are quoted anywhere. That run is not yet done.

### What step 7 and step 8 do and do not cover

VEP normally reads a local cache downloaded from Ensembl. That download host was not reachable from the verification machine, so the cache-mode route is not yet run and its command is not in this repository: it will be added once it has run on the test data. `scripts/07_annotate_vep.sh` stops with a message if `VEP_MODE` is anything other than `gtf`. The gtf mode was run instead: it takes transcripts from the pinned GENCODE GTF and allele frequencies from the public gnomAD subset. It gives consequence, impact and gene symbol. It does not give MANE Select flags, so step 8 was run with every transcript tested (`TRANSCRIPTS=all`, the only value the script accepts), not the MANE rule: a site is kept when any transcript is HIGH or MODERATE impact and its frequency is below 0.01 or missing.

Step 8 does not use split-vep's "worst transcript" rule. That rule ranks consequences on split-vep's own severity scale, which does not list `splice_polypyrimidine_tract_variant`, and so can judge a missense site on a LOW-impact splice transcript and drop it. `tests/run_fixture.sh` checks this case.

## Test data

Source: the `modules` branch of [nf-core/test-datasets](https://github.com/nf-core/test-datasets), pinned to commit `5c30c7272b4e3483236e6d5ab3afeb2d457ed0b0` (10 December 2026). `data/get_test_data.sh` downloads each file by its pinned URL and checks its SHA-256 sum.

| File | Path under `data/genomics/homo_sapiens/` | What it is |
|---|---|---|
| `test_1.fastq.gz`, `test_2.fastq.gz` | `illumina/fastq/` | Paired-end reads, 266,736 pairs, about 100 bases long (90 to 108). Described upstream only as "reads corresponding to normal sample". They appear to be simulated: the number in each read name is the read's offset within a 1-Mb block of chr21, base qualities take only seven values (none reaches Q30), 100% of reads map in proper pairs, and the 7 variants called are all transversions absent from gnomAD |
| `genome.fasta`, `genome.fasta.fai`, `genome.dict` | `genome/chr21/sequence/` | GRCh38 chromosome 21, named `chr21`, 46,709,983 bases |
| `chr21_gencode.gtf` | `genome/chr21/sequence/` | A subset of GENCODE gene annotation for chr21 (272 genes, chr21:9,975,017 to 29,748,175). The file does not state its GENCODE release |
| `gnomAD.r2.1.1.vcf.gz` and index | `genome/chr21/germlineresources/` | gnomAD r2.1.1 sites on chr21 with GRCh38 coordinates, 2,913,424 records |

Two files are derived locally by `data/get_test_data.sh`, because the upstream repository has no capture BED that matches these reads:

- `targets.bed`: the coding exons (CDS records) in `chr21_gencode.gtf`, merged, with the gene name in column 4. 338 intervals, 54,577 bases, 31 genes. This is a teaching target file, not a vendor capture design. It covers coding bases only: stop codons and splice sites fall outside it, so the coverage table (step 5) and the limitations table (step 9) do not report them. Laboratory target files usually add a margin around each exon.
- `genes.bed`: one line per coding gene in the same GTF (GENCODE `gene_type` `protein_coding`, `IG_*_gene` or `TR_*_gene`). 31 genes.

Their SHA-256 sums are in `expected/derived_files.sha256`.

## Repository layout

```
README.md              this file
VERIFICATION.md        what was run, with exit codes and observed values
scripts/               one script per step, 01 to 09
tests/run_fixture.sh   test for step 8, on the record in tests/fixtures/
envs/environment.yml   conda pins for a learner's machine (not yet tested)
data/get_test_data.sh  downloads the test data by pinned URL
expected/              key output of every step that was run, and VERSIONS.txt
```

## Notes for other systems

- The scripts were run under bash 5.2 with mawk 1.3.4 and GNU coreutils. They are not yet run on macOS. There, `zcat` expects `.Z` files, so use `gzip -cd` in its place, and use `shasum -a 256` in place of `sha256sum`.
- GATK 4.6.2.0 documents Java 17. It was run here under OpenJDK 21.0.13 and completed without error. The conda package installs its own Java.

## Licence

- The scripts and documentation in this repository are released under the MIT License (see `LICENSE`).
- The test data comes from nf-core/test-datasets, which is distributed under the MIT License (copyright 2018 nf-core). The licence text is the `LICENSE` file at the pinned commit. This repository does not redistribute the data. It downloads it by URL.
- The upstream files are subsets of GRCh38, GENCODE and gnomAD r2.1.1. Each has its own terms. Check them before redistributing the files yourself.
- Each tool is used under its own licence.
