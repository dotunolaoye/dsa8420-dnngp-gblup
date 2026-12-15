# I prepared the BGLR wheat data here to give GBLUP and DNNGP the same phenotypes and the same folds
library(BGLR)

out = "/data/dsa8420/data"
dir.create(out, recursive = TRUE, showWarnings = FALSE)

# I looked at the data to check the dimensions, marker coding and missing values
data(wheat)
dim(wheat.X)
dim(wheat.Y)
table(wheat.X)
colnames(wheat.Y)
summary(wheat.Y)
sum(is.na(wheat.Y))

# I gave the lines IDs in their original order because the wheat files have no row names
ids = paste0("L", 1:nrow(wheat.X))

# I renamed wheat.Y columns 1, 2, 4 and 5 to env1 to env4 to give them plain names
pheno = data.frame(ID = ids, env1 = wheat.Y[, 1], env2 = wheat.Y[, 2],
                   env3 = wheat.Y[, 3], env4 = wheat.Y[, 4])
head(pheno)
write.table(pheno, file.path(out, "pheno.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)

# I kept PCs up to 95% of the marker variance to follow the DNNGP wheat example
pca = prcomp(wheat.X, center = TRUE, scale. = TRUE)
cum_var = cumsum(pca$sdev^2) / sum(pca$sdev^2)
k = which(cum_var >= 0.95)[1]
k
cum_var[k]
pcs = data.frame(ID = ids, pca$x[, 1:k])
pcs[1:3, 1:5]
write.table(pcs, file.path(out, "wheat_pc95.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)

# I made one fold column per repeat to use the same test lines for GBLUP and DNNGP
set.seed(123)
folds = data.frame(ID = ids)
for (r in 1:5) folds[[paste0("rep", r)]] = sample(rep(1:5, length.out = length(ids)))
head(folds)
table(folds$rep1)
write.csv(folds, file.path(out, "folds.csv"), row.names = FALSE)

list.files(out)
