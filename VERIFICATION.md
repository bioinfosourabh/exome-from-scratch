# Verification

What was run, on what, and what came out. Anything not run says so, with the reason.

- Date: 13 December 2026.
- Machine: Linux x86_64 (Ubuntu 24.04.5 LTS), 2 CPU cores, 7 GB memory, no GPU. Shell locale POSIX (`LC_ALL=C` was also set).
- Tools: the builds listed under "How the tools were obtained", put first on PATH. Version strings: `expected/VERSIONS.txt`. The conda environment in `envs/` was not used (see "Not yet run").
- Data: public test files from nf-core/test-datasets at commit `5c30c7272b4e3483236e6d5ab3afeb2d457ed0b0`, downloaded by `data/get_test_data.sh` (exit code 0, all eight SHA-256 sums matched).
- Runs: after the changes recorded in corrections 10 to 13, `data/get_test_data.sh`, all nine scripts and `tests/run_fixture.sh` were run three times, each time from an empty folder with a fresh download. Every run exited 0. The key outputs (BAM records, duplicate metrics, thresholds, variant records, annotation records, filter survivors and limitations table) were identical in all three runs, and identical to those of the commands on the code page run on the same machine.
- Key outputs: the other files in `expected/`, regenerated from the last of those runs.

## Corrections and differences found while running

Read these before quoting any command or expected value.

