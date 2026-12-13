# Verification

What was run, on what, and what came out. Anything not run says so, with the reason.

- Date: 13 December 2026. Steps 3 to 9 were changed and everything was run again on 14 December 2026, after an independent review of parts 3 to 9 (see "Review of parts 3 to 9" at the end, and corrections 15 to 22).
- Machine: Linux x86_64 (Ubuntu 24.04.5 LTS), 2 CPU cores, 7 GB memory, no GPU. Shell locale POSIX (`LC_ALL=C` was also set).
- Tools: the builds listed under "How the tools were obtained", put first on PATH. Version strings: `expected/VERSIONS.txt`. The conda environment in `envs/` was not used (see "Not yet run").
- Data: public test files from nf-core/test-datasets at commit `5c30c7272b4e3483236e6d5ab3afeb2d457ed0b0`, downloaded by `data/get_test_data.sh` (exit code 0, all eight SHA-256 sums matched).
- Runs: after the changes recorded in corrections 15 to 22, `data/get_test_data.sh`, all nine scripts, `tests/run_fixture.sh` and `tests/run_plants.sh` were run three times on 14 December, each time from an empty folder with a fresh download. Every run exited 0. Twenty-seven outputs were compared by SHA-256 across the three runs and all were identical: the alignment records before and after duplicate marking, the duplicate metrics rows, flagstat, the thresholds file, the low-coverage list, the mosdepth summary, the GVCF and VCF records, the annotated records, the two filter outputs and their tables, the limitations table, the printed output of every step and the exit codes. The alignment records were also identical to those of the commands on the code page run on the same machine.
- Key outputs: the other files in `expected/`, regenerated from the last of those runs. `expected/VERSIONS.txt` was written on 13 December; the same version strings were confirmed again on 14 December by the code page's test harness.

## Corrections and differences found while running

Read these before quoting any command or expected value.

1. `zcat file.fastq.gz | head` fails inside a script that uses `set -o pipefail`. `head` closes the pipe, `zcat` is killed by SIGPIPE, and the pipeline exits with code 141, which stops the script. In an interactive shell without `pipefail` the same line works and exits 0. `scripts/01_check_inputs.sh` uses `head -n 8 <(zcat ...)` instead. Both behaviours were reproduced here.
2. fastp `q30_rate` is a fraction, not a percentage. Compare it with 0.85, not 85. The JSON key `.summary.after_filtering.q30_rate` is correct for fastp 1.0.1. The 0.85 line comes from Illumina's instrument specifications: at least 85% of bases above Q30 for 2 x 100 and 2 x 150 runs on NovaSeq 6000 (v1.5 reagents) and NovaSeq X, averaged over the run. The same specifications give 75% for 2 x 250 and 2 x 300 runs, so the read length matters. Many labs borrow the line as an acceptance criterion; a lab's own past runs are the better reference.
3. On this test data `q30_rate` is exactly 0: no base quality reaches Q30 (`q30_bases` is 0, `q20_rate` is 0.0722). The command is right; the value is an artefact of the test data. The reads appear to be simulated. Upstream describes them only as "reads corresponding to normal sample", but the data point that way: the number in each read name is the read's offset within a 1-Mb block of chr21, base qualities take only seven values (Q9 to Q26), 100% of reads map in proper pairs, and all 7 called SNVs are transversions, none of them in gnomAD. That is evidence, not documentation.
4. Picard `PERCENT_DUPLICATION` is also a fraction despite its name. The observed 0.000532 means 0.05%. Since 14 December the script prints one line per library with `ESTIMATED_LIBRARY_SIZE` beside it (correction 18).
5. mosdepth column positions are as expected. The thresholds file has the columns `#chrom start end region 10X 20X 30X`, so column 6 is the base count at 20x and `zcat sample.thresholds.bed.gz | awk 'NR>1 && $6/($3-$2) < 0.95'` is correct as written. This holds for a 3-column BED too: mosdepth 0.3.11 then writes `unknown` in column 4 and the 20X count stays in column 6. Both cases were run and both listed the same 33 targets. That run used `--fast-mode`; without it the list has 40 targets (correction 16).
6. Ti/Tv on this test data is 0.00, from 7 SNVs that are all transversions. The test sample, whose reads appear to be simulated (correction 3), has almost no variants in the targets. `bcftools stats` and the TSTV column (column 5) are correct; the value cannot illustrate the check. GATK's documentation gives 3.0 to 3.3 for a human exome and 2.0 to 2.1 for a whole genome ("Evaluating the quality of a germline short variant callset", gatk.broadinstitute.org; the page was read on 13 December 2026). It says the exome value moves with the length of the flanking sequence, and step 6 pads each target by 100 bases. A real public exome is needed to show the ratio, and that run is not yet done.
7. VEP in VCF mode declares `INFO/gnomAD_AF` in the header as a string when `--custom` is used. `bcftools +split-vep -c gnomAD_AF:Float -i 'gnomAD_AF<0.01'` then stops with "cannot use arithmetic operators to compare strings and numbers". `scripts/08_filter_variants.sh` adds the prefix `vep_` with `-p vep_`, which fixes it.
8. `-s worst:missense+` uses split-vep's own severity scale, which does not list `splice_polypyrimidine_tract_variant` and so ranks it as most severe. Two LOW-impact records (`splice_polypyrimidine_tract_variant&intron_variant` in USP25 and BACH1) passed for that reason. This is the documented scale meeting a consequence it does not list, not a misbehaving filter. Step 8 filters on `IMPACT` explicitly (HIGH or MODERATE), tests every transcript (`-s all`, correction 11), and lists every transcript above MODIFIER so the LOW-impact splice variants stay visible.
9. The upstream repository has no capture BED matching the test reads. `targets.bed` is derived from the CDS records of the pinned GENCODE GTF (see README). The file `annotated.bed` in the same upstream folder was tried first and rejected: mean depth over its 14 intervals was 14.87x, every interval was under 95% at 20x, and no gene in the GTF overlaps it.
10. Superseded by correction 15: the statement below that one thread gave identical records in every run did not hold up. It is kept as the record of what was written on 13 December. bwa-mem2 2.2.1 with 2 threads was not deterministic on this machine. Reads that map equally well to several places (mapping quality 0) were placed differently between runs, and `PERCENT_DUPLICATION` in step 4 came out 0.00054 (144 duplicate pairs) in 2 of 9 runs against 0.000532 (142 pairs) in the other 7. With 1 thread, every run gave identical BAM records and 0.000532. `scripts/03_align.sh` therefore has `ALIGN_THREADS=1` for `bwa-mem2 mem` (override it for speed and accept small differences), and keeps `THREADS=2` for `samtools sort`, whose output does not depend on it. The values in `expected/` were produced with 1 bwa-mem2 thread. Steps 3 to 6 gave the same numbers as the earlier 2-thread run in `expected/` (flagstat, 0.000532, thresholds, variant records), but 15 of the 533,472 alignment records differ from that run's BAM, mostly reads with low mapping quality.
11. (For the present form of step 8, which no longer writes one "kept" set, see correction 20.) The earlier step 8 used `-s worst` and could drop a real missense variant. `-s worst` judges a site on the one transcript that ranks worst on split-vep's severity scale, and that scale ranks `splice_polypyrimidine_tract_variant` (LOW in VEP) above `missense_variant` (correction 8). The independent review built a test record: the NRIP1 missense site of this run with one extra BACH1 `splice_polypyrimidine_tract_variant&intron_variant` CSQ entry. The `-s worst` filter kept 0 of 1; `-s all` keeps 1 of 1. The record is `tests/fixtures/review_nrip1_extra_splice_csq.vcf.gz`, and `tests/run_fixture.sh` runs step 8 on it and fails unless the site is kept. On the 7 test variants both rules keep the same 4 survivors. `TRANSCRIPTS=mane` is a valid alternative once the annotation carries MANE_SELECT (bcftools 1.23.1 defines `mane` as `MANE_SELECT!=""`); it was not run.
12. `genes.bed` now holds coding genes only (GENCODE `gene_type` `protein_coding`, `IG_*_gene` or `TR_*_gene`): 31 genes, against 272 gene records before. With every gene record, step 9 labelled coding gaps with overlapping non-coding genes: CYYR1 targets as `CYYR1-AS1` (4 rows) and `AP001596.1`, and an APP target as `AP001439.1`. The table went from 39 rows to 33, one per target, and from 19 gene names to 16. The new SHA-256 is in `expected/derived_files.sha256`; `targets.bed` is unchanged.
13. `targets.bed` covers coding bases only. GENCODE CDS records stop before the stop codon (the review found 35 of 38 stop codons in the GTF outside `targets.bed`), and canonical splice sites are intronic. Step 6 calls with 100 bases of padding, so variants there are called, but steps 5 and 9 never report their coverage. Laboratory target files usually add a margin around each exon.

