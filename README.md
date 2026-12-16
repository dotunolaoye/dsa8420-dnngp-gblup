# Genomic prediction of wheat grain yield with DNNGP and GBLUP on Nautilus

This repository holds the code, Kubernetes configuration, results and run logs of my DATA_SCI 8420 (Fall 2026) final project.
The project compared a deep neural network model for genomic prediction (DNNGP) with genomic best linear unbiased prediction (GBLUP) for wheat grain yield.
All model fits were run as Kubernetes Jobs on the National Research Platform (Nautilus).

## Data

The wheat data set from the BGLR R package (Pérez and de los Campos 2014) was used.
It contains 599 CIMMYT wheat lines genotyped with 1,279 DArT markers coded 0 and 1, and the average grain yield of each line in four environments.
The data are loaded in R with `data(wheat)`, so no data file is stored in this repository.
The four grain yield columns of `wheat.Y` (named 1, 2, 4 and 5) were renamed env1 to env4.

## Design

- Each environment was analysed separately.
- Prediction accuracy was estimated by 5-fold cross-validation repeated 5 times, giving 25 fits per method and environment (200 fits in total).
- The same fold assignments (seed 123) were used for both methods, so each DNNGP fold is paired with a GBLUP fold on the same test lines.
- Accuracy is the Pearson correlation (r) between predicted and observed grain yield of the test lines.

**GBLUP** was fitted in BGLR as an RKHS model with G = XX'/p, where X is the centred and scaled marker matrix and p is the number of markers.
The chain was run for 12,000 iterations with 2,000 burn-in, and the test lines were set to NA.

**DNNGP** used the principal components of the marker matrix as input.
The first 265 components were kept, which explained 95.04% of the marker variance.
The PCA was run once on all 599 lines without phenotypes.
DNNGP was trained on the training lines only.
Its own inner split of the training lines (`--cv 5 --part 1`) was used for early stopping and for choosing the learning rate (0.001, 0.0001).
The other settings were fixed as thus: batch size (32), dropout1 (0.5), dropout2 (0.3), patience (10), early stopping (50), maximum epochs (10,000) and seed (123).
The test lines were then predicted with DNNGP's `Pre_runner.py`.

## Results

| Environment | GBLUP r (mean ± SD) | DNNGP r (mean ± SD) | DNNGP − GBLUP | Folds with DNNGP higher | DNNGP seconds per fit |
|---|---|---|---|---|---|
| env1 | 0.522 ± 0.009 | 0.241 ± 0.050 | −0.281 | 0 of 25 | 729 |
| env2 | 0.490 ± 0.025 | 0.247 ± 0.039 | −0.243 | 0 of 25 | 741 |
| env3 | 0.385 ± 0.021 | 0.180 ± 0.040 | −0.205 | 1 of 25 | 669 |
| env4 | 0.454 ± 0.018 | 0.255 ± 0.071 | −0.198 | 2 of 25 | 399 |

The SD is across the 5 repeats, after averaging the 5 folds within each repeat.
The results indicated that GBLUP predicted grain yield more accurately than DNNGP in all four environments.
DNNGP was higher than GBLUP in 3 of the 100 paired folds.
Also, GBLUP needed about 10 s per fit, while DNNGP needed 399 to 741 s per fit on 1 CPU.
DNNGP chose the learning rate of 0.001 in 99 of the 100 fits.
Only the learning rate was tuned for DNNGP, so these results apply to the settings listed above.

The fold-level results are in `results/`, and the boxplot of fold accuracies is `results/accuracy_boxplot.png`.

## Repository layout

```
analysis/
  R/01_prepare_data.R        phenotypes, principal components and fold assignments
  R/02_gblup_cv.R            GBLUP cross-validation with BGLR
  python/03_dnngp_cv.py      DNNGP cross-validation (runs inside the DNNGP image)
  R/04_summarize.R           summary tables, paired differences and boxplot
  k8s/                       Kubernetes Jobs and the pod used to copy results
docker/
  Dockerfile                 Dockerfile of the DNNGP image
  requirements.txt           pip packages installed into the DNNGP conda environment
results/                     fold results, summary tables and boxplot
logs/                        logs of the Kubernetes Jobs
SETUP.md                     software environment and how the DNNGP image was built
CLOUDSETUP.md                step-by-step run on Nautilus
```

## Reproducing the analysis

`SETUP.md` lists the software and container images.
`CLOUDSETUP.md` gives every command used to run the pipeline on Nautilus, in order, with the expected output of each step.

## References

Pérez P, de los Campos G (2014). Genome-wide regression and prediction with the BGLR statistical package. Genetics 198(2): 483-495.

Wang K, Abid MA, Rasheed A, Crossa J, Hearne S, Li H (2023). DNNGP, a deep neural network-based method for genomic prediction using multi-omics data in plants. Molecular Plant 16: 279-293. https://doi.org/10.1016/j.molp.2022.11.004

The DNNGP code (https://github.com/AIBreeding/DNNGP, GPLv3) is used inside the container image and is not copied into this repository.
