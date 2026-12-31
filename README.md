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

# --- Example 3: multi-year PM2.5 for Campinas/SP, default `"reanalysis"` ----
df_hist <- download_sisam(
  start_date_str        = "01/01/2010",
  end_date_str          = "31/12/2025",
  target_pollutants     = "pm2_5",
  target_municipalities = "Campinas"
)

# --- Example 4: calibrated PM2.5 for Sao Paulo, 2023 ------------------------
df_cal <- download_sisam("01/01/2023", "31/12/2023",
                         target_pollutants = "pm2_5",
                         target_municipalities = "Sao Paulo",
                         product = "calibrated")

# --- Example 5: 2026 data for Acre through the operational forecast ---------
df_2026 <- download_sisam(
  start_date_str    = "01/09/2026",
  end_date_str      = "31/12/2026",
  target_pollutants = "pm2_5",
  target_states     = c("AC"),
  product           = "forecast",
  sleep_sec         = 0.5          # polite pause between daily requests
)

# Clear the cache (e.g., to free up disk space or force a fresh download after an update)
sisam_cache(clear = TRUE)
```

### Rate limiting (`sleep_sec`) & local cache

- **`sleep_sec` (polite pause):** Adds a short delay (in seconds) between daily requests to SISAM/INPE so you don't overwhelm the server or trigger throttling (`HTTP 400`). Increase it (e.g., `1` or `2`) if requests fail in bursts; lower it only for tiny pulls or cached runs.
- **Local cache (`sisam_cache()`):** Responses are saved on disk so repeated queries don't hit INPE again, and interrupted multi-day downloads resume from already-cached days.

**When to use `sisam_cache()`:**
- **Inspecting:** Check cache size/location before or after large historical or `forecast` pulls.
- **Clearing:** Run `sisam_cache(clear = TRUE)` if you want to free disk space, force fresh downloads after an upstream fix, or suspect stale/corrupted entries.


```r
df <- download_sisam(
  start_date_str        = "01/01/2020",
  end_date_str          = "31/12/2025",
  target_pollutants     = c("pm2_5", "pm10"),
  target_municipalities = c("Campinas", "Sao Paulo"),
  target_states         = "SP"
)

# --- Example 6: aggregate the daily series ----------------------------------
df_yearly  <- aggregate_sisam(df, "annual",  stats = c("mean", "max"))

df_monthly <- aggregate_sisam(df, "monthly", target_municipalities = "Campinas",
                           stats = c("mean", "median", "min", "max", "cv"))
                           
# Wide layout: one column per pollutant and statistic (pm2_5_mean, pm10_cv, ...)
df_monthly_wide <- aggregate_sisam(df, "monthly", format = "wide")
                           
df_weekly  <- aggregate_sisam(df, "weekly",  target_pollutants = "pm2_5",
                           stats = "mean")
```

### **Note on epidemiological weeks (`epiweek`):** `sisamR`'s `aggregate_sisam()` supports calendar-based aggregations (`"daily"`, `"weekly"`, `"monthly"`, `"annual"`), not a native `epiweek` option. For epidemiological surveillance workflows in R, compute `epiyear()` and `epiweek()` with `lubridate` on the daily `download_sisam()` output before summarising:


```r
library(dplyr)
library(lubridate)

df_epi_weekly <- df |>
filter(pollutant == "pm2_5") |>
mutate(epi_year = epiyear(date), epi_week = epiweek(date)) |>
group_by(municipality_code, municipality, uf, product, epi_year, epi_week) |>
 summarise(pm2_5_mean = mean(value, na.rm = TRUE), .groups = "drop")
```


```r
# --- Example 7: save and plot with base R -----------------------------------
write.csv(df_monthly, "sisam_campinas_monthly_2020_2025.csv", row.names = FALSE)

dfp <- df[df$pollutant == "pm2_5", ]

plot(dfp$date[dfp$municipality == "São Paulo"],
     dfp$value[dfp$municipality == "São Paulo"],
     type = "l", col = "#e4572e", ylim = range(dfp$value),
     xlab = "Date", ylab = "PM2.5 (µg/m³)", main = "SISAM - 2020 a 2025")