1. `zcat file.fastq.gz | head` fails inside a script that uses `set -o pipefail`. `head` closes the pipe, `zcat` is killed by SIGPIPE, and the pipeline exits with code 141, which stops the script. In an interactive shell without `pipefail` the same line works and exits 0. `scripts/01_check_inputs.sh` uses `head -n 8 <(zcat ...)` instead. Both behaviours were reproduced here.
2. fastp `q30_rate` is a fraction, not a percentage. Compare it with 0.85, not 85. The JSON key `.summary.after_filtering.q30_rate` is correct for fastp 1.0.1. The 0.85 line comes from Illumina's instrument specifications: at least 85% of bases above Q30 for 2 x 100 and 2 x 150 runs on NovaSeq 6000 (v1.5 reagents) and NovaSeq X, averaged over the run. The same specifications give 75% for 2 x 250 and 2 x 300 runs, so the read length matters. Many labs borrow the line as an acceptance criterion; a lab's own past runs are the better reference.
3. On this test data `q30_rate` is exactly 0: no base quality reaches Q30 (`q30_bases` is 0, `q20_rate` is 0.0722). The command is right; the value is an artefact of the test data. The reads appear to be simulated. Upstream describes them only as "reads corresponding to normal sample", but the data point that way: the number in each read name is the read's offset within a 1-Mb block of chr21, base qualities take only seven values (Q9 to Q26), 100% of reads map in proper pairs, and all 7 called SNVs are transversions, none of them in gnomAD. That is evidence, not documentation.
4. Picard `PERCENT_DUPLICATION` is also a fraction despite its name. The observed 0.000532 means 0.05%.
5. mosdepth column positions are as expected. The thresholds file has the columns `#chrom start end region 10X 20X 30X`, so column 6 is the base count at 20x and `zcat sample.thresholds.bed.gz | awk 'NR>1 && $6/($3-$2) < 0.95'` is correct as written. This holds for a 3-column BED too: mosdepth 0.3.11 then writes `unknown` in column 4 and the 20X count stays in column 6. Both cases were run and both listed the same 33 targets.
6. Ti/Tv on this test data is 0.00, from 7 SNVs that are all transversions. The test sample, whose reads appear to be simulated (correction 3), has almost no variants in the targets. `bcftools stats` and the TSTV column (column 5) are correct; the value cannot illustrate the check. Near 3.0 to 3.3 is a common convention for the coding targets of an exome (GATK, "Evaluating the quality of a germline short variant callset"). The 100-base interval padding used in step 6 lowers it, as GATK notes. A real public exome is needed to show the ratio, and that run is not yet done.
7. VEP in VCF mode declares `INFO/gnomAD_AF` in the header as a string when `--custom` is used. `bcftools +split-vep -c gnomAD_AF:Float -i 'gnomAD_AF<0.01'` then stops with "cannot use arithmetic operators to compare strings and numbers". `scripts/08_filter_variants.sh` adds the prefix `vep_` with `-p vep_`, which fixes it.
8. `-s worst:missense+` uses split-vep's own severity scale, which does not list `splice_polypyrimidine_tract_variant` and so ranks it as most severe. Two LOW-impact records (`splice_polypyrimidine_tract_variant&intron_variant` in USP25 and BACH1) passed for that reason. This is the documented scale meeting a consequence it does not list, not a misbehaving filter. Step 8 filters on `IMPACT` explicitly (HIGH or MODERATE), tests every transcript (`-s all`, correction 11), and lists every transcript above MODIFIER so the LOW-impact splice variants stay visible.
9. The upstream repository has no capture BED matching the test reads. `targets.bed` is derived from the CDS records of the pinned GENCODE GTF (see README). The file `annotated.bed` in the same upstream folder was tried first and rejected: mean depth over its 14 intervals was 14.87x, every interval was under 95% at 20x, and no gene in the GTF overlaps it.
10. bwa-mem2 2.2.1 with 2 threads was not deterministic on this machine. Reads that map equally well to several places (mapping quality 0) were placed differently between runs, and `PERCENT_DUPLICATION` in step 4 came out 0.00054 (144 duplicate pairs) in 2 of 9 runs against 0.000532 (142 pairs) in the other 7. With 1 thread, every run gave identical BAM records and 0.000532. `scripts/03_align.sh` therefore has `ALIGN_THREADS=1` for `bwa-mem2 mem` (override it for speed and accept small differences), and keeps `THREADS=2` for `samtools sort`, whose output does not depend on it. The values in `expected/` were produced with 1 bwa-mem2 thread. Steps 3 to 6 gave the same numbers as the earlier 2-thread run in `expected/` (flagstat, 0.000532, thresholds, variant records), but 15 of the 533,472 alignment records differ from that run's BAM, mostly reads with low mapping quality.
11. The earlier step 8 used `-s worst` and could drop a real missense variant. `-s worst` judges a site on the one transcript that ranks worst on split-vep's severity scale, and that scale ranks `splice_polypyrimidine_tract_variant` (LOW in VEP) above `missense_variant` (correction 8). The independent review built a test record: the NRIP1 missense site of this run with one extra BACH1 `splice_polypyrimidine_tract_variant&intron_variant` CSQ entry. The `-s worst` filter kept 0 of 1; `-s all` keeps 1 of 1. The record is `tests/fixtures/review_nrip1_extra_splice_csq.vcf.gz`, and `tests/run_fixture.sh` runs step 8 on it and fails unless the site is kept. On the 7 test variants both rules keep the same 4 survivors. `TRANSCRIPTS=mane` is a valid alternative once the annotation carries MANE_SELECT (bcftools 1.23.1 defines `mane` as `MANE_SELECT!=""`); it was not run.
12. `genes.bed` now holds coding genes only (GENCODE `gene_type` `protein_coding`, `IG_*_gene` or `TR_*_gene`): 31 genes, against 272 gene records before. With every gene record, step 9 labelled coding gaps with overlapping non-coding genes: CYYR1 targets as `CYYR1-AS1` (4 rows) and `AP001596.1`, and an APP target as `AP001439.1`. The table went from 39 rows to 33, one per target, and from 19 gene names to 16. The new SHA-256 is in `expected/derived_files.sha256`; `targets.bed` is unchanged.
13. `targets.bed` covers coding bases only. GENCODE CDS records stop before the stop codon (the review found 35 of 38 stop codons in the GTF outside `targets.bed`), and canonical splice sites are intronic. Step 6 calls with 100 bases of padding, so variants there are called, but steps 5 and 9 never report their coverage. Laboratory target files usually add a margin around each exon.

