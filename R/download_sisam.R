#' Download Daily Air Quality Data from SISAM (INPE)
#'
#' Downloads daily surface concentrations of air pollutants for Brazilian
#' municipalities from the SISAM platform (Environmental Health Information
#' System) of the National Institute for Space Research (INPE). The user
#' chooses the pollutants, the period and the geographic scope — whole states,
#' selected municipalities, or both — and receives one tidy data frame with one
#' row per municipality, date and pollutant.
#'
#' @param start_date_str Start date of the period, `"DD/MM/YYYY"` (or
#'   `"YYYY-MM-DD"` or a `Date`).
#' @param end_date_str End date of the period, same formats. The period is
#'   inclusive at both ends and is split internally into blocks of at most 366
#'   days, the limit accepted by SISAM.
#' @param target_pollutants Character vector of pollutants: `"pm2_5"`, `"pm10"`,
#'   `"o3"`, `"no2"`, `"so2"`, `"co"`. `NULL` (default) or `"ALL"` downloads all
#'   six. Aliases such as `"pm25"`, `"pm2.5"`, `"MP10"` or `"ozone"` are accepted.
#' @param target_states Character vector of states, as two-letter codes
#'   (`"SP"`, `"RJ"`) or names (`"SAO PAULO"`, `"Rio de Janeiro"`). All
#'   municipalities of these states are downloaded.
#' @param target_municipalities Character vector of municipality names or IBGE
#'   codes. Can be combined with `target_states`, which then acts as a filter.
#' @param product Data product: `"reanalysis"` (default; historical series,
#'   2010-01-01 to 2025-12-31), `"forecast"` (operational daily forecast,
#'   2024-01-01 onwards, including 2026) or `"calibrated"` (PM2.5 calibrated
#'   against monitoring stations, 2015-2025, limited to six capitals).
#' @param forecast_day For `product = "forecast"`, the forecast horizon in days
#'   (0 = same day, up to 5). Only useful for dates near the present.
#' @param timeout Timeout in seconds for each HTTP request (default 300).
#' @param sleep_sec Pause in seconds between requests, to be gentle with the
#'   INPE servers (default 0.3).
#' @param use_cache Logical. Reuse responses already saved on disk (see
#'   [sisam_cache()]).
#' @param cache_dir Cache directory. Defaults to
#'   `tools::R_user_dir("sisamR", "cache")`.
#' @param clip_to_coverage Logical. If `TRUE` (default), silently clips the
#'   period to the SISAM coverage with a message; if `FALSE`, stops with an
#'   error when part of the period is outside the coverage.
#' @param show_progress Logical. Prints a short header, per-municipality
#'   progress and a download summary (default `TRUE`).
#'
#' @return A data frame with columns:
#' \describe{
#'   \item{`date`}{`Date`. Reference day (forecast issue date for
#'     `product = "forecast"`).}
#'   \item{`year`}{Integer reference year.}
#'   \item{`municipality_code`}{IBGE municipality code (7 digits, character).}
#'   \item{`municipality`}{Municipality name.}
#'   \item{`state`}{State name.}
#'   \item{`uf`}{Two-letter state code.}
#'   \item{`pollutant`}{Pollutant code (`pm2_5`, `pm10`, `o3`, `no2`, `so2`, `co`).}
#'   \item{`pollutant_name`}{Human-readable pollutant name.}
#'   \item{`value`}{Daily concentration, `NA` when not available.}
#'   \item{`unit`}{`µg/m³` for all pollutants except CO (`ppm`).}
#'   \item{`product`}{`reanalysis`, `forecast` or `calibrated`.}
#' }
#'
#' @details
#' SISAM values are **model estimates**, not station measurements: the
#' reanalysis is a CAMS-based reconstruction, and the calibrated product
#' adjusts PM2.5 to local observations in selected capitals.
#'
#' \strong{Coverage.} The reanalysis covers 2010-01-01 to 2025-12-31 with an
#' approximate 6-month delay, so 2026 is not yet part of it. For 2026 use
#' `product = "forecast"`: SISAM keeps the operational forecast issued for each
#' day (horizon 0) from 2024 onwards, and `download_sisam()` reads one JSON per
#' day. The calibrated reanalysis exists only for PM2.5 in São Paulo and Rio de
#' Janeiro (2015-2025), Belo Horizonte (2019-2024), Brasília (2024-2025),
#' São Luís and Vitória (2023-2024). See [sisam_coverage()].
#'
#' \strong{Requests.} For the reanalysis, one page is requested per
#' municipality, pollutant and 366-day block. For the forecast, one request per
#' day and pollutant returns all municipalities at once, which is filtered
#' locally — so a year of forecast data costs about 365 requests per pollutant.
#' When SISAM throttles a burst of requests (HTTP 400), the package waits and
#' retries; each successful day is cached, so an interrupted call can simply
#' be run again and continues where it stopped. A `sleep_sec` of 0.5 to 1 is a
#' polite choice for long forecast periods.
#'
#' @seealso [aggregate_sisam()] for weekly, monthly and annual summaries;
#'   [sisam_municipalities()], [sisam_pollutants()], [sisam_coverage()],
#'   [sisam_status()]
#'
#' @examples
#' \dontrun{
#' # --- Example 1: PM2.5 and PM10 for the state of Sao Paulo, August 2024 ----
#' df_sp <- download_sisam(
#'   start_date_str    = "01/08/2024",
#'   end_date_str      = "31/08/2024",
#'   target_pollutants = c("pm2_5", "pm10"),
#'   target_states     = "SP"
#' )
#'
#' # --- Example 2: all pollutants for two municipalities, one month ----------
#' df_rj <- download_sisam(
#'   start_date_str         = "01/06/2024",
#'   end_date_str           = "30/06/2024",
#'   target_municipalities  = c("Niteroi", "Rio de Janeiro"),
#'   target_states          = "RJ"
#' )
#'
#' # --- Example 3: multi-year reanalysis (2010-2025) of Campinas ---------------
#' df_hist <- download_sisam(
#'   start_date_str         = "01/01/2010",
#'   end_date_str           = "31/12/2025",
#'   target_pollutants      = "pm2_5",
#'   target_municipalities  = "Campinas"
#' )
#'
#' # --- Example 4: 2026 data via the operational forecast --------------------
#' df_2026 <- download_sisam(
#'   start_date_str         = "01/03/2026",
#'   end_date_str           = "31/03/2026",
#'   target_pollutants      = c("pm2_5", "o3"),
#'   target_states          = c("SP", "RJ"),
#'   product                = "forecast"
#' )
#'
#' # --- Example 5: calibrated PM2.5 for Sao Paulo, 2023 ----------------------
#' df_cal <- download_sisam(
#'   start_date_str         = "01/01/2023",
#'   end_date_str           = "31/12/2023",
#'   target_municipalities  = "Sao Paulo",
#'   product                = "calibrated"
#' )
#'
#' # Save to CSV
#' write.csv(df_sp, "sisam_SP_aug2024.csv", row.names = FALSE)
#' }
#'
#' @export
download_sisam <- function(start_date_str, end_date_str,
                           target_pollutants = NULL,
                           target_states = NULL,
                           target_municipalities = NULL,
                           product = c("reanalysis", "forecast", "calibrated"),
                           forecast_day = 0,
                           timeout = 300,
                           sleep_sec = 0.3,
                           use_cache = TRUE,
                           cache_dir = NULL,
                           clip_to_coverage = TRUE,
                           show_progress = TRUE) {
  product <- match.arg(product)
  start <- .parse_date(start_date_str, "start_date_str")
  end <- .parse_date(end_date_str, "end_date_str")
  if (end < start) {
    stop("`end_date_str` (", .date_br(end), ") is earlier than ",
         "`start_date_str` (", .date_br(start), ").", call. = FALSE)
  }

  pollutants <- .resolve_pollutants(target_pollutants)
  if (identical(product, "calibrated")) {
    if (!identical(pollutants, "pm2_5")) {
      stop("The calibrated reanalysis is only available for PM2.5. ",
           "Use `target_pollutants = \"pm2_5\"`.", call. = FALSE)
    }
  }
  if (identical(product, "forecast")) {
    if (!is.numeric(forecast_day) || length(forecast_day) != 1 ||
        is.na(forecast_day) || forecast_day < 0 || forecast_day > 5 ||
        forecast_day != round(forecast_day)) {
      stop("`forecast_day` must be an integer between 0 and 5.", call. = FALSE)
    }
    forecast_day <- as.integer(forecast_day)
  }

  cov <- .product_bounds(product)
  max_date <- if (identical(product, "forecast")) {
    Sys.Date() + forecast_day
  } else {
    cov$end
  }
  if (start > max_date || end < cov$start) {
    stop("No SISAM ", product, " data between ", .date_br(start), " and ",
         .date_br(end), ". Available: ", .date_br(cov$start), " to ",
         .date_br(max_date), ".", call. = FALSE)
  }
  if (start < cov$start || end > max_date) {
    msg <- paste0("Period clipped to SISAM ", product, " coverage: ",
                  .date_br(max(start, cov$start)), " to ",
                  .date_br(min(end, max_date)), ".")
    if (!isTRUE(clip_to_coverage)) stop(msg, call. = FALSE)
    if (isTRUE(show_progress)) cat("Note:", msg, "\n")
    start <- max(start, cov$start)
    end <- min(end, max_date)
  }

  # Geographic scope
  all_brazil <- is.null(target_municipalities) && is.null(target_states)
  if (all_brazil && !identical(product, "forecast")) {
    stop("For `product = \"", product, "\"` please set `target_states` and/or ",
         "`target_municipalities`: downloading all 5,573 municipalities ",
         "individually is not supported. (The forecast product can be ",
         "downloaded for all of Brazil.)", call. = FALSE)
  }
  mun <- if (all_brazil) NULL else {
    .resolve_municipalities(target_municipalities, target_states)
  }
  if (identical(product, "calibrated")) {
    mun <- .calibrated_windows(mun, start, end, show_progress)
    if (nrow(mun) == 0) {
      stop("No selected municipality has calibrated PM2.5 between ",
           .date_br(start), " and ", .date_br(end), ".", call. = FALSE)
    }
  }

  if (isTRUE(show_progress)) {
    cat("\n=== DOWNLOADING SISAM DATA ===\n")
    cat("Product:", product, "\n")
    cat("Filter period:", .date_br(start), "to", .date_br(end), "\n")
    cat("Pollutants:", paste(pollutants, collapse = ", "), "\n")
    if (!is.null(target_states)) {
      cat("States:", paste(.resolve_states(target_states), collapse = ", "), "\n")
    }
    cat("Municipalities:",
        if (all_brazil) "ALL (Brazil)" else
          paste0(nrow(mun), " (", paste(utils::head(mun$municipality, 10),
                                        collapse = ", "),
                 if (nrow(mun) > 10) ", ..." else "", ")"), "\n")
    cat("Timeout:", timeout, "seconds | pause:", sleep_sec, "s\n")
  }

  parts <- switch(
    product,
    reanalysis = .dl_reanalysis(mun, pollutants, start, end, timeout,
                                sleep_sec, use_cache, cache_dir, show_progress),
    calibrated = .dl_calibrated(mun, start, end, timeout, sleep_sec,
                                use_cache, cache_dir, show_progress),
    forecast   = .dl_forecast(mun, pollutants, start, end, forecast_day,
                              timeout, sleep_sec, use_cache, cache_dir,
                              show_progress)
  )

  out <- do.call(rbind, parts)
  if (is.null(out) || nrow(out) == 0) {
    if (isTRUE(show_progress)) cat("\nNo data found for this selection.\n")
    return(.empty_result())
  }
  out <- out[!duplicated(out[c("municipality_code", "pollutant", "date")]), ,
             drop = FALSE]
  out <- out[order(out$uf, out$municipality, out$pollutant, out$date), ,
             drop = FALSE]
  out$year <- as.integer(format(out$date, "%Y"))
  out$product <- product
  out <- out[, c("date", "year", "municipality_code", "municipality",
                 "state", "uf", "pollutant", "pollutant_name", "value",
                 "unit", "product")]
  rownames(out) <- NULL

  if (isTRUE(show_progress)) {
    cat("\n=== DOWNLOAD SUMMARY ===\n")
    cat("Municipalities:", length(unique(out$municipality_code)), "|",
        "pollutants:", length(unique(out$pollutant)), "\n")
    cat("Total records:", format(nrow(out), big.mark = ","), "\n")
    cat("Memory size:", format(utils::object.size(out), units = "MB"), "\n")
  }
  out
}