14. Commands that have not been run are no longer in the scripts (13 December, after review). The VEP cache-mode command, the MANE transcript option in step 8 and the commented hap.py command were removed; the scripts stop with a message if `VEP_MODE` is not `gtf` or `TRANSCRIPTS` is not `all`. Each will be added back only after it has been run. The full pipeline was re-run from an empty folder afterwards (`_sync/run4`): every step exited 0 and the outputs of steps 6 to 9 and the fixture test were identical to the previous run.

15. bwa-mem2 2.2.1 was not repeatable at one thread either, and `-K 100000000` is now passed to `bwa-mem2 mem` (14 December). The independent review ran the one-thread command ten times: 142 duplicate pairs once, 143 six times and 144 three times. A control here, six fresh one-thread runs without `-K`, gave five different sets of alignment records (SHA-256 of `samtools view`), 142 duplicate pairs five times and 143 once (0.000536). With `-K 100000000`, twelve fresh one-thread runs and five two-thread runs all gave the same alignment records (checksum beginning `5aa05e0c809535ff`), 142 duplicate pairs and 0.000532, and so did the three full runs and the code page run. The bwa-mem2 help text describes the option as "process INT input bases in each batch regardless of nThreads (for reproducibility)". What is not shown: the cause of the variation, more than 2 threads, other machines, and data larger than one batch (the trimmed test reads hold about 53 million bases, which is less than one batch of 100 million).
16. mosdepth is now run without `--fast-mode` (14 December). Its help text describes fast mode as "dont look at internal cigar operations or correct mate overlaps": a base covered by both reads of one pair then counts as depth 2. On the same BAM and targets, fast mode gave 33 targets under 95% at 20x, 0.9669 of target bases at 20x and a mean target depth of 63.20x; without it the values are 40 targets, 0.9639 and 58.68x. All 33 are among the 40; the other 7 passed only when overlapping mates were counted twice. The limitations table of step 9 goes from 33 rows to 40 and from 16 gene names to 20.
17. The mapping rate of step 3 cannot catch a wrong genome build, and the "more than 99%" line is gone (14 December). The trimmed test reads aligned to GRCh37 chromosome 21 print the identical line, `533472 + 0 primary mapped (100.00% : N/A)`. No source was found for 99% as a convention, so the scripts and the page no longer quote a pass mark for the line. Step 3 now ends with a contig check: every sequence name and length in the BAM header must equal the reference index that the later steps use, or the script stops. See the planted faults below for what it catches and what it cannot.
18. Step 4 now prints every library row of the metrics file, with `ESTIMATED_LIBRARY_SIZE` beside `PERCENT_DUPLICATION` (14 December). The earlier awk printed only the first row, and the fraction alone passes a thin library that is sequenced shallowly.
19. Step 7 now takes its first count from the input VCF (14 December). Both earlier counts came from the output, and VEP writes a variant it skips to neither, so the counts matched with a variant missing. The script stops when the counts differ. The script header also states what frequency is copied (the overall gnomAD `AF`; all 2,913,424 records of the test gnomAD file carry only `AC` and `AF`) and that on a full gnomAD file the highest frequency across continental population groups should be used, not only the global figure. Sources, both checked against Crossref by DOI and read on PubMed Central: Gudmundsson et al., Hum Mutat 43(8):1012-1030 (doi:10.1002/humu.24309), who recommend the popmax frequency for filtering common variants; Ghosh et al., Hum Mutat 39(11):1525-1530 (doi:10.1002/humu.23642), who set the benign stand-alone criterion at above 0.05 in any general continental population. Neither was run here.
20. Step 8 now counts every step of the filter and no longer treats a missing frequency as rare (14 December). It prints the sites in, the sites found in the frequency file, the sites with a HIGH or MODERATE transcript and, of those, the ones below `AF_MAX` and the ones the frequency file does not have. The two groups go to separate files, `*.rare_protein_altering.vcf.gz` and `*.frequency_unknown.vcf.gz`. On the test data: 7 in, 0 found in the frequency file, 4 with a HIGH or MODERATE transcript, 0 below 0.01, 4 frequency unknown. The same four sites that the earlier filter "kept" are now reported as frequency unknown. The sentence that gave a number of surviving variants to expect from a real exome was removed from the script and the README: no run here supports such a number.
21. Step 9 now compares the set of targets under threshold with the set of targets in the table, by coordinates, and stops if they differ (14 December). Comparing the two counts was not enough: a target that lies in two genes adds a row and a dropped target removes one.
22. Wording (14 December). GATK's README says "Java 17 is needed to run or build GATK"; OpenJDK 21.0.13.1 is what was used here, not a requirement. No variant quality filter is applied in steps 6 to 8: of the 7 calls, chr21:15849765 has depth 2 and chr21:29326046 has depth 4, and both reach the list of step 8. General background on Ti/Tv from the GATK page named in correction 6, not measured here: "If your TiTv Ratio is too low, your callset likely has more false positives". The ratio is defined on SNVs only.