14. Commands that have not been run are no longer in the scripts (13 December, after review). The VEP cache-mode command, the MANE transcript option in step 8 and the commented hap.py command were removed; the scripts stop with a message if `VEP_MODE` is not `gtf` or `TRANSCRIPTS` is not `all`. Each will be added back only after it has been run. The full pipeline was re-run from an empty folder afterwards (`_sync/run4`): every step exited 0 and the outputs of steps 6 to 9 and the fixture test were identical to the previous run.

## Results

Every command was run from an empty folder, which then held `data/` as written by `data/get_test_data.sh` and `results/` as written by the scripts, with default variables (`SAMPLE=test`, `THREADS=2`, `ALIGN_THREADS=1`). Times are from the last of the three runs; the other two were within a second.

| Step | Command exactly as run | Tool version | Ran | Exit code | Number to check, observed | Notes |
|---|---|---|---|---|---|---|
| 0 | `bash data/get_test_data.sh data` | curl, sha256sum, bedtools 2.31.1 | yes | 0 | 8 of 8 checksums ok. 338 targets, 54,577 bases. 31 coding genes | 7 s. See correction 12 |
| 1 | `bash scripts/01_check_inputs.sh` | GNU coreutils 9.4, gzip | yes | 0 | R1 266,736 reads, R2 266,736 reads. 0 BED chromosome names missing from the `.fai` | Under 1 s. See correction 1 |
| 2 | `bash scripts/02_fastp_qc.sh` | fastp 1.0.1, jq 1.7 | yes | 0 | `q30_rate` 0 | 2 s. 533,472 of 533,472 reads passed the filter. See corrections 2 and 3 |
| 3 | `bash scripts/03_align.sh` (bwa-mem2 with 1 thread) | bwa-mem2 2.2.1, samtools 1.23.1 | yes | 0 | `primary mapped` 100.00% (533,472 of 533,472), 100.00% properly paired | 36 s including the index build (about 15 s). Read the `primary mapped` line: the `mapped` line also counts secondary and supplementary alignments (both 100.00% here). See correction 10 |
| 4 | `bash scripts/04_mark_duplicates.sh` | GATK 4.6.2.0 (Picard 3.4.0) | yes | 0 | `PERCENT_DUPLICATION` 0.000532 (142 duplicate pairs of 266,736) | 6 s. `gatk MarkDuplicates` was used, not `samtools markdup`. Picard warns that it cannot parse the test read names for optical duplicates, which is harmless here. See corrections 4 and 10 |
| 5 | `bash scripts/05_coverage.sh` | mosdepth 0.3.11 | yes | 0 | 0.9669 of target bases at 20x or more. 33 of 338 targets under 95% at 20x. Mean target depth 63.20x | 1 s. See corrections 5 and 13 |
| 6 | `bash scripts/06_call_variants.sh` | GATK 4.6.2.0, bcftools 1.23.1 | yes | 0 | Ti/Tv 0.00 (0 transitions, 7 transversions). 7 SNVs, 0 indels | 8 s. See correction 6 |
| 6, benchmark | hap.py (comment in the script) | none | no | none | none | Not yet run. The test sample has no truth VCF or confident-region BED, and hap.py was not installed |
| 7, gtf mode | `bash scripts/07_annotate_vep.sh` | Ensembl VEP 115.2, htslib 1.23.1 | yes | 0 | 7 of 7 variant lines carry CSQ | Under 1 s. 20 transcript annotations over the 7 sites (`expected/07_vep_gtf_mode_summary.txt`). None of the 7 variants is in the gnomAD subset |
| 7, cache mode | not in the repository (removed 13 Dec, see correction 14) | Ensembl VEP 115.2 | no | none | none | Not yet run. The cache host `ftp.ensembl.org` was refused by the network policy (HTTP 403). Option names were checked against `Config.pm` in the 115.2 source, the command was not executed |
| 8 | `bash scripts/08_filter_variants.sh` (`-s all`) | bcftools 1.23.1, split-vep plugin | yes | 0 | 7 sites before, 4 after (NRIP1, USP25, MRPL39, ADAMTS5, all missense, MODERATE, not in gnomAD). 2 LOW-impact splice entries listed for review (USP25, BACH1) | Under 1 s. Run on the gtf-mode output with every transcript tested. The MANE rule is not yet run. See corrections 7, 8 and 11 |
| 8, test | `bash tests/run_fixture.sh` | bcftools 1.23.1, split-vep plugin | yes | 0 | Review record chr21:14965206 kept, 1 of 1. PASS | Under 1 s. Prints, for information, that the old `-s worst` rule keeps 0 of 1. See correction 11 |
| 9 | `bash scripts/09_limitations_table.sh` | bedtools 2.31.1 | yes | 0 | 33 targets under threshold, 33 target and gene rows, 16 gene names | Under 1 s. A target that overlaps two coding genes would give two rows; none does here. See correction 12 |