# -----------------------------------------------------------------------------
# Downloaders
# -----------------------------------------------------------------------------

#' @noRd
.dl_reanalysis <- function(mun, pollutants, start, end, timeout, sleep_sec,
                           use_cache, cache_dir, show_progress) {
  blocks <- .split_period(start, end)
  parts <- vector("list", nrow(mun))
  for (i in seq_len(nrow(mun))) {
    if (show_progress) cat(sprintf("[%d/%d] %s (%s) ... ", i, nrow(mun),
                                   mun$municipality[i], mun$uf[i]))
    rows <- list()
    n_vals <- 0
    for (p in pollutants) {
      for (b in blocks) {
        serie <- .reanalysis_series(mun[i, , drop = FALSE], p, b$start, b$end,
                                    timeout, use_cache, cache_dir)
        if (nrow(serie) > 0) {
          rows[[length(rows) + 1]] <- .pack_rows(mun[i, , drop = FALSE], p,
                                                 serie$date, serie$value)
          n_vals <- n_vals + nrow(serie)
        }
        if (sleep_sec > 0) Sys.sleep(sleep_sec)
      }
    }
    parts[[i]] <- if (length(rows)) do.call(rbind, rows) else NULL
    if (show_progress) cat("OK (", format(n_vals, big.mark = ","), " values)\n", sep = "")
  }
  parts
}