## Results

Every command was run from an empty folder, which then held `data/` as written by `data/get_test_data.sh` and `results/` as written by the scripts, with default variables (`SAMPLE=test`, `THREADS=2`, `ALIGN_THREADS=1`, `BATCH_BASES=100000000`). Times are from the last of the three runs of 14 December, which ran under `bash -x` on a machine that other jobs were using, so they are longer than on 13 December.

| Step | Command exactly as run | Tool version | Ran | Exit code | Number to check, observed | Notes |
|---|---|---|---|---|---|---|
| 0 | `bash data/get_test_data.sh data` | curl, sha256sum, bedtools 2.31.1 | yes | 0 | 8 of 8 checksums ok. 338 targets, 54,577 bases. 31 coding genes | 7 s. See correction 12 |
| 1 | `bash scripts/01_check_inputs.sh` | GNU coreutils 9.4, gzip | yes | 0 | R1 266,736 reads, R2 266,736 reads. 0 BED chromosome names missing from the `.fai` | 1 s. See correction 1 |
| 2 | `bash scripts/02_fastp_qc.sh` | fastp 1.0.1, jq 1.7 | yes | 0 | `q30_rate` 0 | 6 s. 533,472 of 533,472 reads passed the filter. See corrections 2 and 3 |
| 3 | `bash scripts/03_align.sh` (bwa-mem2 with 1 thread and `-K 100000000`) | bwa-mem2 2.2.1, samtools 1.23.1 | yes | 0 | `primary mapped` 100.00% (533,472 of 533,472), 100.00% properly paired. Contig check: BAM header equals `data/genome.fasta.fai`, 1 contig compared | 55 s including the index build. Read the `primary mapped` line: the `mapped` line also counts secondary and supplementary alignments (both 100.00% here). See corrections 15 and 17 |
| 4 | `bash scripts/04_mark_duplicates.sh` | GATK 4.6.2.0 (Picard 3.4.0) | yes | 0 | One library row: `test_lib1 PERCENT_DUPLICATION 0.000532 ESTIMATED_LIBRARY_SIZE 250432536` (142 duplicate pairs of 266,736) | 12 s. `gatk MarkDuplicates` was used, not `samtools markdup`. Picard warns that it cannot parse the test read names for optical duplicates, which is harmless here. See corrections 4, 15 and 18 |
| 5 | `bash scripts/05_coverage.sh` | mosdepth 0.3.11, without `--fast-mode` | yes | 0 | 40 of 338 targets under 95% at 20x. 0.9639 of target bases at 20x or more. Mean target depth 58.68x. 88 bases under 20x in 21 targets that pass the 95% rule | 1 s. 13 of the 40 targets have no base at 20x. See corrections 5, 13 and 16 |
| 6 | `bash scripts/06_call_variants.sh` | GATK 4.6.2.0, bcftools 1.23.1 | yes | 0 | Ti/Tv 0.00 (0 transitions, 7 transversions). 7 SNVs, 0 indels | 24 s. See corrections 6 and 22 |
| 6, benchmark | hap.py (comment in the script) | none | no | none | none | Not yet run. The test sample has no truth VCF or confident-region BED, and hap.py was not installed |
| 7, gtf mode | `bash scripts/07_annotate_vep.sh` | Ensembl VEP 115.2, htslib 1.23.1 | yes | 0 | 7 variant lines in the input, 7 in the output, 7 with CSQ | Under 1 s. 20 transcript annotations over the 7 sites (`expected/07_vep_gtf_mode_summary.txt`). None of the 7 variants is in the gnomAD subset. See correction 19 |
| 7, cache mode | not in the repository (removed 13 Dec, see correction 14) | Ensembl VEP 115.2 | no | none | none | Not yet run. The cache host `ftp.ensembl.org` was refused by the network policy (HTTP 403). Option names were checked against `Config.pm` in the 115.2 source, the command was not executed |
| 8 | `bash scripts/08_filter_variants.sh` (`-s all`) | bcftools 1.23.1, split-vep plugin | yes | 0 | 7 sites in. 0 found in the frequency file. 4 with a HIGH or MODERATE transcript (NRIP1, USP25, MRPL39, ADAMTS5, all missense, MODERATE): 0 below 0.01, 4 frequency unknown. 2 LOW-impact splice entries listed for review (USP25, BACH1) | Under 1 s. The script prints a note that the frequency filter was not exercised. Run on the gtf-mode output with every transcript tested. The MANE rule is not yet run. See corrections 7, 8, 11 and 20 |
| 8, test | `bash tests/run_fixture.sh` | bcftools 1.23.1, split-vep plugin | yes | 0 | Review record chr21:14965206 has a HIGH or MODERATE transcript and is reported as frequency unknown, 1 of 1. PASS | Under 1 s. Prints, for information, that the old `-s worst` rule keeps 0 of 1. See corrections 11 and 20 |
| 9 | `bash scripts/09_limitations_table.sh` | bedtools 2.31.1 | yes | 0 | 40 targets under threshold, 40 distinct targets in the table, 0 missing. 40 target and gene rows, 20 gene names | Under 1 s. A target that overlaps two coding genes would give two rows; none does here. See corrections 12, 16 and 21 |
| 3, 7, 9, planted faults | `bash tests/run_plants.sh` | the tools of those steps | yes | 0 | 3 planted faults each stopped their script with exit code 1 and a `CHECK failed` line; 4 control runs exited 0 | 2 s. Output: `expected/11_run_plants.txt` |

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
bwa-mem2 mem -t 1 -K 100000000 -R '@RG\tID:test\tSM:test\tPL:ILLUMINA\tLB:test_lib1\tPU:test_unit1' data/genome.fasta results/test.trimmed_1.fastq.gz results/test.trimmed_2.fastq.gz | samtools sort -@ 2 -o results/test.sorted.bam -
samtools index results/test.sorted.bam
samtools flagstat results/test.sorted.bam
diff <(samtools view -H results/test.sorted.bam | awk -F'\t' '$1 == "@SQ" { name = ""; len = ""; for (i = 2; i <= NF; i++) { if ($i ~ /^SN:/) name = substr($i, 4); if ($i ~ /^LN:/) len = substr($i, 4) } print name "\t" len }') <(cut -f1,2 data/genome.fasta.fai)