## Commands inside each script, as executed

Taken from `bash -x` traces of the same scripts, so every variable is expanded.

```bash
# Step 0 (derived files only; the downloads are one curl and one sha256sum check per file)
awk -F'\t' -v OFS='\t' '$3 == "CDS" { match($0, /gene_name "[^"]+"/); print $1, $4 - 1, $5, substr($0, RSTART + 11, RLENGTH - 12) }' chr21_gencode.gtf | sort -k1,1 -k2,2n | bedtools merge -i - -c 4 -o distinct > targets.bed
awk -F'\t' -v OFS='\t' '$3 == "gene" && /gene_type "(protein_coding|IG_._gene|TR_._gene)"/ { match($0, /gene_name "[^"]+"/); print $1, $4 - 1, $5, substr($0, RSTART + 11, RLENGTH - 12) }' chr21_gencode.gtf | sort -k1,1 -k2,2n > genes.bed

# Step 1
head -n 8 <(zcat data/test_1.fastq.gz)
n1=$(( $(zcat data/test_1.fastq.gz | wc -l) / 4 ))
n2=$(( $(zcat data/test_2.fastq.gz | wc -l) / 4 ))
comm -23 <(cut -f1 data/targets.bed | sort -u) <(cut -f1 data/genome.fasta.fai | sort -u)

# Step 2
fastp -i data/test_1.fastq.gz -I data/test_2.fastq.gz -o results/test.trimmed_1.fastq.gz -O results/test.trimmed_2.fastq.gz --json results/test.fastp.json --html results/test.fastp.html --thread 2
jq '.summary.after_filtering.q30_rate' results/test.fastp.json

# Step 3
bwa-mem2 index data/genome.fasta
bwa-mem2 mem -t 1 -R '@RG\tID:test\tSM:test\tPL:ILLUMINA\tLB:test_lib1\tPU:test_unit1' data/genome.fasta results/test.trimmed_1.fastq.gz results/test.trimmed_2.fastq.gz | samtools sort -@ 2 -o results/test.sorted.bam -
samtools index results/test.sorted.bam
samtools flagstat results/test.sorted.bam

# Step 4
gatk --java-options -Xmx4g MarkDuplicates -I results/test.sorted.bam -O results/test.markdup.bam -M results/test.markdup.metrics.txt --CREATE_INDEX true

# Step 5
mosdepth --by data/targets.bed --thresholds 10,20,30 --fast-mode results/test results/test.markdup.bam
zcat results/test.thresholds.bed.gz | awk 'NR>1 && $6/($3-$2) < 0.95'
zcat results/test.thresholds.bed.gz | awk 'NR>1 { len += $3 - $2; b20 += $6 } END { printf "fraction of target bases at 20x or more: %.4f\n", b20 / len }'

# Step 6
gatk --java-options -Xmx4g HaplotypeCaller -R data/genome.fasta -I results/test.markdup.bam -O results/test.g.vcf.gz -ERC GVCF -L data/targets.bed --interval-padding 100
gatk --java-options -Xmx4g GenotypeGVCFs -R data/genome.fasta -V results/test.g.vcf.gz -O results/test.vcf.gz -L data/targets.bed --interval-padding 100
bcftools stats results/test.vcf.gz > results/test.bcftools_stats.txt
awk -F'\t' '$1 == "TSTV" { print "Ti/Tv", $5 }' results/test.bcftools_stats.txt

# Step 7, gtf mode
grep -v '^#' data/chr21_gencode.gtf | sort -t$'\t' -k1,1 -k4,4n -k5,5n | bgzip -c > results/chr21_gencode.sorted.gtf.gz
tabix -f -p gff results/chr21_gencode.sorted.gtf.gz
vep --input_file results/test.vcf.gz --output_file results/test.vep.vcf.gz --vcf --compress_output bgzip --force_overwrite --gtf results/chr21_gencode.sorted.gtf.gz --fasta data/genome.fasta --symbol --custom file=data/gnomAD.r2.1.1.vcf.gz,short_name=gnomAD,format=vcf,type=exact,coords=0,fields=AF
tabix -f -p vcf results/test.vep.vcf.gz
bcftools +split-vep -l results/test.vep.vcf.gz

# Step 8
bcftools +split-vep results/test.vep.vcf.gz -p vep_ -s all -c vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_gnomAD_AF:Float -i '(vep_IMPACT="HIGH" || vep_IMPACT="MODERATE") && (vep_gnomAD_AF<0.01 || vep_gnomAD_AF=".")' -Oz -o results/test.rare_protein_altering.vcf.gz
tabix -f -p vcf results/test.rare_protein_altering.vcf.gz
bcftools +split-vep results/test.vep.vcf.gz -p vep_ -s all -d -c vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_gnomAD_AF:Float -i '(vep_IMPACT="HIGH" || vep_IMPACT="MODERATE") && (vep_gnomAD_AF<0.01 || vep_gnomAD_AF=".")' -f '%CHROM\t%POS\t%REF\t%ALT\t%vep_SYMBOL\t%vep_Consequence\t%vep_IMPACT\t%vep_gnomAD_AF\t[%GT]\n'
bcftools +split-vep results/test.vep.vcf.gz -s all -d -f '%POS %SYMBOL %Consequence %IMPACT %gnomAD_AF\n' | awk '$4 != "MODIFIER"' | sort -u

# Step 9
bedtools intersect -loj -a results/test.low_coverage_targets.bed -b data/genes.bed | awk -F'\t' -v OFS='\t' '{ printf "%s\t%s\t%s\t%s\t%d\t%d\t%.2f\n", $1, $2, $3, $11, $3 - $2, $6, $6 / ($3 - $2) }' | sort -u -k1,1 -k2,2n -k4,4

# Step 8 test (tests/run_fixture.sh runs scripts/08_filter_variants.sh with this input)
IN_VCF=tests/fixtures/review_nrip1_extra_splice_csq.vcf.gz OUT_DIR=results/fixture SAMPLE=fixture bash scripts/08_filter_variants.sh
```