lines(dfp$date[dfp$municipality == "Campinas"],
      dfp$value[dfp$municipality == "Campinas"], col = "#1b6ca8")
legend("topright", c("São Paulo", "Campinas"),
       col = c("#e4572e", "#1b6ca8"), lwd = 1)
```

## 📊 Data structure

### 1. Daily output — `download_sisam()`
Returns a tidy `data.frame` with **one row per municipality, date, and pollutant**:

| Column | Type | Description | Example |
|---|---|---|---|
| `date` | `Date` | Reference day (issue date when `product = "forecast"`) | `2024-08-01` |
| `year` | `integer` | Reference year | `2024` |
| `municipality_code` | `character` | 7-digit IBGE municipality code | `"3550308"` |
| `municipality` | `character` | Municipality name as published by SISAM | `"São Paulo"` |
| `state` | `character` | Full state name | `"São Paulo"` |
| `uf` | `character` | Two-letter state code | `"SP"` |
| `pollutant` | `character` | Short pollutant code (`pm2_5`, `pm10`, `o3`, `no2`, `so2`, `co`) | `"pm2_5"` |
| `pollutant_name` | `character` | Full pollutant name | `"Particulate matter 2.5"` |
| `value` | `numeric` | Daily concentration value | `18.4` |
| `unit` | `character` | Measurement unit (`µg/m³`, or `ppm` for CO) | `"µg/m³"` |
| `product` | `character` | Source product (`reanalysis`, `forecast`, or `calibrated`) | `"reanalysis"` |

---

### 2. Summarised output — `aggregate_sisam()`
Aggregates the daily table by **municipality, pollutant, and time window** (`date_start`, `date_end`, and a readable `period` label such as `2025-W07`, `2025-03`, or `2025`).

- **Always included:** `n_days` (number of days with valid data in that period).
- **Optional statistics:** `mean`, `median`, `min`, `max`, `sd`, and `cv` (coefficient of variation, in %).
- **Layout options:**
  - `format = "long"` *(default)*: keeps one row per municipality, period, and pollutant.
  - `format = "wide"`: creates one column per pollutant and statistic (e.g., `pm2_5_mean`, `pm2_5_cv`, `pm10_mean`), ready for joins or modelling.


### 🧭 Helper functions

Use these small utilities to explore what is available, check the service, and manage your local cache before running large downloads:

| Function | Purpose | Requires internet? |
|---|---|---|
| `sisam_municipalities(state, search)` | List or search the 5,573 Brazilian municipalities and their IBGE codes | No (offline) |
| `sisam_pollutants()` | Check pollutant codes, full names, units, and available products | No (offline) |
| `sisam_coverage(product, municipality)` | Inspect the date coverage published by SISAM for a given product or city | Yes |
| `sisam_status()` | Run a quick health check on the SISAM/INPE service | Yes |
| `sisam_cache(clear)` | View local cache details or clear saved responses (`clear = TRUE`) | No (offline) |


### ⚙️ Good to know

- **Dates & chunking:** Accepts `"DD/MM/YYYY"`, `"YYYY-MM-DD"`, or `Date` objects (inclusive bounds). Long ranges are automatically split into up to 366-day blocks, matching SISAM's per-request limit.
- **Location filters:** States accept codes (`"SP"`) or names (`"Sao Paulo"`); municipalities accept names or 7-digit IBGE codes.
- **Automatic clipping:** Requests beyond a product's published range are clipped with a notice (for example, `reanalysis` stops at `2025-12-31`; use `product = "forecast"` for 2026).
- **Resumable cache:** Responses are stored locally (`sisam_cache()`). Repeated queries skip INPE, and interrupted multi-day downloads resume from already-cached days.
- **Rate limiting & retries:** Requests are paced by `sleep_sec` with backoff retries if SISAM throttles bursts (HTTP 400).
- **Modelled estimates:** Values come from SISAM models (Copernicus Atmosphere Monitoring Service - CAMS, based reanalysis, operational forecast, or station-adjusted calibrated PM2.5), not direct ground-station readings. Because atmospheric models and bias-correction routines can under- or overestimate local peaks (especially during intense biomass-burning episodes), document the `product` and horizon used. See the [SISAM portal](https://data.inpe.br/queimadas/sisam/), INPE technical sheets, and validation studies such as *Revista Brasileira de Epidemiologia* (2024, doi:10.1590/1980-549720240068).

## 🎯 Applications

- **Environmental epidemiology:** Link daily pollutant series to respiratory, cardiovascular, maternal/birth, and mortality outcomes.
- **Fire-smoke exposure:** Combine air-quality data with active-fire records from INPE (see [queimadasR](https://github.com/wtassinari/queimadasR)).
- **Urban & territorial monitoring:** Build municipal indicators, time-series models, and spatial maps across Brazil.
- **Teaching & reproducibility:** Demonstrate automated, transparent environmental data retrieval in R.


### ⚠️ Limitations

- **Modelled estimates, not station readings:** Values come from SISAM models (CAMS-based `reanalysis`, operational `forecast`, and station-adjusted `calibrated` PM2.5), so local accuracy can vary from ground sensors.
- **Reanalysis publication lag:** `reanalysis` trails the calendar by ~6 months (ending `2025-12-31` as of Dec 2026). Use `forecast` for 2026/recent dates, noting that operational forecasts are not consolidated reanalysis.
- **Limited calibration coverage:** `calibrated` PM2.5 is only published for select cities and time windows.
- **Extraction scope & API constraints:** The package only fetches and aggregates published SISAM data; requests are capped at 366-day blocks and may trigger waits/retries under heavy bursts.

## 🙏 Acknowledgements

We thank the National Institute for Space Research (INPE) for developing and
making SISAM data publicly available, and the Copernicus Atmosphere Monitoring
Service (CAMS), whose modelled fields underpin the reanalysis.

## 📚 How to cite

> **Important:** When publishing results derived from `sisamR`, **primarily cite INPE / SISAM** as the data source — the package is only a client for downloading and aggregating published data. Cite `sisamR` alongside it to document software reproducibility.

### 1. Primary data source (INPE / SISAM)

- **ABNT:** INSTITUTO NACIONAL DE PESQUISAS ESPACIAIS (INPE). **Sistema de Informações Ambientais Integrado à Saúde (SISAM)**. São José dos Campos: INPE, [2026]. Disponível em: https://data.inpe.br/queimadas/sisam/. Acesso em: 31 dez. 2026.
- **Description:** National Institute for Space Research (INPE). SISAM — Environmental Health Information System. https://data.inpe.br/queimadas/sisam/
- **BibTeX:**

```bibtex
@misc{inpe_sisam,
  title        = {SISAM: Sistema de Informa{\c{c}}{\~o}es Ambientais Integrado {\`a} Sa{\'u}de},
  author       = {{Instituto Nacional de Pesquisas Espaciais (INPE)}},
  year         = {2026},
  url          = {[https://data.inpe.br/queimadas/sisam/](https://data.inpe.br/queimadas/sisam/)},
  note         = {Programa Queimadas}
}
```

### 2. Software package (`sisamR`)

- **ABNT:** TASSINARI, W. et al. **sisamR**: download of daily air-quality data from SISAM (INPE) in R. Version 0.2.0. Rio de Janeiro: [s.n.], 2026. R package. Available at: https://github.com/wtassinari/sisamR.
- **Description:** Tassinari, W. et al. (2026). sisamR: Download Daily Air Quality Data from SISAM (INPE). R package version 0.2.0. https://github.com/wtassinari/sisamR
- **BibTeX:**

```bibtex
@Manual{sisamR,
  title       = {sisamR: Download Daily Air Quality Data from SISAM (INPE)},
  author      = {Wagner Tassinari and Coauthor Name and Coauthor Name},
  year        = {2026},
  note        = {R package version 0.2.0},
  url         = {[https://github.com/wtassinari/sisamR](https://github.com/wtassinari/sisamR)},
  institution = {Universidade Federal Rural do Rio de Janeiro}
}
```

<p align="center"><img src="sticker_sisamR.png" width="220" alt="sisamR sticker"/></p>
