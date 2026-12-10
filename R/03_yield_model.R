library(tidyverse)
library(httr2)
county_list <- c("Madison", "Jefferson", "Bonneville", "Fremont", "Bingham")


resp <- request("https://quickstats.nass.usda.gov/api/api_GET/") |>
  req_url_query(
    key = Sys.getenv("NASS_KEY"),
    source_desc = "SURVEY",
    commodity_desc = "BARLEY",
    statisticcat_desc = "YIELD",
    agg_level_desc = "COUNTY",
    state_alpha = "ID",
    year__GE = 2020,
    format = "JSON"
  ) |> 
  req_perform()

all_counties <- resp |> resp_body_json() |> pluck("data") |> bind_rows()

View(all_counties)

barley_yields <- all_counties |> 
  filter(
    prodn_practice_desc == "ALL PRODUCTION PRACTICES"
  ) |> 
  mutate(
    county_name = str_to_title(county_name),
    yield = parse_number(Value)
  ) |> 
  filter(
    county_name %in% county_list
  ) |> 
  select(
    county = county_name,
    year,
    yield
  )

# write_csv(barley_yields, "data/nass_barley_yields_east_idaho.csv")




# ---- Build model features from the cached curves ----
# Load from disk so this section runs without hitting NASS or Earth Engine again
barley_yields <- read_csv("data/nass_barley_yields_east_idaho.csv", show_col_types = FALSE)
curves <- read_csv("data/smooth_east_idaho_county_curves_2020_2025.csv", show_col_types = FALSE)

# Grain retention from the crop check: what % of each county-year's mask was
# still barley (21) or spring wheat (23). Kept as a column so we can see if
# noisy county-years (like Bingham's potato rotations) are the outliers.
grain_retention <- read_csv("data/east_idaho_crop_check_2020_2025.csv", show_col_types = FALSE) |>
  filter(code %in% c(21, 23)) |>
  group_by(county, year) |>
  summarise(grain_pct = sum(pct), .groups = "drop")

# Collapse each county-year curve into one row of features.
# start_wk/end_wk = the growing window; end_wk is the forecast cutoff, so the
# model only "sees" weeks a farmer would actually have by then.
# mean instead of sum because cloudy weeks get dropped, and a sum would reward
# county-years that just happened to have more clear weeks.
make_features <- function(curves, start_wk = 8, end_wk = 12) {
  curves |>
    filter(week >= start_wk, week <= end_wk) |>
    group_by(county, year) |>
    summarise(
      peak_ndvi = max(smooth_ndvi),
      mean_ndvi = mean(smooth_ndvi),
      n_weeks   = n(),   # how many clear weeks went into it, for sanity checks
      .groups = "drop"
    ) |>
    mutate(cutoff_wk = end_wk)
}

# inner_join: keep only county-years that have BOTH a curve and a NASS yield
model_data_12 <- make_features(curves, end_wk = 12) |>
  inner_join(barley_yields, by = c("county", "year")) |>
  left_join(grain_retention, by = c("county", "year"))

# Later: same thing with the week 16 cutoff to compare
# model_data_16 <- make_features(curves, end_wk = 16) |> ...


View(model_data_12)
# ---- First look: is there a relationship at all? ----
ggplot(model_data_12, aes(peak_ndvi, yield, color = county)) +
  geom_point(size = 3) +
  geom_text(aes(label = year), vjust = -1, size = 3, show.legend = FALSE) +
  labs(x = "Peak NDVI (weeks 8-12)", y = "Barley yield (bu/ac)")


# ==============Model Time======================

fit_all <- lm(yield ~ mean_ndvi, data = model_data_12)
summary(fit_all)

years <- unique(model_data_12$year)

loyo <- map(years, \(yr) {
  train <- model_data_12 |> filter(year != yr)
  test <- model_data_12 |> filter(year == yr)

  county_avgs <- train |> 
    group_by(county) |> 
    summarise(county_baseline = mean(yield))

  fit <- lm(yield ~ mean_ndvi, data = train)

  test |> 
    left_join(county_avgs, by = "county") |> 
    mutate(
    pred = predict(fit, newdata = test),
    baseline = mean(train$yield)
  )
}) |> list_rbind()


# ==Scoring the Model==

loyo |> summarize(
  rmse_model = sqrt(mean((yield - pred)^2)),
  rmse_baseline = sqrt(mean((yield - baseline)^2)),
  rmse_county = sqrt(mean((yield - county_baseline)^2))
)