# Step 4
gatk --java-options -Xmx4g MarkDuplicates -I results/test.sorted.bam -O results/test.markdup.bam -M results/test.markdup.metrics.txt --CREATE_INDEX true
awk -F'\t' '$1 == "LIBRARY" { for (i = 1; i <= NF; i++) c[$i] = i; next } c["LIBRARY"] && !NF { exit } c["LIBRARY"] { print $1, "PERCENT_DUPLICATION", $c["PERCENT_DUPLICATION"], "ESTIMATED_LIBRARY_SIZE", $c["ESTIMATED_LIBRARY_SIZE"] }' results/test.markdup.metrics.txt

# Step 5
mosdepth --by data/targets.bed --thresholds 10,20,30 results/test results/test.markdup.bam
zcat results/test.thresholds.bed.gz | awk 'NR>1 && $6/($3-$2) < 0.95'
zcat results/test.thresholds.bed.gz | awk 'NR>1 { len += $3 - $2; b20 += $6 } END { printf "fraction of target bases at 20x or more: %.4f\n", b20 / len }'
zcat results/test.thresholds.bed.gz | awk 'NR>1 && $6/($3-$2) >= 0.95 && $6 < $3-$2 { n++; b += $3 - $2 - $6 } END { printf "bases under 20x inside targets that pass the 95%% rule: %d, in %d targets\n", b, n }'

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
bcftools view -H results/test.vcf.gz | wc -l
bcftools view -H results/test.vep.vcf.gz | wc -l
bcftools view -H -i 'INFO/CSQ!="."' results/test.vep.vcf.gz | wc -l

# Step 8
bcftools +split-vep results/test.vep.vcf.gz -p vep_ -s all -c vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_gnomAD_AF:Float -Oz -o results/test.split.vcf.gz
bcftools view -H results/test.split.vcf.gz | wc -l
bcftools view -H -i 'vep_gnomAD_AF!="."' results/test.split.vcf.gz | wc -l
bcftools view -H -i 'vep_IMPACT="HIGH" || vep_IMPACT="MODERATE"' results/test.split.vcf.gz | wc -l
bcftools view -i '(vep_IMPACT="HIGH" || vep_IMPACT="MODERATE") && vep_gnomAD_AF<0.01' -Oz -o results/test.rare_protein_altering.vcf.gz results/test.split.vcf.gz
bcftools view -i '(vep_IMPACT="HIGH" || vep_IMPACT="MODERATE") && vep_gnomAD_AF="."' -Oz -o results/test.frequency_unknown.vcf.gz results/test.split.vcf.gz
tabix -f -p vcf results/test.rare_protein_altering.vcf.gz
tabix -f -p vcf results/test.frequency_unknown.vcf.gz
bcftools +split-vep results/test.vep.vcf.gz -p vep_ -s all -d -c vep_SYMBOL,vep_Consequence,vep_IMPACT,vep_gnomAD_AF:Float -i '(vep_IMPACT="HIGH" || vep_IMPACT="MODERATE") && (vep_gnomAD_AF<0.01 || vep_gnomAD_AF=".")' -f '%CHROM\t%POS\t%REF\t%ALT\t%vep_SYMBOL\t%vep_Consequence\t%vep_IMPACT\t%vep_gnomAD_AF\t[%GT]\n' | awk -F'\t' -v OFS='\t' -v max=0.01 '{ print $1, $2, $3, $4, $5, $6, $7, $8, ($8 == "." ? "unknown" : "below_" max), $9 }'
bcftools +split-vep results/test.vep.vcf.gz -s all -d -f '%POS %SYMBOL %Consequence %IMPACT %gnomAD_AF\n' | awk '$4 != "MODIFIER"' | sort -u

