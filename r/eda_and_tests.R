suppressPackageStartupMessages({
  library(arrow)
  library(dplyr)
  library(readr)
})

in_path <- "data/processed/retail_sales_clean.parquet"
out_dir <- "outputs"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

df <- read_parquet(in_path)

# Category summary
category_summary <- df |>
  group_by(product_category) |>
  summarise(
    transactions = n(),
    revenue = sum(total_amount),
    mean_order = round(mean(total_amount), 2),
    median_order = round(median(total_amount), 2),
    avg_qty = round(mean(quantity), 2),
    high_value_rate = round(mean(high_value_basket), 4),
    .groups = "drop"
  ) |>
  arrange(desc(revenue))

segment_summary <- df |>
  group_by(gender, age_band) |>
  summarise(
    transactions = n(),
    revenue = sum(total_amount),
    median_order = round(median(total_amount), 2),
    high_value_rate = round(mean(high_value_basket), 4),
    .groups = "drop"
  )

# Gender & age band summary
segment_summary <- df |>
  group_by(gender, age_band) |>
  summarise(
    transactions = n(),
    revenue = sum(total_amount),
    median_order = round(median(total_amount), 2),
    high_value_rate = round(mean(high_value_basket), 4),
    .groups = "drop"
  )

# Non-parametric tests (skewed Total Amount: mean $456 vs median $135)
kw_cat <- kruskal.test(total_amount ~ product_category, data = df)
kw_age <- kruskal.test(total_amount ~ age_band, data = df)
wilcox_gender <- wilcox.test(
  total_amount ~ gender,
  data = df
)

test_results <- data.frame(
  test = c(
    "Kruskal-Wallis: total_amount ~ product_category",
    "Kruskal-Wallis: total_amount ~ age_band",
    "Wilcoxon rank-sum: total_amount ~ gender"
  ),
  statistic = c(round(unname(kw_cat$statistic), 4),
                round(unname(kw_age$statistic), 4),
                round(unname(wilcox_gender$statistic), 4)),
  p_value = c(signif(kw_cat$p.value, 4),
              signif(kw_age$p.value, 4),
              signif(wilcox_gender$p.value, 4))
)

write_csv(category_summary, file.path(out_dir, "category_summary.csv"))
write_csv(segment_summary, file.path(out_dir, "segment_summary.csv"))
write_csv(test_results, file.path(out_dir, "hypothesis_tests.csv"))

print(category_summary)
print(test_results)