#' @noRd
.dl_calibrated <- function(mun, start, end, timeout, sleep_sec, use_cache,
                           cache_dir, show_progress) {
  parts <- vector("list", nrow(mun))
  for (i in seq_len(nrow(mun))) {
    if (show_progress) cat(sprintf("[%d/%d] %s (%s) calibrated ... ", i,
                                   nrow(mun), mun$municipality[i], mun$uf[i]))
    blocks <- .split_period(mun$win_start[i], mun$win_end[i])
    rows <- list()
    n_vals <- 0
    for (b in blocks) {
      serie <- .reanalysis_series(mun[i, , drop = FALSE], "pm2_5", b$start,
                                  b$end, timeout, use_cache, cache_dir,
                                  calibrated = TRUE)
      if (nrow(serie) > 0) {
        rows[[length(rows) + 1]] <- .pack_rows(mun[i, , drop = FALSE], "pm2_5",
                                               serie$date, serie$value)
        n_vals <- n_vals + nrow(serie)
      }
      if (sleep_sec > 0) Sys.sleep(sleep_sec)
    }
    parts[[i]] <- if (length(rows)) do.call(rbind, rows) else NULL
    if (show_progress) cat("OK (", format(n_vals, big.mark = ","), " values)\n", sep = "")
  }
  parts
}