# Step 9
bedtools intersect -loj -a results/test.low_coverage_targets.bed -b data/genes.bed | awk -F'\t' -v OFS='\t' '{ printf "%s\t%s\t%s\t%s\t%d\t%d\t%.2f\n", $1, $2, $3, $11, $3 - $2, $6, $6 / ($3 - $2) }' | sort -u -k1,1 -k2,2n -k4,4
comm -23 <(cut -f1-3 results/test.low_coverage_targets.bed | sort -u) <(tail -n +2 results/test.limitations.tsv | cut -f1-3 | sort -u)
comm -13 <(cut -f1-3 results/test.low_coverage_targets.bed | sort -u) <(tail -n +2 results/test.limitations.tsv | cut -f1-3 | sort -u)

# Step 8 test (tests/run_fixture.sh runs scripts/08_filter_variants.sh with this input)
IN_VCF=tests/fixtures/review_nrip1_extra_splice_csq.vcf.gz OUT_DIR=results/fixture SAMPLE=fixture bash scripts/08_filter_variants.sh

# Planted faults (tests/run_plants.sh runs the step scripts themselves on changed copies)
SKIP_ALIGN=1 OUT_DIR=results/plants BAM=results/plants/len37.sorted.bam REF_FAI=data/genome.fasta.fai bash scripts/03_align.sh
OUT_DIR=results/plants IN_VCF=results/plants/extra_contig.vcf.gz OUT_VCF=results/plants/extra_contig.vep.vcf.gz bash scripts/07_annotate_vep.sh
OUT_DIR=results/plants SAMPLE=plant_noloj JOIN_OPTS="-wa -wb" LOW=results/plants/low_plus_gap.bed GENES=results/plants/genes_plus_overlap.bed bash scripts/09_limitations_table.sh
```

## Not yet run

| Item | Reason |
|---|---|
| VEP with the Ensembl cache (`VEP_MODE=cache`), including `--mane` and `--af_gnomade` | `ftp.ensembl.org` refused by the network policy (HTTP 403). One attempt was made and no workaround was tried |
| Step 8 with the MANE transcript rule (`TRANSCRIPTS=mane`, `AF_FIELD=gnomADe_AF`) | Depends on cache-mode annotation |
| hap.py benchmarking | No truth set for the test sample, and the tool was not installed |
| `conda env create -f envs/environment.yml` | Not attempted. The conda channels were stated as blocked on this machine, and whether these exact pins exist on bioconda and conda-forge was not checked. The pins are the versions run from GitHub |
| Step 3 with more than 2 bwa-mem2 threads, or on data larger than one `-K` batch | Not run. With `-K 100000000`, 1 and 2 threads gave identical records on the test data (correction 15); nothing larger was tried |
| A frequency taken per population group (the highest across continental groups) | The records of the test gnomAD file carry only `AC` and `AF` (correction 19) |
| A variant quality filter between steps 6 and 7 | Not in this repository; no filter was run or verified (correction 22) |
| A check that the frequency file is on the same build as the reference | Not written. Step 8 counts how many variants were found in the frequency file, which showed both planted mismatches on a site list but cannot show one on the 7 test variants |
| Any run on a real exome | Needed before expected values for `q30_rate` and Ti/Tv are quoted. The test reads appear to be simulated (correction 3) |
| macOS | No machine available |

## Side checks

- The numeric branch of the frequency filter was not exercised by the 7 called variants, because none is in gnomAD. As a separate check on 13 December, the 3,287 gnomAD records inside `targets.bed` were annotated with the same VEP command and passed through the step 8 script of that day (`-s all`): 2,186 passed. With the present script (14 December) the same records give 3,287 in, 3,287 found in the frequency file, 2,250 with a HIGH or MODERATE transcript, 2,186 below 0.01 and 0 frequency unknown. An independent count with `bcftools +split-vep -s all -d -f` and awk (any HIGH or MODERATE transcript with frequency under 0.01 or missing) gave the same 2,186. Among sites with a HIGH or MODERATE transcript, 2,186 had frequency under 0.01, 64 had 0.01 or more, and 0 were missing. The earlier `-s worst` filter also kept 2,186 of these records.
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

## Review of parts 3 to 9 (14 December 2026)

An independent reviewer re-ran parts 3 to 9 and planted faults against every check. It found six blockers (B1 to B6) and fourteen further items. This section lists each item that concerned the scripts and the code page, what was changed and where the evidence is. Evidence files named `review39/...` are kept in the verification workspace (`_work/review39/` beside this repository), not in the repository itself; the numbers they hold are repeated here.

### Items, changes and evidence

| Item | What was wrong | Change | Evidence |
|---|---|---|---|
| B1 | `PERCENT_DUPLICATION 0.000532` printed in 1 of the reviewer's 10 one-thread runs | `-K 100000000` added to `bwa-mem2 mem` | Correction 15. `review39/det_K/t1/results.txt` (12 of 12 identical), `det_K/t2/results.txt` (5 of 5, two threads), `det_K/noK_t1/results.txt` (control without `-K`: 5 different record sets in 6 runs, 143 pairs once), `compare_ABC.txt` (three full runs, 27 of 27 outputs identical) |
| B2 | "One thread keeps the output identical" was written in the script, README and page | Every such sentence rewritten to say what was observed, with the number of runs | Script header of step 3; README, "Running the scripts"; correction 15 |
| B3 | Step 8's count passed when the frequency filter kept everything; a missing frequency counted as rare | Counts at every step, a count of variants found in the frequency file, and a separate "frequency unknown" group | Correction 20. `review39/p78/results_p8.txt` |
| B4 | Both counts of step 7 came from the output file | First count from the input VCF; the script stops when they differ | Correction 19. `tests/run_plants.sh`, `expected/11_run_plants.txt` |
| B5 | Step 4 passed with a thin library, and printed only the first library row | Every library row printed, with `ESTIMATED_LIBRARY_SIZE`; limits stated | Correction 18. `review39/plants/results.txt`, parts 4a to 4c |
| B6 | Step 3 was paired with "wrong genome build", which the mapping rate cannot catch; step 7 with "frequency read without ancestry" | Step 3 is paired with foreign reads; a contig check was added for the build; step 7's pairing removed | Correction 17. `review39/plants/results.txt`, part 3; `tests/run_plants.sh` |
| 1 | `--fast-mode` counted overlapping mates twice | `--fast-mode` removed | Correction 16. `review39/plants/results.txt`, control |
| 2 | Step 9's two counts did not show that every target is in the table | Set comparison by coordinates; the script stops when the sets differ | Correction 21. `tests/run_plants.sh`, `expected/11_run_plants.txt` |
| 6, 7 | Ti/Tv: nothing on what a low value means; the convention had no source that had been opened | The GATK page was read and is quoted as general background | Corrections 6 and 22 |
| 8 | No variant quality filter in steps 6 to 8, and nothing said so | Stated in the headers of steps 6 and 8, in the README and on the page. No filter was added | Correction 22 |
| 10 | "Needs OpenJDK 21" read as a requirement | Stated as what was run, beside GATK's own stated requirement | Correction 22; README, "Notes for other systems" |
| 11 | "More than 99%" had no source | Removed. No pass mark is quoted for the line | Correction 17 |
| 14 | A survivor-count promise in the header of step 8 and in the README | Removed | Correction 20 |

Items 3, 5, 12 and 13 of the review concern the cards and captions only. Item 9 (how part 8 is shown on its card) led to two changes on the code page: the `-c` list was cut to the two fields the filter uses, so it fits on one line, and the page says how long the listing of transcripts was on the site list. The wording asked for in item 4 (frequencies by population group) is in the header of step 7 and in correction 19.

### Planted faults: what was run and what came out

All planted reads and files are simulated faults built from the test data on the verification machine (random seed 39 for the read sets). bwa-mem2 was run as in step 3.

Step 3, the mapping rate and the contig check.

```
control, test reads on the pinned GRCh38 chr21
533472 + 0 primary mapped (100.00% : N/A)
BAM header: @SQ SN:chr21 LN:46709983

