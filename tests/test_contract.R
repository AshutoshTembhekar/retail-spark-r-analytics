suppressPackageStartupMessages({
  library(arrow)
  library(testthat)
})

test_that("processed parquet satisfies data contract", {
  path <- if (file.exists("data/processed/retail_sales_clean.parquet")) {
    "data/processed/retail_sales_clean.parquet"
  } else {
    "../data/processed/retail_sales_clean.parquet"
  }
  expect_true(file.exists(path))
  df <- read_parquet(path)

  expect_equal(nrow(df), 1000L)
  expect_true(all(c(
    "transaction_id", "tx_date", "customer_id", "gender",
    "age", "product_category", "quantity", "price_per_unit",
    "total_amount", "high_value_basket"
  ) %in% names(df)))
  expect_equal(sum(is.na(df)), 0L)
  expect_true(all(df$quantity * df$price_per_unit == df$total_amount))
  expect_true(all(df$high_value_basket %in% c(0L, 1L)))
})