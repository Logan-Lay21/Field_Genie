# Poster figures for FieldGenie (DS 499)
# Reads only cached CSVs, so no Earth Engine or NASS calls happen here.
# Figures are sized in inches to match their spot on the 48 x 36 in poster,
# so base_size in points is the real printed font size.

library(tidyverse)

dir.create("figures/poster", showWarnings = FALSE)

# ---- data ----
barley_yields <- read_csv("data/nass_barley_yields_east_idaho.csv", show_col_types = FALSE)
curves <- read_csv("data/smooth_east_idaho_county_curves_2020_2025.csv", show_col_types = FALSE)
crop_check <- read_csv("data/east_idaho_crop_check_2020_2025.csv", show_col_types = FALSE)

# Same feature builder as 03_yield_model.R
make_features <- function(curves, start_wk = 8, end_wk = 12) {
  curves |>
    filter(week >= start_wk, week <= end_wk) |>
    group_by(county, year) |>
    summarise(
      peak_ndvi = max(smooth_ndvi),
      mean_ndvi = mean(smooth_ndvi),
      n_weeks   = n(),
      .groups = "drop"
    ) |>
    mutate(cutoff_wk = end_wk)
}

# Leave-one-year-out CV: returns RMSE for the NDVI model and both baselines
loyo_rmse <- function(d) {
  map(unique(d$year), \(yr) {
    train <- filter(d, year != yr)
    test  <- filter(d, year == yr)
    county_avgs <- train |> group_by(county) |> summarise(county_baseline = mean(yield))
    fit <- lm(yield ~ mean_ndvi, data = train)
    test |>
      left_join(county_avgs, by = "county") |>
      mutate(pred = predict(fit, newdata = test), baseline = mean(train$yield))
  }) |>
    list_rbind() |>
    summarise(
      `NDVI model`              = sqrt(mean((yield - pred)^2)),
      `Each county's average`   = sqrt(mean((yield - county_baseline)^2)),
      `East Idaho average`      = sqrt(mean((yield - baseline)^2))
    )
}

# ---- shared look ----
# Validated categorical palette (colorblind-safe), fixed county order
county_order  <- c("Madison", "Jefferson", "Bonneville", "Fremont", "Bingham")
county_colors <- setNames(c("#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac"), county_order)
county_shapes <- setNames(c(16, 17, 15, 18, 8), county_order)
ink   <- "#1f2a1f"
muted <- "#6b6b6b"
grid  <- "#e7e7e7"
accent <- "#2C5F2D"   # poster forest green

theme_poster <- function(base = 26) {
  theme_minimal(base_size = base) +
    theme(
      text             = element_text(color = ink),
      axis.text        = element_text(color = muted),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(color = grid, linewidth = 0.4),
      legend.position  = "top",
      legend.title     = element_blank(),
      strip.text       = element_text(face = "bold", size = base),
      plot.margin      = margin(10, 20, 10, 10)
    )
}

save_fig <- function(p, name, w, h) {
  ggsave(file.path("figures/poster", name), p, width = w, height = h, dpi = 300, bg = "white")
}

# ---- Fig 1: smoothed county curves, one panel per year ----
# Shaded band = the weeks the model uses (8 through the week 16 cutoff)
fig1 <- curves |>
  mutate(county = factor(county, county_order)) |>
  filter(week <= 30) |>
  ggplot(aes(week, smooth_ndvi, color = county)) +
  annotate("rect", xmin = 8, xmax = 16, ymin = -Inf, ymax = Inf, fill = accent, alpha = 0.08) +
  geom_line(linewidth = 1.1) +
  facet_wrap(~ year, nrow = 2) +
  scale_color_manual(values = county_colors) +
  scale_x_continuous(breaks = c(0, 8, 16, 24), labels = c("Apr 1", "May 27", "Jul 22", "Sep 16")) +
  labs(x = NULL, y = "Smoothed NDVI") +
  guides(color = guide_legend(nrow = 1, override.aes = list(linewidth = 3))) +
  theme_poster(24)
save_fig(fig1, "fig1_county_curves.png", 14.5, 9.5)

# ---- Fig 2: NDVI (weeks 8-16) vs NASS barley yield ----
model_16 <- make_features(curves, end_wk = 16) |>
  inner_join(barley_yields, by = c("county", "year")) |>
  mutate(county = factor(county, county_order))

fit16 <- lm(yield ~ mean_ndvi, data = model_16)
r16   <- cor(model_16$mean_ndvi, model_16$yield)