the same reads aligned to GRCh37 chr21 (hap.py repository, example/chr21.fa, sha256 33f13571...c5821a)
533472 + 0 primary mapped (100.00% : N/A)
BAM header: @SQ SN:chr21 LN:48129895
SKIP_ALIGN=1 BAM=<that BAM> REF_FAI=<GRCh38 genome.fasta.fai> bash scripts/03_align.sh
exit 1
CHECK failed: contig names or lengths differ between the BAM header (<) and genome.fasta.fai (>)
< chr21	48129895
> chr21	46709983
step 5 on that BAM with the GRCh38 targets: 338 of 338 targets under 95% at 20x, fraction 0.0104, mean target depth 0.43

10% random-sequence read pairs added:  533472 + 0 primary mapped (90.91% : N/A)   (586,818 reads in total)
0.5% random-sequence read pairs added: 533472 + 0 primary mapped (99.50% : N/A)   (536,138 reads in total)
```

What the contig check cannot catch: a folder in which the BAM and the reference index are both on the wrong build (it compares only the two files it is given), a target BED on another build (a BED has no lengths; it showed in step 5 above), and two references with the same names and lengths but different sequence.

Step 4, duplicates.

```
test data, one library:                               test_lib1 PERCENT_DUPLICATION 0.000532 ESTIMATED_LIBRARY_SIZE 250432536
80,000 of the read pairs added a second time:         test_lib1 PERCENT_DUPLICATION 0.223349 ESTIMATED_LIBRARY_SIZE 655736
thin library of 20,000 fragments, 2,000 read pairs:   test_lib1 PERCENT_DUPLICATION 0.047 ESTIMATED_LIBRARY_SIZE 20604
the same thin library, 60,000 read pairs:             test_lib1 PERCENT_DUPLICATION 0.6729 ESTIMATED_LIBRARY_SIZE 20784
80,000 pairs repeated under a second library name:    test_lib1 PERCENT_DUPLICATION 0.000532 ESTIMATED_LIBRARY_SIZE 250432536
                                                      test_lib2 PERCENT_DUPLICATION 0.0005 ESTIMATED_LIBRARY_SIZE 79973331
the earlier one-row awk on that two-library file:     PERCENT_DUPLICATION 0.000532
```

In the second line Picard marked 77,443 pairs as duplicates, not 80,142: copies of reads that map equally well to several places are not always placed where the original was.

Step 5, fast mode against the default, on the same BAM.

```
mosdepth --fast-mode:           targets under 95% at 20x 33 of 338; fraction at 20x 0.9669; mean target depth 63.20
mosdepth without --fast-mode:   targets under 95% at 20x 40 of 338; fraction at 20x 0.9639; mean target depth 58.68
targets under threshold without fast mode but not with it: 7; the other way round: 0
```

Step 7, annotation.

```
one variant added on a sequence that the GTF does not have (tests/run_plants.sh):
variant lines in the input:      8
variant lines in the output:     7
output lines with CSQ:           7
CHECK failed: 8 variant lines went in and 7 came out with an annotation.        (exit 1)
VEP's warning: line 8 skipped (chrPLANT 5000 ...): Chromosome chrPLANT not found in annotation sources or synonyms