#' @noRd
.dl_forecast <- function(mun, pollutants, start, end, forecast_day, timeout,
                         sleep_sec, use_cache, cache_dir, show_progress) {
  dates <- seq(start, end, by = "day")
  fid <- c("forecast0", "forecast24", "forecast48", "forecast72",
           "forecast96", "forecast120")[forecast_day + 1]
  total <- length(pollutants) * length(dates)
  if (show_progress) {
    cat(sprintf("Fetching %d forecast files (%s, %d days) ...\n", total, fid,
                length(dates)))
    pb <- .progress_bar(total)
  } else {
    pb <- NULL
  }
  parts <- list()
  k <- 0
  for (p in pollutants) {
    info <- .pollutant_info(p)
    for (i in seq_along(dates)) {
      d <- dates[i]            # keep the Date class (for() would drop it)
      k <- k + 1
      js <- .forecast_payload(info$endpoint, d, fid, timeout, use_cache,
                              cache_dir)
      df <- .parse_forecast(js, p, forecast_day)
      if (!is.null(mun) && nrow(df) > 0) {
        df <- df[df$code %in% mun$code, , drop = FALSE]
      }
      if (nrow(df) > 0) {
        parts[[length(parts) + 1]] <- .pack_rows_by_code(df$code, p, d,
                                                         df$value)
      }
      if (!is.null(pb)) utils::setTxtProgressBar(pb, k)
      if (sleep_sec > 0) Sys.sleep(sleep_sec)
    }
  }
  if (!is.null(pb)) close(pb)
  parts
}

