# So, I fitted GBLUP with BGLR in the same repeated 5-fold CV as DNNGP. In each fit the test lines are set to NA, following the BGLR validation example.
library(BGLR)

dat = "/data/dsa8420/data"
res = "/data/dsa8420/results"
dir.create(res, recursive = TRUE, showWarnings = FALSE)

# Looking at the data
data(wheat)
pheno = read.delim(file.path(dat, "pheno.tsv"))
folds = read.csv(file.path(dat, "folds.csv"))
dim(pheno)
dim(folds)
identical(pheno$ID, folds$ID)

# G matrix as in the BGLR GBLUP example
X = scale(wheat.X) / sqrt(ncol(wheat.X))
G = tcrossprod(X)
dim(G)
mean(diag(G))

# CV loop, 4 environments x 5 repeats x 5 folds
envs = c("env1", "env2", "env3", "env4")
out = data.frame()
for (e in envs) {
  for (r in 1:5) {
    for (f in 1:5) {
      tst = folds[[paste0("rep", r)]] == f
      yNA = pheno[[e]]
      yNA[tst] = NA
      # I set the seed per fit so each MCMC run can be repeated exactly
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

# Mean accuracy per environment
aggregate(r ~ env, out, mean)
