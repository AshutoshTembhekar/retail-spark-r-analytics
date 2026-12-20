suppressPackageStartupMessages({
  library(arrow)
  library(dplyr)
  library(lubridate)
})

raw_path <- "data/raw/retail_sales_dataset.csv"
out_path <- "data/processed/retail_sales_clean.parquet"

df <- read.csv(raw_path, stringsAsFactors = FALSE) |>
  rename(
    transaction_id = Transaction.ID,
    tx_date = Date,
    customer_id = Customer.ID,
    gender = Gender,
    age = Age,
    product_category = Product.Category,
    quantity = Quantity,
    price_per_unit = Price.per.Unit,
    total_amount = Total.Amount
  ) |>
  mutate(
    tx_date = as.Date(tx_date),
    month = floor_date(tx_date, "month"),
    age_band = cut(
      age,
      breaks = c(17, 29, 44, 65),
      labels = c("18-29", "30-44", "45-64")
    ),
    formula_ok = (quantity * price_per_unit) == total_amount,
    high_value_basket = as.integer(
      total_amount >= quantile(total_amount, 0.75, na.rm = TRUE)
    )
  )
stopifnot(all(df$formula_ok))
dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
write_parquet(df, out_path)
message("Wrote ", nrow(df), " rows to ", out_path)