# -----------------------------------------------------------------------------
# Low-level requests
# -----------------------------------------------------------------------------

# Daily series for one municipality and pollutant: parse the timeline embedded
# in the /reanalise page. Errors are never cached.
#' @noRd
.reanalysis_series <- function(m, pollutant, start, end, timeout, use_cache,
                               cache_dir, calibrated = FALSE) {
  info <- .pollutant_info(pollutant)
  key <- sprintf("%s_%s_%s_%s_%s.json", if (calibrated) "calibrado" else
                   "reanalysis", m$code, info$endpoint, format(start),
                 format(end))
  path <- .cache_file("series", key, dir = cache_dir)
  page <- if (isTRUE(use_cache)) .cache_get(path) else NULL
  if (!is.null(page) && .response_has_error(page)) page <- NULL

  if (is.null(page)) {
    query <- list(scope = "municipio", estado = m$uf, municipio = m$municipality,
                  data_inicio = format(start), data_fim = format(end),
                  poluente = info$endpoint)
    if (calibrated) query$modo <- "calibrado"
    html <- .sisam_http("/reanalise", query = query, timeout = timeout,
                        retries = 2)
    page <- .html_json(html, "reanalise-page-data")
    if (is.null(page)) {
      stop("Could not read SISAM data embedded in the page for ",
           m$municipality, " (", m$uf, ").", call. = FALSE)
    }
    if (isTRUE(use_cache) && !.response_has_error(page)) .cache_set(page, path)
  }

  if (!is.null(page$timelineError)) {
    stop("SISAM returned an error for ", m$municipality, " (", m$uf, "), ",
         pollutant, ", ", .date_br(start), " to ", .date_br(end), ": ",
         page$timelineError, "\nCheck the service with sisam_status().",
         call. = FALSE)
  }
  .parse_timeline(page, pollutant, if (calibrated) "calibrated" else "reanalysis")
}

#' @noRd
.forecast_payload <- function(endpoint, date, fid, timeout, use_cache,
                              cache_dir) {
  path <- .cache_file("forecast", sprintf("%s_%s_%s.json", endpoint,
                                          format(date), fid), dir = cache_dir)
  js <- if (isTRUE(use_cache)) .cache_get(path) else NULL
  if (!is.null(js) && .response_has_error(js)) js <- NULL
  if (is.null(js)) {
    # SISAM throttles bursts of requests with HTTP 400: wait and try again
    waits <- c(15, 45, 120)
    for (k in seq_along(c(waits, 0))) {
      js <- tryCatch(
        .get_json(paste0("/api/pollution/", endpoint),
                  query = list(data = format(date), forecast = fid),
                  timeout = timeout, retries = 0),
        error = function(e) e
      )
      if (!inherits(js, "error")) break
      if (k > length(waits)) {
        stop("Forecast request failed for ", .date_br(date), " (", endpoint,
             "). Days already downloaded are kept in the cache, so running ",
             "the same call again continues from where it stopped.\nDetail: ",
             conditionMessage(js), call. = FALSE)
      }
      if (is.null(getOption("sisamR.quiet_retry"))) {
        message("SISAM busy (", .date_br(date), "): waiting ", waits[k],
                " s before retrying ...")
      }
      Sys.sleep(waits[k])
    }
    if (isTRUE(use_cache) && !.response_has_error(js)) .cache_set(js, path)
  }
  js
}

