# I put the GBLUP and DNNGP fold results together here to compare the two models on the same folds
res = "/data/dsa8420/results"

# I looked at the results to check that each method and environment has all 25 folds
gb = read.csv(file.path(res, "gblup_cv.csv"))
dn = do.call(rbind, lapply(list.files(res, "^dnngp_cv_env[0-9]\\.csv$", full.names = TRUE), read.csv))
cols = c("method", "env", "rep", "fold", "n_test", "r")
both = rbind(gb[, cols], dn[, cols])
table(both$method, both$env)
summary(both$r)

# I counted the learning rates DNNGP picked on the inner split to see which one it preferred
table(dn$env, dn$best_lr)

# I averaged within each repeat first to get the mean and SD across the 5 repeats
by_rep = aggregate(r ~ method + env + rep, both, mean)
summ = do.call(data.frame, aggregate(r ~ method + env, by_rep, function(x) c(mean = mean(x), sd = sd(x))))
summ
write.csv(summ, file.path(res, "summary_accuracy.csv"), row.names = FALSE)

# I took DNNGP minus GBLUP on the same folds to get a paired comparison
wide = merge(gb[, c("env", "rep", "fold", "r")], dn[, c("env", "rep", "fold", "r")],
             by = c("env", "rep", "fold"), suffixes = c("_gblup", "_dnngp"))
wide$diff = wide$r_dnngp - wide$r_gblup
diff_summ = do.call(data.frame, aggregate(diff ~ env, wide, function(x) c(mean = mean(x), sd = sd(x), dnngp_higher = sum(x > 0), folds = length(x))))
diff_summ
write.csv(diff_summ, file.path(res, "paired_difference.csv"), row.names = FALSE)

# I averaged the run time per fit to report the computing cost of each model
aggregate(seconds ~ env, gb, mean)
aggregate(seconds ~ env, dn, mean)

# I drew a boxplot of the fold accuracies to show the spread for each model and environment
png(file.path(res, "accuracy_boxplot.png"), width = 2000, height = 1200, res = 200)
par(mar = c(7, 5, 3, 1))
boxplot(r ~ method + env, data = both, col = c("grey80", "grey40"), las = 2, sep = " ",
        xlab = "", ylab = "Prediction accuracy (r)", main = "GBLUP and DNNGP, repeated 5-fold CV")
dev.off()
