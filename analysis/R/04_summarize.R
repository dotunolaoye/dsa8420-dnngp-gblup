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
# I coloured the two models and put them side by side in each environment to make the comparison easy to read
both$method = factor(both$method, levels = c("GBLUP", "DNNGP"))
cl = c("#0072B2", "#E69F00")
png(file.path(res, "accuracy_boxplot.png"), width = 1600, height = 1000, res = 200)
par(mar = c(4, 4.5, 1, 1), las = 1)
boxplot(r ~ method + env, data = both, at = rep(1:4 * 3, each = 2) + c(-0.5, 0.5), col = cl,
        xaxt = "n", ylim = c(-0.2, 0.8), xlab = "Environment", ylab = "Prediction accuracy (r)")
axis(1, at = 1:4 * 3, labels = c("env1", "env2", "env3", "env4"))
# I added a line at zero to show the folds where the prediction went the wrong way
abline(h = 0, lty = 2, col = "grey50")
legend("topright", legend = levels(both$method), fill = cl, horiz = TRUE, bty = "n")
dev.off()
