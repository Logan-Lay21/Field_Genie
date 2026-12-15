<div align="center">

# 🌾 FieldGenie

### Forecasting East Idaho barley yield from space

Can in-season Sentinel-2 NDVI predict county barley yields before harvest?

[![Website](https://img.shields.io/badge/website-live-2e7d32?style=for-the-badge)](https://logan-lay21.github.io/Field_Genie/)
[![Poster](https://img.shields.io/badge/poster-PDF-6d4c41?style=for-the-badge)](poster/FieldGenie_poster_24x36.pdf)
[![Blog](https://img.shields.io/badge/blog-4%20posts-1565c0?style=for-the-badge)](https://logan-lay21.github.io/Field_Genie/blog.html)

![R](https://img.shields.io/badge/R-276DC3?logo=r&logoColor=white)
![Google Earth Engine](https://img.shields.io/badge/Google%20Earth%20Engine-4285F4?logo=google&logoColor=white)
![Quarto](https://img.shields.io/badge/Quarto-75AADB?logo=quarto&logoColor=white)
![tidyverse](https://img.shields.io/badge/tidyverse-1A162D?logo=tidyverse&logoColor=white)

**Logan Lay** · DS 499 Senior Project · BYU-Idaho · Fall 2026

</div>

---

![FieldGenie poster](docs/images/poster_web.jpg)

## The short version

Farmers make marketing and input decisions months before harvest, but official yield numbers only show up after the season ends. Satellites photograph every field every few days. If crop greenness (NDVI) tracks final yield, a farmer could get an early read on their season.

FieldGenie turns Sentinel-2 imagery into weekly greenness curves for grain fields in five East Idaho counties (Madison, Jefferson, Bonneville, Fremont, Bingham), then tests how early those curves can forecast county barley yield.

| | |
|---|---|
| **10.9 bu/ac** | typical error on held-out years (week 16 cutoff, July 22) |
| **17% less error** | than just guessing each county's own average (13.1 → 10.9) |
| **34% less error** | than guessing the East Idaho average (16.5 → 10.9) |
| **r = 0.80** | NDVI vs. yield, about +31 bu/ac per +0.1 NDVI |

👉 **Full write-up, figures, and the project story:** [logan-lay21.github.io/Field_Genie](https://logan-lay21.github.io/Field_Genie/)

## How it works

```mermaid
flowchart LR
    A[Sentinel-2<br/>2020-2025] --> B[Cloud mask<br/>+ NDVI]
    B --> C[Prior-year CDL<br/>grain mask]
    C --> D[Weekly county<br/>median]
    D --> E[3-week rolling<br/>median smooth]
    E --> F[Mean NDVI<br/>wk 8 to cutoff]
    F --> G[Linear model<br/>leave-one-year-out CV]
    H[USDA NASS<br/>barley yields] --> G
```

1. **Clean:** mask clouds with Cloud Score+ and compute NDVI for every image
2. **Mask:** keep only last year's grain fields (prior-year USDA Cropland Data Layer), so it works mid-season
3. **Weekly:** weekly median composite averaged over each county, starting April 1
4. **Smooth:** a 3-week rolling median knocks out cloud spikes
5. **Summarize:** mean NDVI from week 8 to the forecast cutoff
6. **Model:** linear regression, scored with leave-one-year-out cross-validation

## Results

<table>
<tr>
<td width="50%"><img src="docs/images/fig3_error_by_cutoff.jpg" alt="Error by forecast cutoff week"></td>
<td width="50%"><img src="docs/images/fig2_ndvi_vs_yield.jpg" alt="Mean NDVI vs barley yield"></td>
</tr>
<tr>
<td><b>When does NDVI start helping?</b> At week 12 it's no better than each county's usual yield. By week 16 (July 22) it beats it, so it's catching good and bad years, not just telling counties apart.</td>
<td><b>Greener means more barley.</b> 22 county-years, R² = 0.65, p &lt; 0.001.</td>
</tr>
<tr>
<td><img src="docs/images/fig1_county_curves.jpg" alt="Weekly NDVI curves by county and year"></td>
<td><img src="docs/images/fig4_grain_retention.jpg" alt="Grain mask retention by county"></td>
</tr>
<tr>
<td><b>Season by season.</b> Smoothed weekly NDVI over each county's grain fields, 2020 to 2025.</td>
<td><b>A catch: crop rotation.</b> Only about 35% of Bingham's mask was still grain the next year (lots of it rotated to potatoes).</td>
</tr>
</table>

| Forecast cutoff | NDVI model | Each county's average | East Idaho average |
|---|---|---|---|
| Week 12 (Jun 24) | 13.3 | 13.1 | 16.5 |
| Week 14 (Jul 8) | 11.9 | 13.1 | 16.5 |
| **Week 16 (Jul 22)** | **10.9** | 13.1 | 16.5 |
| Week 18 (Aug 5) | 12.5 | 13.1 | 16.5 |

<sub>RMSE in bu/ac, leave-one-year-out cross-validation.</sub>

## Repo layout

```
Field_Genie/
├── R/
│   ├── 01_ee_setup.R                  # Earth Engine: cloud mask, NDVI, CDL grain mask, county curves, crop check
│   ├── 02_williams_data_exploration.R # first look at 2019 combine yield-monitor data
│   ├── 03_yield_model.R               # NASS barley yields, features, linear model, leave-one-year-out CV
│   └── 04_poster_figures.R            # poster figures (reads cached CSVs only)
├── figures/                           # exported plots (poster figures in figures/poster/)
├── poster/                            # poster PDF/PPTX/JPG + build_poster.js (pptxgenjs)
├── site/                              # Quarto source for the project website
├── docs/                              # rendered website (served by GitHub Pages)
├── requirements.txt                   # Python deps for rgee / earthengine-api
└── test_field.geojson                 # sample field boundary used while testing
```

## Running it yourself

You'll need R, a [Google Earth Engine](https://earthengine.google.com/) account, and a free [USDA NASS Quick Stats API key](https://quickstats.nass.usda.gov/api).

1. **Python side of rgee:** `pip install -r requirements.txt`, then authenticate Earth Engine.
2. **Environment variables** in `~/.Renviron`:
   ```
   EE_PROJECT=your-earth-engine-project
   NASS_KEY=your-nass-api-key
   ```
3. **Run the scripts in order** from the repo root: `01` pulls the NDVI curves from Earth Engine (slow), `03` fits the model, `04` makes the figures.
4. **Rebuild the site:** `cd site && quarto render` (outputs to `docs/`).

## Data sources

- [Sentinel-2 Surface Reflectance](https://developers.google.com/earth-engine/datasets/catalog/COPERNICUS_S2_SR_HARMONIZED) via Google Earth Engine
- [Cloud Score+](https://developers.google.com/earth-engine/datasets/catalog/GOOGLE_CLOUD_SCORE_PLUS_V1_S2_HARMONIZED) for cloud masking
- [USDA Cropland Data Layer](https://www.nass.usda.gov/Research_and_Science/Cropland/SARS1a.php) for the small-grain mask (barley + spring wheat)
- [USDA NASS Quick Stats](https://quickstats.nass.usda.gov/) county barley yields

## Limitations and what's next

- **Small sample:** 22 county-years, since NASS skips some counties in some years.
- **Optimistic cutoff:** week 16 was the best of 4 cutoffs tried, so 10.9 bu/ac is a little optimistic.
- **One predictor:** a single NDVI summary and a straight line. Lots of room for better features.
- **Next up:** the FieldGenie app (draw a field, see its NDVI curve vs. past seasons and a yield range), checked against 2019 yield-monitor data.

---

<div align="center">
<sub>Built for DS 499 at BYU-Idaho · Fall 2026</sub>
</div>