annotation cut to the first 2,000 of its 3,681 lines:
lines in 7; lines out with CSQ 7; sites with a missense transcript 2 (4 with the whole file); sites annotated only as intergenic_variant 3 (0 with the whole file)
```

The second case passes the check. The two counts cannot show an incomplete annotation.

Step 8, the frequency file. The first three lines use the 3,287 gnomAD records inside `targets.bed` as a site list, the last line the 7 test variants.

```
frequency file                 sites in   found in file   HIGH or MODERATE   below 0.01   frequency unknown
as shipped                     3287       3287            2250               2186         0
cut off at 25 Mb               3287       1376            2250               946          1270
positions shifted by 1,000     3287       32              2250               17           2232
any of the three, test data    7          0               4                  0            4
```

No error was raised in any run. On the site list the "found in file" count shows both faults. On the 7 test variants it reads 0 with every file, so this test data cannot show that the frequency filter works. The listing of transcripts above MODIFIER had 3,284 lines for the site list and 6 for the test variants.

Step 9, the limitations table (`tests/run_plants.sh`).

```
a gap planted outside every gene, plus a second gene laid over one target; join without -loj:
targets 41, table rows 41 (equal counts, different sets)
CHECK failed: the table does not hold exactly the targets under threshold.     (exit 1)
missing from the table:
chr21	5000000	5000100
the same files with -loj (the default): exit 0, the gap is in the table with gene "."
```

### What was run after the changes

- Three full runs from empty folders with fresh downloads (`data/get_test_data.sh`, scripts 01 to 09, `tests/run_fixture.sh`, `tests/run_plants.sh`): every step exit 0 in each run, 27 of 27 compared outputs identical across the runs. The third ran under `bash -x`.
- The code page: every block run as its copy button gives it, three times; the last run passed all 128 checks of its harness and its alignment records equal those of the repository runs. Browser checks: 61 of 61.
- Unchanged by these changes: the flagstat output, the 7 variant records (position, alleles, QUAL, genotype, depth), the 20 transcript annotations and the two derived BED files.

### Still not shown

- Why bwa-mem2 2.2.1 varies without `-K`, and whether `-K` is enough with more than 2 threads, on another machine or on data larger than one batch. (Data larger than one batch was tested later the same day: see correction 23 in "Second review of parts 3 to 9". `-K` was not enough there on a busy machine.)
- Any of the planted faults on real data. The read sets are copies, re-samples and random bases; the site list is a gnomAD subset, not a sample.
- The GRCh37 chr21 sequence was taken from the hap.py repository and was not compared with another source; its length, 48,129,895, is the GRCh37 length of chromosome 21.
- A frequency by population group, the Ensembl cache with MANE Select, hap.py benchmarking, a real exome, the conda environment and macOS remain not run (see "Not yet run").

## Second review of parts 3 to 9 (14 December 2026)

A second independent reviewer re-ran everything and found four blockers and fourteen smaller points (`exome-cards/review2/REVIEW2.md` in the workspace this repository was prepared in). None needed a change to a command. No command line of any script changed in this round: only comments, this file and the README (the non-comment lines of scripts 3, 4, 5, 8 and `tests/run_fixture.sh` were compared before and after and are identical), so `expected/` stands as it was. Evidence paths below are under `repo/_work/review39b/` of that workspace.

### Corrections 23 to 29

23. **Alignment repeatability (supersedes the conclusion of correction 15).** Correction 15 added `-K 100000000` and reported identical alignment records in 12 one-thread and 5 two-thread runs. That is true, and it is true because the trimmed test reads (53,367,550 bases) fit in one batch of 100,000,000. It does not show that `-K` makes bwa-mem2 2.2.1 repeatable. The second reviewer set `-K` so that the same reads span several batches and saw the records differ between runs. Repeated here on 14 December, one thread, 4 runs per setting, every run in a fresh folder, checksum of `samtools view` (first 16 hex of SHA-256):

    | Setting | Batches | Idle machine (`multibatch/`) | Both cores kept busy (`loadtest/`) | Second reviewer, other jobs running |
    |---|---|---|---|---|
    | `-K 100000000` | 1 | 1 record set in 4 runs (`5aa05e0c809535ff`) | 1 in 4, the same | 1 in 10, the same |
    | `-K 20000000` | 3 | 1 in 4 (`b655497662dde282`) | 1 in 4, the same | 2 in 4 |
    | `-K 10000000` | 6 | 1 in 4 (`c47f61acdabe440c`) | 2 in 4 | 4 in 4 |
    | no `-K` (10,000,000 per thread) | 6 | 1 in 4 (`c47f61acdabe440c`) | 4 in 4 | 4 in 4 |

    - **One batch:** identical in every run on record: 25 test runs here (the 17 of correction 15, 4 idle, 4 busy), the three full runs behind `expected/`, and the reviewer's 10.
    - **More than one batch:** the records differed from run to run when the machine was busy, with `-K` or without, and did not differ in the 12 runs made on an idle machine. "Busy" in `loadtest/` means two `yes > /dev/null` loops running beside the alignment on a 2-core machine.
    - **Different batch sizes** give different record sets from one another (three checksums above), whatever the load.
    - **Downstream:** in the 16 idle runs every later number was identical: 142 duplicate pairs, 0.000532, 40 targets under threshold, 0.9639, mean depth 58.68x, 7 SNVs, identical variant records. In the 4 busy runs whose records differed, the duplicate count read 143, 143, 143 and 144 pairs (0.000536 three times and 0.00054 once); targets under threshold, the fraction at 20x, the mean depth and the 7 variant records were the same as in every other run.
    - **What this supports:** on this test data, a one-batch alignment was repeatable. With more than one batch, do not expect identical BAM files from two runs; compare the numbers of the later steps within a tolerance you set beforehand. A real exome is many batches at any usual `-K`.
    - **Not shown:** the cause (the pattern points at timing, which is a guess), more than 2 threads, another machine, a real exome, whether the reads that moved are again those of mapping quality 0 (that was seen in the first round and not re-examined here).
24. **Step 3, contig check, said to catch a wrong build.** It compares the BAM header with the reference index it is given. Re-run with the whole folder on GRCh37 (GRCh37 chr21 as `genome.fasta`, page block verbatim): `533472 + 0 primary mapped (100.00% : N/A)`, and no line from the contig check (`chr21 48129895` on both sides). Held against the GRCh38 index, that BAM header printed 48,129,895 against 46,709,983. With that BAM and the GRCh38 targets, the page's part 5 printed 338 and 0.0104 (338 of 338 targets under threshold). The script header, README and page now say what the check does and does not catch, and that the build has to be known from the reference's source and checksum. `plants/heavy_plants.txt`.
25. **Step 8, "the fourth and fifth add up to the third" (page text).** False in general: HIGH or MODERATE sites at or above 1% are in neither. The page now says the third is at least the fourth plus the fifth. This repository's script never printed that sentence. On the 7 test variants the three numbers are 4, 0 and 4.
26. **"None of the 7 test variants is in gnomAD."** Re-checked against the test frequency file: six positions are absent and chr21:14965206 is present with another allele (T>C; the call is T>G). The wording is now "has an exact allele match in the test frequency file". The file is gnomAD r2.1.1 lifted over to GRCh38: its contig lines say `assembly=38`, its header declares liftover fields, and `bcftools norm -c w` found 0 reference-allele mismatches in its 2,913,424 records against the test reference. gnomAD r2.1.1 itself is on GRCh37. `freqfile/results.txt`.
27. **Conventions without a source** (second review, should-fix 3). A source was looked for on 14 December for the three numbers below. Where none was found the text now reads "a working convention with no single published source; laboratories set their own".

    | Number | Source found? | What was read |
    |---|---|---|
    | Duplicate fraction under about 0.10 to 0.20 | No | Rehm et al., "ACMG clinical laboratory standards for next-generation sequencing", Genetics in Medicine 15:733–747 (2013), doi 10.1038/gim.2013.92, https://www.nature.com/articles/gim201392 : it lists the fraction of duplicate reads as a quality metric a laboratory should track and set its own threshold for, and gives no number. Read through an automated summary of the page, not line by line. |
    | 95% of target bases at 20x | No | The same document gives, as an example for an exome at 100x mean coverage, 90 to 95% of target bases at 10x or more, and says a minimum threshold cannot be recommended for every laboratory. No document was found that sets 95% at 20x. Same caveat on how it was read. |
    | Population frequency below 1% | Yes, as a figure in use, not as a rule | Pedersen et al., "Effective variant filtering and expected candidate variant yield in studies of rare human disease", npj Genomic Medicine 6:60 (2021), doi 10.1038/s41525-021-00227-3: candidates were filtered "with gnomAD AF (below 0.001 for de novo and dominant and below 0.01 for recessive modes of inheritance)". Gudmundsson et al., Human Mutation 43:1012–1030 (2022), doi 10.1002/humu.24309: "An allele frequency of >1% is considered strong evidence that the variant is benign (BS1); however, certain recessive disorders can have common pathogenic variants that rise above this threshold". Both read in the fetched full text. |

    Places that carry the first two numbers with the new wording: `scripts/04_mark_duplicates.sh` and `scripts/05_coverage.sh` (comments), README (steps 4 and 5 of the table), the code page (parts 4 and 5, Check), the captions of posts 9 and 10. The 1% wording with its sources: `scripts/08_filter_variants.sh` (comment), the code page (part 8), the caption of post 13 (without the citation, for length).
28. **Ti/Tv range.** The text called GATK's 3.0 to 3.3 "a convention". GATK's page gives it as the expected value range for whole-exome germline data and says the value varies with the length of flanking sequence. It is now called an expected range, not a pass mark, and the padding qualifier stays beside it.
29. **README disclaimer.** The README's third line now reads "Not for clinical use". The earlier wording used a word this project does not use, even inside a disclaimer.

### Planted faults re-run for this round

Page blocks run verbatim; only the input files differ. All are simulated faults built from the test data.

| Step | Fault planted | What the commands printed | Caught |
|---|---|---|---|
| 3 | Whole folder on GRCh37 (reference and index both GRCh37) | 100.00% primary mapped; nothing from the contig check | no |
| 3 | 10% read pairs sampled from 40 kb of chr22 (26,673 pairs) | 93.35% primary mapped; 15,662 of the 53,346 planted reads mapped | partly |
| 5 | `targets.bed` naming the chromosome `21` | one mosdepth warning, then `0` and `-nan` | no; step 1 checks the names |
| 7 | One record with a REF allele that disagrees with the reference (chr21:29326136, REF given as A where the reference has T) | `8` and `8`; the record annotated as a BACH1 missense variant; no warning beyond the three VEP always prints here | no |
| 9 | `genes.bed` naming the chromosome `21` | 40 rows, every gene `.`; nothing from the comparison; `40` and `40` | no |
| 9 | Low-coverage list cut to its first 33 lines | 33 rows; nothing from the comparison; `33` and `33` | no |

Files: `plants/light_plants.txt`, `plants/heavy_plants.txt`. The README table "What each check was shown to catch, and what got past it" has these rows.

### What was run after the changes of this round

- One more full run from an empty folder with a fresh download (`runD/`): the data script, the nine step scripts, the fixture test and the planted-fault test all exit 0, and all 27 compared outputs (alignment records, metrics, coverage files, variant records, tables and script output) are identical to the third run of the first round (`compare_C_D.txt`).
- The code page's blocks were run again as its copy buttons give them: 128 of 128 checks.

### Still not shown, after this round

- Why bwa-mem2 2.2.1 gives different records on a busy machine with more than one batch; its behaviour with more than 2 threads, on another machine, on a real exome.
- Any planted fault on real data.
- The GRCh37 chr21 sequence is still the hap.py repository's file, not compared with another source.
- The two ACMG statements in correction 27 were read through an automated summary of the publisher's page.
- A frequency by population group, the Ensembl cache with MANE Select, hap.py benchmarking, a real exome, the conda environment and macOS remain not run.
