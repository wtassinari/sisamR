#' sisamR: Download Daily Air Quality Data from SISAM (INPE)
#'
#' An R package to download daily surface concentrations of air pollutants
#' (PM2.5, PM10, O3, NO2, SO2 and CO) estimated by SISAM, the Environmental
#' Health Information System of Brazil's National Institute for Space Research
#' (INPE), for any Brazilian municipality.
#'
#' The package follows the single-purpose design of `queimadasR`: one function,
#' [download_sisam()], selects the pollutants, the period and the
#' municipalities and/or states and returns a tidy data frame. Helper
#' functions — [sisam_municipalities()], [sisam_pollutants()],
#' [sisam_coverage()], [sisam_status()] and [sisam_cache()] — only support
#' that extraction. [aggregate_sisam()] is a small secondary helper that
#' summarises the downloaded series by day, week, month or year (mean,
#' median, minimum, maximum and coefficient of variation). No data are
#' simulated: what is returned is what SISAM publishes.
#'
#' SISAM data are modelled estimates. The reanalysis (2010–2025) reconstructs
#' daily concentrations with the CAMS model; the operational forecast (2024
#' onwards, including 2026) is the value issued for each day; and the
#' calibrated PM2.5 adjusts the model to monitoring stations in six capitals.
#'
#' @name sisamR
#' @keywords internal
"_PACKAGE"
