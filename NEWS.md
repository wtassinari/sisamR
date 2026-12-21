# sisamR 0.2.0

This is a redesign around a single extraction function, in the style of
[queimadasR](https://github.com/wtassinari/queimadasR).

## Breaking changes

* `download_sisam()` is now the main (and only downloading) function:
  pollutants, period and municipalities and/or states in one call.
* `sisam_serie()`, `sisam_media()`, `sisam_previsao()`, `sisam_plot()`,
  `sisam_exportar()`, `sisam_poluentes()` and `sisam_periodo_disponivel()`
  were removed. Aggregation is now done by the new secondary helper
  `aggregate_sisam()`; plotting and export use base R or your preferred
  tools.
* The municipality dataset is now `sisam_municipalities` (English column
  names: `code`, `municipality`, `state`, `uf`).

## New features

* `download_sisam()`: pollutants, period and municipalities and/or states in
  one call. Whole states are accepted (`target_states = "SP"`).
* New `product` argument: `"reanalysis"` (2010-2025), `"forecast"`
  (2024 onwards, including 2026) and `"calibrated"` (PM2.5 for six capitals).
* `forecast_day` to choose the forecast horizon (0 to 5 days).
* Periods are split automatically into 366-day blocks (SISAM's limit) and
  clipped to the product coverage with a clear message.
* `aggregate_sisam()`: daily, weekly, monthly or annual summaries of one or
  more pollutants, municipalities and/or states, with mean, median, minimum,
  maximum, standard deviation and coefficient of variation, in long or wide
  layout.
* `sisam_municipalities()`, `sisam_pollutants()` and `sisam_coverage()` helpers.
* Local cache (`sisam_cache()`) shared by all downloads; error responses are
  never cached.
* English documentation, README and vignette, with a package logo.

## Fixes

* HTTP failures are retried with exponential backoff (400, 429, 5xx); when
  SISAM throttles a burst of forecast requests, the package waits and retries,
  and an interrupted download resumes from the cache.
