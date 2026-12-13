# Exome from scratch

A germline exome pipeline in nine short scripts, from FASTQ to a limitations table. Each script runs one stage, prints the numbers to check, and has been run on public test data with pinned tool versions. Where a planted fault got past a check, the script header and `VERIFICATION.md` say so.

No patient data. Not for clinical use. Educational.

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
bash tests/run_plants.sh                   # planted faults: the checks of steps 3, 7 and 9 must stop their scripts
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

Step 3 passes `-K 100000000` to `bwa-mem2 mem` (`BATCH_BASES`), which fixes the number of input bases read per batch. That does not make two runs give the same file in general. What was observed on the verification machine with bwa-mem2 2.2.1:

- **One batch.** The trimmed test reads hold 53,367,550 bases, so with `-K 100000000` they fit in one batch. Every one-batch run on record gave identical alignment records: 25 test runs (one thread or two, idle machine or busy) and the three full runs behind `expected/`.
- **More than one batch.** The records differed from run to run when the machine was busy, with `-K` or without. With both cores kept busy and one thread, `-K 10000000` (6 batches) gave 2 record sets in 4 runs and no `-K` (6 batches) gave 4 in 4; `-K 20000000` (3 batches) gave 1 in 4. On an idle machine each of those three settings gave one record set in 4 runs.
- **Downstream.** In the runs that differed, the duplicate count of step 4 read 143 or 144 pairs where the others read 142 (0.000536 or 0.00054 against 0.000532). The numbers of steps 5 and 6 did not move.

A real exome is many batches, so do not expect two runs to give identical BAM files. Compare the numbers of the later steps within a tolerance you set beforehand. The default is one thread (`ALIGN_THREADS=1`); more than 2 threads, other machines and the cause of the variation were not tested. Details: `VERIFICATION.md`, "Second review of parts 3 to 9".

Scripts 3, 7 and 9 stop with exit code 1 and a line starting `CHECK failed` when their check fails. The other scripts print their numbers and leave the judgement to you.

## The nine steps

"Run here" means the script was run on the test data on 13 December 2026 and exited with code 0. The exact commands, exit codes and version strings are in `VERIFICATION.md` and `expected/`.

| Step | Script | Tool and pinned version | Run here | Number to check | Observed on the test data |
|---|---|---|---|---|---|
| 1 Check inputs | `scripts/01_check_inputs.sh` | zcat, wc, comm (GNU coreutils 9.4) | yes | Reads in R1 equal reads in R2. No BED chromosome name missing from the `.fai` | 266,736 and 266,736. 0 missing |
| 2 Read QC | `scripts/02_fastp_qc.sh` | fastp 1.0.1, jq 1.7 | yes | `q30_rate` after filtering, a fraction. 0.85 or more is a common line, from Illumina's specifications for 2 x 100 and 2 x 150 runs (lower for the longest reads) | 0 (see the note on the test reads) |
| 3 Align | `scripts/03_align.sh` | bwa-mem2 2.2.1 (1 thread, `-K 100000000`), samtools 1.23.1 | yes | Percentage on the `primary mapped` line, read against your laboratory's past runs (no published pass mark is quoted). Contig names and lengths of the BAM header equal the reference index | 100.00% (533,472 of 533,472). 1 contig compared, equal |
| 4 Mark duplicates | `scripts/04_mark_duplicates.sh` | GATK 4.6.2.0 MarkDuplicates (Picard 3.4.0) | yes | For every library: `PERCENT_DUPLICATION`, a fraction, with `ESTIMATED_LIBRARY_SIZE` beside it. Under about 0.10 to 0.20 is a working convention with no single published source; laboratories set their own | One library: 0.000532, estimated library size 250,432,536 |
| 5 Coverage | `scripts/05_coverage.sh` | mosdepth 0.3.11, without `--fast-mode` | yes | The named list of targets under 95% at 20x, beside the fraction of target bases at 20x or more. 95% of target bases at 20x is a working convention with no single published source; laboratories set their own | 40 of 338 targets under 95% at 20x. 0.9639. Mean target depth 58.68x |
| 6 Call variants | `scripts/06_call_variants.sh` | GATK 4.6.2.0 HaplotypeCaller and GenotypeGVCFs, bcftools 1.23.1 | yes | Ti/Tv of the SNVs. GATK's documentation gives 3.0 to 3.3 as the expected range for a human exome and says the value moves with the flanking sequence; the 100-base padding used here takes in such flanks. An expected range, not a pass mark | 0.00 from 7 SNVs (see the note on the test reads) |
| 6 Benchmark | comment in `scripts/06_call_variants.sh` | hap.py | no, not yet run | Precision and recall against a truth set | none. The test sample has no truth set |
| 7 Annotate | `scripts/07_annotate_vep.sh` | Ensembl VEP 115.2 | gtf mode: yes. cache mode: no, not yet run | Variant lines in the input equal output lines with a CSQ annotation | 7 in, 7 out with CSQ |
| 8 Filter | `scripts/08_filter_variants.sh` | bcftools 1.23.1 with the split-vep plugin | yes, on the gtf-mode output of step 7 | The count at every step: sites in, found in the frequency file, with a HIGH or MODERATE transcript, and of those below 0.01 and frequency unknown. No number to expect is given | 7 in, 0 found in the frequency file, 4 HIGH or MODERATE: 0 below 0.01, 4 frequency unknown. 2 low-impact splice entries listed for review |
| 8 Test | `tests/run_fixture.sh` | bcftools 1.23.1 with the split-vep plugin | yes | The review's NRIP1 test record passes the impact test and is reported as frequency unknown | 1 of 1, frequency unknown |
| 9 Limitations table | `scripts/09_limitations_table.sh` | bedtools 2.31.1 | yes | The set of targets under the coverage threshold equals the set of targets in the table, by coordinates | 40 targets, 40 distinct targets in the table, 0 missing. 40 target and gene rows, 20 gene names |
| 3, 7, 9 Planted faults | `tests/run_plants.sh` | the tools of those steps | yes | Each planted fault stops its script with `CHECK failed`; each control runs clean | 3 of 3 plants stopped, 4 of 4 controls clean |

