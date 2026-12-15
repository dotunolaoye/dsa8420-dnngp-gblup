# I ran DNNGP here inside the same outer folds as GBLUP to keep the test lines out of training
import argparse
import glob
import os
import re
import subprocess
import sys
import time

import pandas as pd
from scipy.stats import pearsonr

p = argparse.ArgumentParser()
p.add_argument("--env", type=int, default=0)
p.add_argument("--reps", default="1,2,3,4,5")
p.add_argument("--folds", default="1,2,3,4,5")
p.add_argument("--data", default="/data/dsa8420/data")
p.add_argument("--out", default="/data/dsa8420/results")
p.add_argument("--work", default="/tmp/dnngp_work")
args = p.parse_args()

# I took the environment from the completion index to give each pod of the Indexed Job its own environment
env_i = args.env if args.env > 0 else int(os.environ["JOB_COMPLETION_INDEX"]) + 1
env = f"env{env_i}"

# I tried two learning rates from the DNNGP tuning range to choose one on the inner split of the training lines
lrs = [0.001, 0.0001]
fixed = ["--batch_size", "32", "--epoch", "10000", "--dropout1", "0.5", "--dropout2", "0.3",
         "--patience", "10", "--earlystopping", "50", "--seed", "123", "--cv", "5", "--part", "1"]

pcs = pd.read_csv(f"{args.data}/wheat_pc95.tsv", sep="\t", index_col=0)
pheno = pd.read_csv(f"{args.data}/pheno.tsv", sep="\t", index_col=0)
folds = pd.read_csv(f"{args.data}/folds.csv", index_col=0)
print(env, "PCs", pcs.shape, "pheno", pheno.shape, "folds", folds.shape, flush=True)

os.makedirs(args.out, exist_ok=True)
out_file = f"{args.out}/dnngp_cv_{env}.csv"

# I skipped folds already in the results file to let a restarted pod carry on where it stopped
done = set()
if os.path.exists(out_file):
    prev = pd.read_csv(out_file)
    done = set(zip(prev["rep"], prev["fold"]))

for r in [int(x) for x in args.reps.split(",")]:
    for f in [int(x) for x in args.folds.split(",")]:
        if (r, f) in done:
            continue
        t0 = time.time()
        test_ids = folds.index[folds[f"rep{r}"] == f]
        train_ids = folds.index[folds[f"rep{r}"] != f]
        wd = f"{args.work}/{env}_rep{r}_fold{f}"
        os.makedirs(wd, exist_ok=True)

        # I wrote the pickles inside the job to match the pandas version of the DNNGP image
        pcs.loc[train_ids].to_pickle(f"{wd}/train.pkl")
        pcs.loc[test_ids].to_pickle(f"{wd}/test.pkl")
        pheno.loc[train_ids, [env]].to_csv(f"{wd}/train_pheno.tsv", sep="\t", index_label="ID")

        inner = {}
        for lr in lrs:
            od = f"{wd}/lr{lr}/"
            os.makedirs(od, exist_ok=True)
            cmd = [sys.executable, "Scripts/dnngp_runner.py", "--lr", str(lr)] + fixed + [
                "--snp", f"{wd}/train.pkl", "--pheno", f"{wd}/train_pheno.tsv", "--output", od]
            run = subprocess.run(cmd, capture_output=True, text=True, cwd="/app")
            stat = re.findall(r"statistic=([-+]?[0-9]*\.?[0-9]+(?:[eE][-+]?[0-9]+)?)", run.stdout)
            inner[lr] = float(stat[0]) if stat else float("nan")
            print(env, "rep", r, "fold", f, "lr", lr, "inner r", inner[lr], flush=True)
            if not stat:
                print(run.stdout[-2000:], run.stderr[-2000:], flush=True)

        best = max(lrs, key=lambda k: inner[k] if inner[k] == inner[k] else -9)
        pd_dir = f"{wd}/pred/"
        os.makedirs(pd_dir, exist_ok=True)
        # I looked the files up by pattern because DNNGP puts the phenotype file name and part number in front of them
        model = glob.glob(f"{wd}/lr{best}/*.model.h5")[0]
        pre = subprocess.run([sys.executable, "Scripts/Pre_runner.py", "--Model", model,
                              "--SNP", f"{wd}/test.pkl", "--output", pd_dir],
                             capture_output=True, text=True, cwd="/app")
        # I printed the prediction step and the folder contents once to check what Pre_runner writes
        if r == 1 and f == 1:
            print(pre.stdout[-3000:], pre.stderr[-3000:], flush=True)
            print(os.listdir(f"{wd}/lr{best}"), os.listdir(pd_dir), flush=True)
        pred = pd.read_csv(glob.glob(f"{pd_dir}/*Prediction.ALL*.csv")[0])
        if r == 1 and f == 1:
            print(pred.head(), pred.shape, flush=True)

        # I matched the predictions to the test lines by ID to avoid relying on row order
        yhat = pred.set_index("ID").loc[test_ids, "Prediction"].to_numpy()
        obs = pheno.loc[test_ids, env].to_numpy()
        acc = pearsonr(obs, yhat)[0] if len(yhat) == len(obs) else float("nan")

        row = pd.DataFrame([{"method": "DNNGP", "env": env, "rep": r, "fold": f,
                             "n_test": len(test_ids), "r": acc, "best_lr": best,
                             "inner_r_lr0.001": inner[0.001], "inner_r_lr0.0001": inner[0.0001],
                             "seconds": round(time.time() - t0, 1)}])
        row.to_csv(out_file, mode="a", header=not os.path.exists(out_file), index=False)
        print(row.to_string(index=False), flush=True)
