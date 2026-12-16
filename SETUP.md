# Setup

This file lists what is needed to run the pipeline and the software inside each container.
All steps run on Nautilus, so nothing has to be installed on a local computer.

## Requirements

- A Nautilus account with access to a namespace. I used `gp-engine-mizzou-dsa-cloud`.
- A terminal with `kubectl` and `git`. I used the terminal of the gp-engine JupyterHub (https://gp-engine.nrp-nautilus.io), where `kubectl` is already set up for the namespace.
- A PersistentVolumeClaim with ReadWriteMany (RWX) access, because the four DNNGP pods write to it at the same time. I used `dso4v4-pv` (50 GiB, storage class `rook-cephfs`).

## Container images

| Step | Image | Software |
|---|---|---|
| Data preparation, GBLUP, summary | `rocker/r-ver:4.4.2` | R 4.4.2. BGLR 1.1.3 and truncnorm 1.0-9 are installed when each Job starts |
| DNNGP | `gitlab-registry.nrp-nautilus.io/dotunolaoye/project_dnngp:9b0675a7` | Python 3.9 in the conda environment `DNNGP3`, with the DNNGP code in `/app` |
| Copying results | `ubuntu:22.04` | Shell and `tar` for `kubectl cp` |

The rocker image installs R packages from a dated Posit Package Manager snapshot (2025-02-27 for R 4.4.2).
Thus, `install.packages("BGLR")` installs the same BGLR version each time the Jobs run.

## DNNGP image

The DNNGP image was built from my Nautilus GitLab project `dotunolaoye/project_dnngp`, commit `9b0675a7`, by the project's GitLab CI/CD pipeline (Kaniko).
That project holds my copy of the DNNGP code from https://github.com/AIBreeding/DNNGP, without the desktop application builds and the example data archive.
These were removed to stay under the GitLab push limit of 128 MiB.
I added the `Dockerfile` and `requirements.txt` (copied to `docker/` of this repository), a `.dockerignore` and the pipeline file `.gitlab-ci.yml`.
The pipeline builds the image (4.70 GiB) in about 10.5 minutes and tags it with the commit ID.

The Dockerfile builds the image as thus:

1. It starts from `continuumio/miniconda3:24.7.1-0`.
2. It creates the `DNNGP3` conda environment from DNNGP's `Scripts/environment-Linux.yaml`.
3. It installs the pip packages in `requirements.txt` into `DNNGP3`: numpy (1.19.5), pandas (1.3.5), scikit-learn (1.2.1), scipy (1.10.0), tensorflow-gpu (2.6.0) and tensorflow-probability (0.14.0).
4. It copies the DNNGP code into `/app`.

The Dockerfile copies its whole build folder (`COPY . .`), so it builds only from the root of a DNNGP checkout.
To rebuild the image, copy `docker/Dockerfile` and `docker/requirements.txt` into the root of a clone of https://github.com/AIBreeding/DNNGP and build from there.
The `CMD` line of the Dockerfile runs the DNNGP wheat example. The Kubernetes Jobs in this repository replace it with their own command.

The pickled principal component files are written inside the DNNGP image, because the DNNGP example pickle could not be read with pandas 1.3.5 (`AttributeError: Can't get attribute '_unpickle_block'`).

## Scripts

The scripts are not copied into the images.
They are stored in a ConfigMap (`dsa8420-scripts`) and mounted at `/scripts` in each pod, as shown in `CLOUDSETUP.md`.
All inputs and outputs are on the PVC under `/data/dsa8420/`:

| Folder | Contents |
|---|---|
| `/data/dsa8420/data` | `pheno.tsv`, `wheat_pc95.tsv`, `folds.csv` |
| `/data/dsa8420/results` | fold results, summary tables and boxplot |
| `/data/dsa8420/pilot` | result of the one-fold DNNGP test run |
