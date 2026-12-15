# I fitted GBLUP with BGLR here to compare it with DNNGP on the same repeated 5-fold CV
library(BGLR)

dat = "/data/dsa8420/data"
res = "/data/dsa8420/results"
dir.create(res, recursive = TRUE, showWarnings = FALSE)

# I looked at the data to check that the phenotype and fold files line up
data(wheat)
pheno = read.delim(file.path(dat, "pheno.tsv"))
folds = read.csv(file.path(dat, "folds.csv"))
dim(pheno)
dim(folds)
identical(pheno$ID, folds$ID)

# I built G as in the BGLR GBLUP example to keep the model standard
X = scale(wheat.X) / sqrt(ncol(wheat.X))
G = tcrossprod(X)
dim(G)
mean(diag(G))

# I looped over 4 environments, 5 repeats and 5 folds to get 100 fits
envs = c("env1", "env2", "env3", "env4")
out = data.frame()
for (e in envs) {
  for (r in 1:5) {
    for (f in 1:5) {
      tst = folds[[paste0("rep", r)]] == f
      # I set the test lines to NA to follow the BGLR validation example
      yNA = pheno[[e]]
      yNA[tst] = NA
      # I set the seed per fit to make each MCMC run repeatable
      set.seed(1000 * r + f)
      t0 = Sys.time()
      fm = BGLR(y = yNA, ETA = list(list(K = G, model = "RKHS")),
                nIter = 12000, burnIn = 2000, saveAt = file.path(tempdir(), "gb_"), verbose = FALSE)
      acc = cor(fm$yHat[tst], pheno[[e]][tst])
      secs = as.numeric(difftime(Sys.time(), t0, units = "secs"))
      out = rbind(out, data.frame(method = "GBLUP", env = e, rep = r, fold = f,
                                  n_test = sum(tst), r = acc, seconds = round(secs, 1)))
      print(tail(out, 1))
    }
  }
  write.csv(out, file.path(res, "gblup_cv.csv"), row.names = FALSE)
}

# I averaged the accuracy per environment to check the results at a glance
aggregate(r ~ env, out, mean)