### What each check was shown to catch, and what got past it

Every line below was planted and measured on the verification machine; the commands and outputs are in `VERIFICATION.md`, "Review of parts 3 to 9". The planted reads and files are simulated faults built from the test data.

| Step | Fault planted | What the check printed | Caught |
|---|---|---|---|
| 3 | 10% random-sequence read pairs added | `primary mapped` 90.91% | yes |
| 3 | 0.5% random-sequence read pairs added | `primary mapped` 99.50% | no, unless your own line is tighter than that |
| 3 | The same reads aligned to GRCh37 chr21, and that BAM then used with the GRCh38 reference | `primary mapped` 100.00%, the identical line | not by the mapping rate. The contig check stopped: 48,129,895 against 46,709,983 bases |
| 3 | The whole folder on GRCh37: reads aligned to GRCh37 chr21 and the contig check run against that same reference | `primary mapped` 100.00%; the contig check printed nothing (`chr21 48129895` on both sides) | no. The check compares the BAM header with whichever reference index it is given. Know the build from the reference's source and checksum. With the GRCh38 targets, step 5 then showed 338 of 338 targets under threshold |
| 3 | 10% read pairs from another human chromosome (40 kb of chr22) added | `primary mapped` 93.35%: 15,662 of the 53,346 planted reads mapped | partly; reads from another human sample would map |
| 3 | A target file on another build | nothing: a BED has no lengths | no. It shows in step 5: 338 of 338 targets under threshold |
| 4 | 80,000 read pairs sequenced twice, one library | 0.223349 | yes |
| 4 | A thin library of 20,000 fragments, 2,000 read pairs | 0.047, estimated library size 20,604 | not by the fraction; the library size shows it |
| 4 | The same thin library, 60,000 read pairs | 0.6729, estimated library size 20,784 | yes |
| 4 | 80,000 pairs repeated under a second library name | 0.000532 and 0.0005, one line per library | no |
| 5 | A target file that names the chromosome `21` where the BAM has `chr21` | one mosdepth warning, then 0 targets under threshold and a fraction of `-nan` | no. The 0 alone reads as a perfect result; step 1 checks the names |
| 5 | mosdepth run with `--fast-mode` | 33 targets under threshold, where the default counts 40 | the 7 extra targets pass only when overlapping mates are counted twice |
| 7 | One variant on a sequence that the annotation does not have | 8 lines in, 7 out with CSQ | yes, the script stops |
| 7 | Only the first 2,000 lines of the GTF | 7 in, 7 out with CSQ | no. Sites with a missense transcript fell from 4 to 2 |
| 7 | One record whose REF allele disagrees with the reference | 8 in, 8 out with CSQ; the record came out as a missense variant, with no warning | no |
| 8 | Frequency file cut off at 25 Mb, on 3,287 gnomAD sites | found in the frequency file: 1,376 of 3,287 (3,287 with the whole file) | yes, in that count. No error is raised |
| 8 | Frequency file with positions shifted by 1,000, same sites | found in the frequency file: 32 of 3,287 | yes, in that count. No error is raised |
| 8 | Either broken frequency file, on the 7 test variants | found in the frequency file: 0, as with the right file | no. None of the 7 has an exact allele match in the test frequency file (gnomAD r2.1.1, lifted over to GRCh38) |
| 9 | A gap outside every gene plus a target in two genes, join without `-loj` | 41 targets, 41 rows; the set comparison lists the missing gap | yes, the script stops. Counting rows alone would pass |
| 9 | A `genes.bed` that names the chromosome `21` (page block) | 40 rows, every gene `.`; the comparison printed nothing | no. The comparison holds the table against the list it was built from |
| 9 | The list of low-coverage targets cut to 33 (page block) | 33 rows; the comparison printed nothing; both counts 33 | no, for the same reason |