## Not yet run

| Item | Reason |
|---|---|
| VEP with the Ensembl cache (`VEP_MODE=cache`), including `--mane` and `--af_gnomade` | `ftp.ensembl.org` refused by the network policy (HTTP 403). One attempt was made and no workaround was tried |
| Step 8 with the MANE transcript rule (`TRANSCRIPTS=mane`, `AF_FIELD=gnomADe_AF`) | Depends on cache-mode annotation |
| hap.py benchmarking | No truth set for the test sample, and the tool was not installed |
| `conda env create -f envs/environment.yml` | Not attempted. The conda channels were stated as blocked on this machine, and whether these exact pins exist on bioconda and conda-forge was not checked. The pins are the versions run from GitHub |
| Step 3 with more than one bwa-mem2 thread as the default | Not reproducible here (correction 10). `ALIGN_THREADS=2` runs, but its alignments of reads with low mapping quality can vary between runs |
| Any run on a real exome | Needed before expected values for `q30_rate` and Ti/Tv are quoted. The test reads appear to be simulated (correction 3) |
| macOS | No machine available |

## Side checks

- The numeric branch of the frequency filter was not exercised by the 7 called variants, because none is in gnomAD. As a separate check, the 3,287 gnomAD records inside `targets.bed` were annotated with the same VEP command and passed through `scripts/08_filter_variants.sh` (`-s all`): 2,186 passed. An independent count with `bcftools +split-vep -s all -d -f` and awk (any HIGH or MODERATE transcript with frequency under 0.01 or missing) gave the same 2,186. Among sites with a HIGH or MODERATE transcript, 2,186 had frequency under 0.01, 64 had 0.01 or more, and 0 were missing. The earlier `-s worst` filter also kept 2,186 of these records.
- The reference alleles of the 1,466,160 gnomAD records between chr21:9,000,000 and 30,000,000 were checked against `genome.fasta` with `bcftools norm -c x`. None mismatched, so the gnomAD file and the reference are on the same build.
- With `set -euo pipefail`, `zcat data/test_1.fastq.gz | head -n 8` exited 141. Without `pipefail` it exited 0.

