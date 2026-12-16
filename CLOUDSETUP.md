# Running the pipeline on Nautilus

These are the commands I used to run the analysis on Nautilus, in order.
Each step lists the output to check before moving on.
All commands are run from the root of this repository in the gp-engine JupyterHub terminal.

## 0. Namespace and PVC

The YAML files use my namespace (`gp-engine-mizzou-dsa-cloud`) and PVC (`dso4v4-pv`).
To run in another namespace or with another PVC, replace both names in every YAML file first:

```bash
sed -i -e 's/gp-engine-mizzou-dsa-cloud/<your-namespace>/' -e 's/dso4v4-pv/<your-pvc>/' analysis/k8s/*.yml
```

The commands below use `-n gp-engine-mizzou-dsa-cloud`, which should be changed the same way.

## 1. Get the code

```bash
git clone https://github.com/dotunolaoye/dsa8420-dnngp-gblup.git
cd dsa8420-dnngp-gblup
```

## 2. Check the PVC

```bash
kubectl get pvc -n gp-engine-mizzou-dsa-cloud | grep dso4v4
```

The PVC should be `Bound` with access mode `RWX`.

## 3. Load the scripts into a ConfigMap

```bash
kubectl create configmap dsa8420-scripts --from-file=analysis/R --from-file=analysis/python -n gp-engine-mizzou-dsa-cloud
```

After any change to a script, the ConfigMap is updated with:

```bash
kubectl create configmap dsa8420-scripts --from-file=analysis/R --from-file=analysis/python -n gp-engine-mizzou-dsa-cloud --dry-run=client -o yaml | kubectl apply -f -
```

## 4. Prepare the data (about 2 minutes)

```bash
kubectl apply -f analysis/k8s/job_prepare.yml
kubectl get pods -n gp-engine-mizzou-dsa-cloud | grep prepare
kubectl logs job/dsa8420-prepare -n gp-engine-mizzou-dsa-cloud
```

The log should show 265 principal components (cumulative variance 0.9504), fold sizes of 120, 120, 120, 120 and 119, and the files `folds.csv`, `pheno.tsv` and `wheat_pc95.tsv`.

## 5. Run GBLUP (about 17 minutes)

```bash
kubectl apply -f analysis/k8s/job_gblup.yml
kubectl logs job/dsa8420-gblup -n gp-engine-mizzou-dsa-cloud | tail -20
```

The Job prints one row per fit (100 rows, about 10 s each) and ends with the mean accuracy per environment.

## 6. Test DNNGP on one fold (about 7 minutes)

```bash
kubectl apply -f analysis/k8s/job_dnngp_pilot.yml
kubectl logs -f job/dsa8420-dnngp-pilot -n gp-engine-mizzou-dsa-cloud
```

This runs environment 1, repeat 1, fold 1 and writes to `/data/dsa8420/pilot`, so it does not mix with the full results.
The log should show the inner r of both learning rates, the first rows of `Prediction.ALL.csv` (columns `ID` and `Prediction`, 120 rows) and one result row.
My run gave r = 0.190 for this fold.

## 7. Run DNNGP on all folds (about 5 hours)

```bash
kubectl apply -f analysis/k8s/job_dnngp.yml
kubectl get pods -n gp-engine-mizzou-dsa-cloud | grep dsa8420-dnngp
```

This is an Indexed Job with 4 pods, one per environment (index 0 is env1, index 3 is env4).
Each pod runs 25 folds on 1 CPU.
To check that each pod picked the right environment:

```bash
kubectl logs -l job-name=dsa8420-dnngp -n gp-engine-mizzou-dsa-cloud --prefix --tail=-1 | grep PCs
```

To count the finished folds per environment (25 each when done):

```bash
kubectl logs -l job-name=dsa8420-dnngp -n gp-engine-mizzou-dsa-cloud --tail=-1 | grep "DNNGP env" | awk '{print $2}' | sort | uniq -c
```

A fold took 89 to 2,191 s, depending on when early stopping ended training.
The slowest environment (env2) needed 5.1 hours for its 25 folds, and env4 needed 2.8 hours.
If a pod restarts, the script skips the folds already saved in its results file.

## 8. Summarize

```bash
kubectl apply -f analysis/k8s/job_summary.yml
kubectl logs -f job/dsa8420-summary -n gp-engine-mizzou-dsa-cloud
```

The log should show 25 folds for each method and environment, the mean and SD of r, the paired DNNGP minus GBLUP difference and the mean seconds per fit.
The Job also writes `summary_accuracy.csv`, `paired_difference.csv` and `accuracy_boxplot.png` to `/data/dsa8420/results`.

## 9. Copy the results and logs

```bash
kubectl apply -f analysis/k8s/pod_results.yml
kubectl cp gp-engine-mizzou-dsa-cloud/dsa8420-results:/data/dsa8420/results results
wc -l results/*.csv
```

`gblup_cv.csv` should have 101 lines and each `dnngp_cv_env*.csv` 26 lines (header and one line per fit).

```bash
mkdir -p logs
for j in prepare gblup dnngp-pilot summary; do kubectl logs job/dsa8420-$j -n gp-engine-mizzou-dsa-cloud > logs/$j.log; done
kubectl logs -l job-name=dsa8420-dnngp -n gp-engine-mizzou-dsa-cloud --prefix --tail=-1 > logs/dnngp.log
kubectl delete pod dsa8420-results -n gp-engine-mizzou-dsa-cloud
```

## 10. Clean up

Once the logs are saved, the Jobs and the ConfigMap can be deleted.
The data and results stay on the PVC.

```bash
kubectl delete job dsa8420-prepare dsa8420-gblup dsa8420-dnngp-pilot dsa8420-dnngp dsa8420-summary -n gp-engine-mizzou-dsa-cloud
kubectl delete configmap dsa8420-scripts -n gp-engine-mizzou-dsa-cloud
```

## Problems I met

- The first DNNGP pod stayed in `ImagePullBackOff` for about 10 minutes while the other three ran. Kubernetes retried the pull and the pod started without any action.
- The DNNGP manual names the trained model `training.model.h5`, but DNNGP adds the phenotype file name and the part number to its output files (for example `train_phenotraining1.model.h5`). `03_dnngp_cv.py` finds the model and the prediction file by pattern for this reason.
- A Job cannot be created again while a Job with the same name exists. A failed Job is removed with `kubectl delete job <name>` before it is applied again.