# Product coverage read from /api/downloads/config (cached for a day)
#' @noRd
.product_config <- function() {
  path <- .cache_file("meta", "downloads_config.json")
  js <- .cache_get(path)
  fresh <- !is.null(js) && !is.null(js$fetched_at) &&
    as.numeric(difftime(Sys.time(), as.POSIXct(js$fetched_at), units = "hours")) < 24
  if (!fresh) {
    js <- .get_json("/api/downloads/config", timeout = 60)
    js$fetched_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S")
    .cache_set(js, path)
  }
  js
}

#' @noRd
.product_bounds <- function(product) {
  cfg <- .product_config()
  key <- switch(product, reanalysis = "reanalyze", forecast = "forecast",
                calibrated = "calibrado")
  info <- cfg$period_types[[key]]
  if (is.null(info)) {
    stop("Could not read SISAM coverage for product '", product, "'.",
         call. = FALSE)
  }
  list(start = .date_or_na(info$min) %|na|% as.Date("2010-01-01"),
       end = .date_or_na(info$max) %|na|% Sys.Date())
}

# null-coalescing that also replaces NA
`%|na|%` <- function(x, y) if (length(x) != 1 || is.na(x)) y else x

#' @noRd
.calibrated_windows <- function(mun, start, end, show_progress) {
  cfg <- .product_config()
  cals <- cfg$calibrado$municipios %||% list()
  codes <- vapply(cals, function(m) as.character(m$codigo), character(1))
  j <- match(mun$code, codes)
  w0 <- as.Date(vapply(j, function(k) if (is.na(k)) NA_character_ else
    as.character(cals[[k]]$min), character(1)))
  w1 <- as.Date(vapply(j, function(k) if (is.na(k)) NA_character_ else
    as.character(cals[[k]]$max), character(1)))
  mun$win_start <- pmax(start, w0)
  mun$win_end <- pmin(end, w1)
  keep <- !is.na(mun$win_start) & !is.na(mun$win_end) &
    mun$win_start <= mun$win_end
  if (any(!keep)) {
    available <- paste(vapply(cals, function(m) m$label, character(1)),
                       collapse = ", ")
    msg <- paste0("No calibrated PM2.5 for ",
                  paste(mun$municipality[!keep], collapse = ", "),
                  " in this period. Available: ", available, ".")
    if (!any(keep)) stop(msg, call. = FALSE)
    if (isTRUE(show_progress)) cat("Note:", msg, "\n")
  }
  mun <- mun[keep, , drop = FALSE]
  if (isTRUE(show_progress)) {
    for (i in seq_len(nrow(mun))) {
      if (mun$win_start[i] != start || mun$win_end[i] != end) {
        cat("Note:", mun$municipality[i], "(", mun$uf[i],
            ") calibrated:", .date_br(mun$win_start[i]), "to",
            .date_br(mun$win_end[i]), "\n")
      }
    }
  }
  mun
}

# -----------------------------------------------------------------------------
# Output helpers
# -----------------------------------------------------------------------------

.pack_rows <- function(m, pollutant, dates, values) {
  .pack_rows_by_code(rep(m$code, length(dates)), pollutant, dates, values)
}

.pack_rows_by_code <- function(codes, pollutant, dates, values) {
  base <- .municipalities_base()
  idx <- match(codes, base$code)
  info <- .pollutant_info(pollutant)
  data.frame(
    date              = as.Date(rep(dates, length.out = length(codes))),
    municipality_code = as.character(codes),
    municipality      = base$municipality[idx],
    state             = base$state[idx],
    uf                = base$uf[idx],
    pollutant         = pollutant,
    pollutant_name    = info$name,
    value             = as.numeric(values),
    unit              = info$unit,
    stringsAsFactors  = FALSE
  )
}

#' @noRd
.empty_result <- function() {
  data.frame(date = as.Date(character()), year = integer(),
             municipality_code = character(), municipality = character(),
             state = character(), uf = character(), pollutant = character(),
             pollutant_name = character(), value = numeric(),
             unit = character(), product = character(),
             stringsAsFactors = FALSE)
}
