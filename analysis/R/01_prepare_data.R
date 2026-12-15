# So, I prepared the BGLR wheat data for both models. DNNGP gets principal components, both models get the same phenotypes and the same repeated 5-fold assignments.
library(BGLR)

out = "/data/dsa8420/data"
dir.create(out, recursive = TRUE, showWarnings = FALSE)

# Looking at the data
data(wheat)
dim(wheat.X)
dim(wheat.Y)
table(wheat.X)
colnames(wheat.Y)
summary(wheat.Y)
sum(is.na(wheat.Y))

# The wheat files have no row names, so I gave the lines IDs in their original order
ids = paste0("L", 1:nrow(wheat.X))

# Phenotypes, wheat.Y columns 1, 2, 4 and 5 renamed env1 to env4
pheno = data.frame(ID = ids, env1 = wheat.Y[, 1], env2 = wheat.Y[, 2],
                   env3 = wheat.Y[, 3], env4 = wheat.Y[, 4])
head(pheno)
write.table(pheno, file.path(out, "pheno.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)

# Principal components for DNNGP, kept up to 95% of the marker variance as in the DNNGP wheat example
pca = prcomp(wheat.X, center = TRUE, scale. = TRUE)
cum_var = cumsum(pca$sdev^2) / sum(pca$sdev^2)
k = which(cum_var >= 0.95)[1]
k
cum_var[k]
pcs = data.frame(ID = ids, pca$x[, 1:k])
pcs[1:3, 1:5]
write.table(pcs, file.path(out, "wheat_pc95.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)

# Repeated 5-fold assignments, one column per repeat, shared by GBLUP and DNNGP
set.seed(123)
folds = data.frame(ID = ids)
for (r in 1:5) folds[[paste0("rep", r)]] = sample(rep(1:5, length.out = length(ids)))
head(folds)
table(folds$rep1)
write.csv(folds, file.path(out, "folds.csv"), row.names = FALSE)

list.files(out)
