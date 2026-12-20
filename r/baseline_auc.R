suppressPackageStartupMessages({
  library(arrow)
  library(dplyr)
  library(jsonlite)
  library(pROC)
})

in_path <- "data/processed/retail_sales_clean.parquet"
out_path <- "outputs/model_metrics.json"
dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)

df <- read_parquet(in_path) %>%
  mutate(
    product_category = as.factor(product_category),
    gender = as.factor(gender),
    age_band = as.factor(age_band),
    high_value_basket = as.integer(high_value_basket)
  )

# Deterministic 5-fold stratified split
set.seed(42)
folds <- integer(nrow(df))
for (cls in c(0L, 1L)) {
  idx <- which(df$high_value_basket == cls)
  folds[idx] <- sample(rep(1:5, length.out = length(idx)))
}

oof_probs <- numeric(nrow(df))
for (k in 1:5) {
  train_df <- df[folds != k, ]
  val_df <- df[folds == k, ]
  fit <- glm(
    high_value_basket ~ product_category + gender + age_band + age,
    data = train_df,
    family = binomial()
  )
  oof_probs[folds == k] <- predict(fit, newdata = val_df, type = "response")
}

roc_obj <- roc(response = df$high_value_basket, predictor = oof_probs, quiet = TRUE)
auc_val <- as.numeric(auc(roc_obj))

metrics <- list(
  n_rows = nrow(df),
  target = "high_value_basket_q75_no_price_qty_leakage",
  positive_rate = round(mean(df$high_value_basket), 4),
  threshold_usd = as.numeric(quantile(df$total_amount, 0.75)),
  cv_folds = 5L,
  roc_auc_5fold = round(auc_val, 4)
)

write_json(metrics, out_path, auto_unbox = TRUE, pretty = TRUE)
cat(toJSON(metrics, auto_unbox = TRUE, pretty = TRUE), "\n")