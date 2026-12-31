# sisamR <img src="man/figures/logo.png" align="right" height="160" alt="sisamR logo" />

[![R](https://img.shields.io/badge/R-%E2%89%A54.1-blue)](https://www.r-project.org/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Version](https://img.shields.io/badge/version-0.2.0-orange)](NEWS.md)
[![Tests](https://img.shields.io/badge/tests-130%20passing-brightgreen)](#)

**sisamR** downloads daily air-quality data from **SISAM** — the Environmental Health Information System of Brazil's National Institute for Space Research (INPE). It returns a tidy data frame for any Brazilian municipality (one row per municipality, date, and pollutant), ready for plotting, modelling, or export.

The package does one thing: **extraction**. As in
[queimadasR](https://github.com/wtassinari/queimadasR), a single main
function, `download_sisam()`, takes the pollutants, the period and the
geographic scope and returns the data. A small secondary helper,
`aggregate_sisam()`, summarises the downloaded series by day, week, month or
year. No data are simulated: what is returned is what SISAM publishes.

🔗 SISAM portal: [data.inpe.br/queimadas/sisam](https://data.inpe.br/queimadas/sisam/)

## 🗂️ What you can download

| Product | Period (Dec 2026) | Pollutants | Coverage | Best for |
|---|---|---|---|---|
| `"reanalysis"` *(default)* | 2010-01-01 → 2025-12-31 | All six | All 5,571 municipalities | Historical studies (~6-month lag) |
| `"forecast"` | 2024-01-01 → today + 5 days | All six | All 5,571 municipalities | **2026** and recent dates (`forecast_day = 0`) |
| `"calibrated"` | 2015 → 2025 *(varies by city)* | PM2.5 only | 6 selected cities | Local accuracy (station-adjusted) |

Pollutants: `pm2_5`, `pm10`, `o3`, `no2`, `so2` (µg/m³) and `co` (ppm).

#### Choosing the right `product`

In `download_sisam()`, the `product` argument defines which SISAM data source you want to retrieve:

- **`"reanalysis"` (default — best for historical studies):**  
  A consistent, long-term historical series (2010–2025) covering all six pollutants (`pm2_5`, `pm10`, `o3`, `no2`, `so2`, and `co`). It is built as a CAMS-based atmospheric reconstruction and validated before publication. Because of this processing, there is a **~6-month publication lag**, which is why 2026 is not available here yet.

- **`"forecast"` (best for 2026 and recent dates):**  
  INPE's operational daily air-quality forecast, stored day by day from 2024 up to **today + 5 days** for all six pollutants and all 5,571 Brazilian municipalities. Setting `forecast_day = 0` retrieves the value issued for that exact day. Use this option when you need **2026 data**, keeping in mind that operational forecasts are methodologically different from consolidated reanalysis.

- **`"calibrated"` (best for local accuracy on PM2.5):**  
  PM2.5 estimates statistically adjusted using local ground-monitoring stations. It offers improved local accuracy, but is limited to specific cities and periods: São Paulo and Rio de Janeiro (2015–2025), Belo Horizonte (2019–2024), Brasília (2024–2025), and São Luís and Vitória (2023–2024).

## 📦 Installation

```r
# Install remotes (if necessary)
install.packages("remotes")

# From GitHub
remotes::install_github("wtassinari/sisamR", force = TRUE)

# Or locally from the .tar.gz file
install.packages("sisamR_0.2.0.tar.gz", repos = NULL, type = "source")
```

## 🚀 Basic usage flow

1. Check the municipality names and codes with `sisam_municipalities()`
2. Download the data with `download_sisam()`
3. Summarise with `aggregate_sisam()` (optional) and analyse, plot or export

```r
library(sisamR)

# --- Example 1: PM2.5 and PM10 for two municipalities, one month ------------
df_sp <- download_sisam(
  start_date_str        = "01/08/2024",
  end_date_str          = "31/08/2024",
  target_pollutants     = c("pm2_5", "pm10"),
  target_municipalities = c("Sao Paulo", "Campinas"),
  target_states         = "SP"
)
head(df_sp)

# --- Example 2: a whole state (AC), all pollutants, June 2024 ---------------
df_ac_all <- download_sisam("01/06/2024", "30/06/2024", target_states = "AC")

# --- Example 3: multi-year reanalysis, automatically split in 366-day blocks -
df_hist <- download_sisam(
  start_date_str        = "01/01/2010",
  end_date_str          = "31/12/2025",
  target_pollutants     = "pm2_5",
  target_municipalities = "Campinas"
)

# --- Example 4: 2026 data through the operational forecast ------------------
df_2026 <- download_sisam(
  start_date_str    = "01/01/2026",
  end_date_str      = "31/12/2026",
  target_pollutants = "pm2_5",
  target_states     = c("SP", "RJ"),
  product           = "forecast",
  sleep_sec         = 0.5          # polite pause between daily requests
)

# --- Example 5: calibrated PM2.5 for Sao Paulo, 2023 ------------------------
df_cal <- download_sisam("01/01/2023", "31/12/2023",
                         target_pollutants = "pm2_5",
                         target_municipalities = "Sao Paulo",
                         product = "calibrated")

# --- Example 6: aggregate the daily series ----------------------------------
monthly <- aggregate_sisam(df_2026, "monthly", target_municipalities = "Campinas",
                           stats = c("mean", "median", "min", "max", "cv"))
weekly  <- aggregate_sisam(df_2026, "weekly",  target_pollutants = "pm2_5",
                           stats = "mean")
yearly  <- aggregate_sisam(df_2026, "annual",  stats = c("mean", "max"))

# Wide layout: one column per pollutant and statistic (pm2_5_mean, pm10_cv, ...)
wide <- aggregate_sisam(df_sp, "monthly", format = "wide")

# --- Example 7: save and plot with base R -----------------------------------
write.csv(df_sp, "sisam_SP_aug2024.csv", row.names = FALSE)

dfp <- df_sp[df_sp$pollutant == "pm2_5", ]
plot(dfp$date[dfp$municipality == "São Paulo"],
     dfp$value[dfp$municipality == "São Paulo"],
     type = "l", col = "#e4572e", ylim = range(dfp$value),
     xlab = "Date", ylab = "PM2.5 (µg/m³)", main = "SISAM reanalysis — August 2024")
lines(dfp$date[dfp$municipality == "Campinas"],
      dfp$value[dfp$municipality == "Campinas"], col = "#1b6ca8")
legend("topright", c("São Paulo", "Campinas"),
       col = c("#e4572e", "#1b6ca8"), lwd = 1)
```

## 📊 Data structure

`download_sisam()` returns a `data.frame` with one row per municipality,
date and pollutant:

| Column | Type | Description |
|---|---|---|
| `date` | Date | Reference day (forecast issue date for `product = "forecast"`) |
| `year` | integer | Reference year |
| `municipality_code` | character | IBGE municipality code (7 digits) |
| `municipality` | character | Municipality name, as in SISAM |
| `state` | character | State name |
| `uf` | character | Two-letter state code |
| `pollutant` | character | `pm2_5`, `pm10`, `o3`, `no2`, `so2` or `co` |
| `pollutant_name` | character | Full pollutant name |
| `value` | numeric | Daily concentration |
| `unit` | character | `µg/m³`, or `ppm` for CO |
| `product` | character | `reanalysis`, `forecast` or `calibrated` |

`aggregate_sisam()` returns, per municipality, pollutant and period
(`date_start`, `date_end`, `period` such as `2025-W07`, `2025-03` or `2025`):
`n_days` (days with data) plus the requested statistics — `mean`, `median`,
`min`, `max`, `sd` and `cv` (coefficient of variation, %). With
`format = "wide"`, each pollutant gets its own columns (`pm2_5_mean`,
`pm2_5_cv`, ...).

### 🧭 Helper functions

| Function | Purpose |
|---|---|
| `sisam_municipalities(state, search)` | List/search the 5,573 municipalities (offline) |
| `sisam_pollutants()` | Pollutant codes, names, units and products |
| `sisam_coverage(product, municipality)` | Coverage period published by SISAM |
| `sisam_status()` | Quick check of the SISAM service |
| `sisam_cache(clear)` | Show or clear the local cache |

### ⚙️ Good to know

- **Dates** use `"DD/MM/YYYY"` (also `"YYYY-MM-DD"` or `Date` objects). The
  period is inclusive and is split automatically into 366-day blocks, the
  maximum SISAM accepts per request.
- **States** accept codes (`"SP"`) or names (`"Sao Paulo"`); municipalities
  accept names or IBGE codes.
- **Coverage** is clipped automatically with a clear message — e.g. a period
  ending in 2026 on the reanalysis stops at 2025-12-31. Use
  `product = "forecast"` for 2026.
- **Cache**: every response is saved on disk (see `sisam_cache()`), so
  repeating a request does not hit INPE again. If a long forecast download is
  interrupted, run it again: cached days are skipped.
- **Politeness**: requests are spaced by `sleep_sec` and retried with backoff.
  When SISAM throttles a burst of requests (HTTP 400), the package waits and
  retries.
- **Nature of the data**: SISAM values are model estimates (CAMS-based
  reanalysis, operational forecast, calibrated PM2.5), not station
  measurements.

## 🎯 Applications

- Environmental health studies of air pollution (respiratory and
  cardiovascular outcomes, birth outcomes, mortality)
- Fire-smoke exposure assessment linked to INPE fire data (see
  [queimadasR](https://github.com/wtassinari/queimadasR))
- Urban health indicators and time-series or spatial analysis for all
  Brazilian municipalities
- Teaching reproducible data access in R

### ⚠️ Limitations
- **Modelled estimates, not station data:** Values come from SISAM (CAMS-based `reanalysis`, operational `forecast`, and station-adjusted `calibrated` PM2.5), so spatial/local accuracy varies.
- **Publication lag:** `reanalysis` has a ~6-month delay (e.g., `2025-12-31` in Dec 2026); use `forecast` for recent/2026 dates, knowing it is operational forecast data rather than consolidated reanalysis.
- **Uneven calibration coverage:** `calibrated` PM2.5 is only available for select cities and periods.
- **Extraction scope and API limits:** The package only downloads and aggregates published data; requests are split into 366-day blocks and may face throttling/retries on bursts.

## 🙏 Acknowledgements

We thank the National Institute for Space Research (INPE) for developing and
making SISAM data publicly available, and the Copernicus Atmosphere Monitoring
Service (CAMS), whose modelled fields underpin the reanalysis.

## 📚 How to cite the package

### ABNT format

TASSINARI, W. **sisamR**: download of daily air-quality data from SISAM (INPE)
in R. Version 0.2.0. Rio de Janeiro: [s.n.], 2026. R package.
Available at: https://github.com/wtassinari/sisamR.

### Description

Wagner Tassinari. (2026). sisamR: Download Daily Air Quality Data from SISAM
(INPE). R package version 0.2.0. https://github.com/wtassinari/sisamR

### BibTeX format

```bibtex
@Manual{sisamR,
  title       = {sisamR: Download Daily Air Quality Data from SISAM (INPE)},
  author      = {Wagner Tassinari},
  year        = {2026},
  note        = {R package version 0.2.0},
  url         = {https://github.com/wtassinari/sisamR},
  institution = {Universidade Federal Rural do Rio de Janeiro}
}
```

<p align="center"><img src="sticker_sisamR.png" width="220" alt="sisamR sticker"/></p>