What no script here checks: bases under 20x inside targets that pass the 95% rule (88 bases in 21 targets on the test data; step 5 prints the count), anything outside `targets.bed`, and the wording of a report. Steps 6 to 8 apply no variant quality filter: two of the 7 calls rest on depths of 2 and 4 and still reach the review lists.

### Two numbers that the test data cannot show

The test reads appear to be simulated (see "Test data"), and two checks do not behave as they would on a real exome.

- Step 2. Every base quality in the test FASTQ files is below Q30, so `q30_rate` is exactly 0. The command and the JSON key are correct. The value says nothing about how a real library would score.
- Step 6. The test sample carries only 7 SNVs inside the padded targets, and all 7 are transversions, so Ti/Tv is 0.00. Seven variants are far too few for the ratio to mean anything.

Both commands still need a run on a real public exome before their expected values are quoted anywhere. That run is not yet done.

### What step 7 and step 8 do and do not cover

VEP normally reads a local cache downloaded from Ensembl. That download host was not reachable from the verification machine, so the cache-mode route is not yet run and its command is not in this repository: it will be added once it has run on the test data. `scripts/07_annotate_vep.sh` stops with a message if `VEP_MODE` is anything other than `gtf`. The gtf mode was run instead: it takes transcripts from the pinned GENCODE GTF and allele frequencies from the public gnomAD subset. It gives consequence, impact and gene symbol. It does not give MANE Select flags, so step 8 was run with every transcript tested (`TRANSCRIPTS=all`, the only value the script accepts), not the MANE rule: a site passes the impact test when any transcript is HIGH or MODERATE. Such a site goes to `results/<sample>.rare_protein_altering.vcf.gz` when its frequency is below 0.01, and to `results/<sample>.frequency_unknown.vcf.gz` when the frequency file does not have it. A variant with no frequency is never counted as rare.

Step 7 copies one frequency, the overall gnomAD `AF`, and the records of the test gnomAD file carry only `AC` and `AF`. On a full gnomAD file, use the highest frequency across continental population groups, not only the global figure (Gudmundsson et al. 2022, Hum Mutat 43:1012-1030, doi:10.1002/humu.24309; Ghosh et al. 2018, Hum Mutat 39:1525-1530, doi:10.1002/humu.23642). That was not run here.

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
tests/run_plants.sh    planted faults for the checks of steps 3, 7 and 9
envs/environment.yml   conda pins for a learner's machine (not yet tested)
data/get_test_data.sh  downloads the test data by pinned URL
expected/              key output of every step that was run, and VERSIONS.txt
```

## Notes for other systems

- The scripts were run under bash 5.2 with mawk 1.3.4 and GNU coreutils. They are not yet run on macOS. There, `zcat` expects `.Z` files, so use `gzip -cd` in its place, and use `shasum -a 256` in place of `sha256sum`.
- GATK 4.6.2.0's README says "Java 17 is needed to run or build GATK". It was run here under OpenJDK 21.0.13.1 and completed without error; that is what was used, not a requirement. The conda package installs its own Java.

## Licence note

- Licence: to be decided by the owner before publication.
- The test data comes from nf-core/test-datasets, which is distributed under the MIT License (copyright 2018 nf-core). The licence text is the `LICENSE` file at the pinned commit. This repository does not redistribute the data. It downloads it by URL.
- The upstream files are subsets of GRCh38, GENCODE and gnomAD r2.1.1. Each has its own terms. Check them before redistributing the files yourself.
- Each tool is used under its own licence.