fig2 <- ggplot(model_16, aes(mean_ndvi, yield)) +
  geom_smooth(method = "lm", formula = y ~ x, color = ink, fill = "grey80", linewidth = 1) +
  geom_point(aes(color = county, shape = county), size = 6) +
  scale_color_manual(values = county_colors) +
  scale_shape_manual(values = county_shapes) +
  annotate("text", x = min(model_16$mean_ndvi), y = max(model_16$yield),
           hjust = 0, vjust = 1, size = 9, color = ink,
           label = sprintf("r = %.2f   n = %d county-years", r16, nrow(model_16))) +
  labs(x = "Mean NDVI, late May to late July (weeks 8-16)", y = "NASS barley yield (bu/ac)") +
  guides(color = guide_legend(nrow = 1), shape = guide_legend(nrow = 1)) +
  theme_poster(26)
save_fig(fig2, "fig2_ndvi_vs_yield.png", 14.5, 10)

# ---- Fig 3: does waiting longer help? LOYO error by cutoff week ----
cutoffs <- c(12, 14, 16, 18)
cutoff_dates <- c("12\nJun 24", "14\nJul 8", "16\nJul 22", "18\nAug 5")

rmse_tbl <- map(cutoffs, \(wk) {
  make_features(curves, end_wk = wk) |>
    inner_join(barley_yields, by = c("county", "year")) |>
    loyo_rmse() |>
    mutate(cutoff_wk = wk)
}) |>
  list_rbind() |>
  pivot_longer(-cutoff_wk, names_to = "approach", values_to = "rmse")

write_csv(rmse_tbl, "data/loyo_rmse_by_cutoff.csv")

model_line <- filter(rmse_tbl, approach == "NDVI model")
refs <- rmse_tbl |> filter(approach != "NDVI model") |> distinct(approach, rmse)

fig3 <- ggplot() +
  geom_hline(data = refs, aes(yintercept = rmse), linetype = "dashed", color = muted, linewidth = 0.9) +
  geom_text(data = refs, aes(x = 18.2, y = rmse, label = paste0(approach, "  ", round(rmse, 1))),
            hjust = 1, vjust = -0.6, size = 7.5, color = muted) +
  geom_line(data = model_line, aes(cutoff_wk, rmse), color = accent, linewidth = 1.6) +
  geom_point(data = model_line, aes(cutoff_wk, rmse), color = accent, size = 6) +
  geom_text(data = model_line, aes(cutoff_wk, rmse, label = round(rmse, 1)),
            vjust = 1.9, size = 8, color = ink, fontface = "bold") +
  scale_x_continuous(breaks = cutoffs, labels = cutoff_dates, limits = c(11.6, 18.4)) +
  scale_y_continuous(limits = c(8, 18), breaks = seq(8, 18, 2)) +
  labs(x = "Forecast cutoff (week, date)", y = "Prediction error, RMSE (bu/ac)") +
  theme_poster(26)
save_fig(fig3, "fig3_error_by_cutoff.png", 14.5, 8.5)

# ---- Fig 4: how much of last year's grain mask was still grain? ----
retention <- crop_check |>
  filter(code %in% c(21, 23)) |>
  group_by(county, year) |>
  summarise(grain_pct = sum(pct), .groups = "drop") |>
  mutate(county = factor(county, rev(county_order)))

retention_avg <- retention |>
  group_by(county) |>
  summarise(label_x = max(grain_pct), grain_pct = mean(grain_pct))

# Light bar + dark dots so the per-year dots stay visible; label sits past the
# highest dot so it never collides with one
fig4 <- ggplot(retention_avg, aes(grain_pct, county)) +
  geom_col(fill = "#97BC62", width = 0.6) +
  geom_point(data = retention, color = ink, alpha = 0.7, size = 4) +
  geom_text(aes(x = label_x + 3, label = paste0(round(grain_pct), "%")),
            hjust = 0, size = 8, color = ink, fontface = "bold") +
  scale_x_continuous(limits = c(0, 100), labels = \(x) paste0(x, "%")) +
  labs(x = "Masked pixels still barley or spring wheat (bar = mean, dots = years)", y = NULL) +
  theme_poster(24) +
  theme(panel.grid.major.y = element_blank())
save_fig(fig4, "fig4_grain_retention.png", 14.5, 6.5)

# ---- numbers quoted on the poster ----
print(summary(fit16))
print(rmse_tbl, n = Inf)
print(retention_avg)