## How the tools were obtained for this verification

None of this is needed on a learner's machine that already has the tools. It is recorded so the run can be repeated.

| Tool | Source | SHA-256 of the download, or commit |
|---|---|---|
| samtools 1.23.1 | Source tarball, github.com/samtools/samtools releases, built with `--disable-libcurl --without-curses` | `32266198a4bc6a6df395d8526688c9697d9c8e472f888c749fdde2e08ea88dd2` |
| bcftools 1.23.1 | Source tarball, github.com/samtools/bcftools releases, built with `--disable-libcurl` | `01899a46f9420cdc1385d52fcfc84cce2806f9c996b787081a90d7dfc85eafa3` |
| bgzip, tabix 1.23.1 | Built from the htslib copy inside the samtools tarball | as above |
| bwa-mem2 2.2.1 | Release binary `bwa-mem2-2.2.1_x64-linux.tar.bz2`, github.com/bwa-mem2/bwa-mem2 (the avx512bw build was selected at run time) | `b4cfdbce8cc07cdf3f6a920facabc29c976cf77dd53573369508111d6d1c555b` |
| mosdepth 0.3.11 | Release binary, github.com/brentp/mosdepth | `4564b69249f03cb5ccb2bb04a8b4723293c86b9c9183cf40c50711e5003cdef2` |
| GATK 4.6.2.0 | `gatk-4.6.2.0.zip`, github.com/broadinstitute/gatk releases, run under the system OpenJDK 21.0.13 | `32d2f90bf13fcb3a8ac765bb2cb8ec1fc9a6cc447055d0156bd1db2092d4e3e8` |
| bedtools 2.31.1 | Source tarball `bedtools-2.31.1.tar.gz`, github.com/arq5x/bedtools2 releases | `fc7e660c2279b1e008b80aca0165a4a157daf4994d08a533ee925d73ce732b97` |
| fastp 1.0.1 | Git tag `v1.0.1`, github.com/OpenGene/fastp, linked statically against isa-l v2.31.1 and libdeflate v1.23 built from their GitHub tags | commit `723a4293a42f1ca05b93c37db6a157b4235c4dcc` |
| Ensembl VEP 115.2 | Git tag `release/115.2`, github.com/Ensembl/ensembl-vep, with the `release/115` branches of ensembl, ensembl-variation, ensembl-funcgen and ensembl-io. Perl modules (DBI, Bio::DB::HTS, BioPerl, LWP and others) unpacked from Ubuntu 24.04 packages into the work folder, not installed system-wide. `vep` on PATH is a small wrapper that sets `PERL5LIB` to those module folders and runs the `vep` script | commit `2beada0d57ca6234f467b14a6c60280f4a082717` |
| jq 1.7 | Already on the machine | none |

Hosts refused by the network policy during this work: `ftp.ensembl.org` (HTTP 403), `api.github.com` (HTTP 403), and the GitHub source-archive URL for fastp (HTTP 403, a git clone of the same tag was used).
