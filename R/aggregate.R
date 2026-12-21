#' Aggregate SISAM data by day, week, month or year
#'
#' Secondary helper that summarises the daily series returned by
#' [download_sisam()]. It aggregates one or more pollutants, for one or more
#' municipalities and/or states, over calendar periods (ISO weeks, months or
#' years) and computes the requested statistics. The function does not
#' download anything: the filters only select rows of the data frame.
#'
#' @param data Data frame returned by [download_sisam()].
#' @param period Aggregation period: `"weekly"` (ISO weeks, Monday to Sunday),
#'   `"monthly"`, `"annual"` or `"daily"` (no aggregation, only the filters;
#'   handy to subset a large download).
#' @param target_pollutants Character vector of pollutants to keep
#'   (`"pm2_5"`, `"pm10"`, `"o3"`, `"no2"`, `"so2"`, `"co"`). `NULL` keeps
#'   all of them. Aliases such as `"pm25"` are accepted.
#' @param target_states Character vector of states (codes or names) to keep.
#' @param target_municipalities Character vector of municipality names or
#'   IBGE codes to keep.
#' @param stats Statistics to compute: any of `"mean"`, `"median"`, `"min"`,
#'   `"max"`, `"sd"` and `"cv"` (coefficient of variation, in %, defined as
#'   `sd / mean * 100`). The number of days with data, `n_days`, is always
#'   returned.
#' @param na_rm Logical. Remove `NA` values before computing (default `TRUE`).
#' @param format Output shape. `"long"` (default) keeps one row per
#'   municipality, pollutant and period, with one column per statistic —
#'   suitable for `ggplot2`. `"wide"` puts each pollutant side by side, with
#'   columns such as `pm2_5_mean` or `pm10_cv`, one row per municipality and
#'   period — suitable for tables and spreadsheets.
#'
#' @return A data frame with one row per municipality, pollutant and period:
#' \describe{
#'   \item{`date_start`, `date_end`}{First and last day of the period.}
#'   \item{`period`}{Label: `"2025-W07"`, `"2025-03"`, `"2025"` or the date.}
#'   \item{`year`}{Reference year.}
#'   \item{`municipality_code`, `municipality`, `state`, `uf`}{Location.}
#'   \item{`pollutant`, `pollutant_name`, `unit`}{Pollutant.}
#'   \item{`n_days`}{Days with a non-missing value (same for all
#'     pollutants of a municipality).}
#'   \item{`mean`, `median`, `min`, `max`, `sd`, `cv`}{Requested statistics
#'     (`format = "long"`).}
#' }
#' With `format = "wide"`, the `n_days` column is named
#' `n_days_<pollutant>`, and the statistics become one column per pollutant
#' and statistic, e.g. `pm2_5_mean`, `pm2_5_median`, ..., `pm10_mean`, ...
#'
#' @seealso [download_sisam()]
#'
#' @examples
#' \dontrun{
#' df <- download_sisam("01/01/2024", "31/12/2024",
#'                      target_pollutants = c("pm2_5", "pm10"),
#'                      target_states = "SP")
#'
#' # Monthly means, medians, extremes and CV for the whole state
#' monthly <- aggregate_sisam(df, "monthly")
#'
#' # Only two municipalities, all statistics
#' agg <- aggregate_sisam(df, "annual",
#'                        target_municipalities = c("Campinas", "Sao Paulo"),
#'                        stats = c("mean", "median", "min", "max", "sd", "cv"))
#'
#' # Weekly means for PM2.5 only
#' weekly <- aggregate_sisam(df, "weekly", target_pollutants = "pm2_5",
#'                           stats = "mean")
#'
#' # Wide format: one column per pollutant and statistic
#' wide <- aggregate_sisam(df, "monthly", format = "wide",
#'                         stats = c("mean", "max", "cv"))
#' }
#'
#' @export
aggregate_sisam <- function(data,
                            period = c("weekly", "monthly", "annual", "daily"),
                            target_pollutants = NULL,
                            target_states = NULL,
                            target_municipalities = NULL,
                            stats = c("mean", "median", "min", "max", "cv"),
                            na_rm = TRUE,
                            format = c("long", "wide")) {
  period <- match.arg(period)
  format <- match.arg(format)
  if (!is.data.frame(data) ||
      !all(c("date", "municipality_code", "pollutant", "value") %in%
           names(data))) {
    stop("`data` must be the data frame returned by download_sisam().",
         call. = FALSE)
  }
  stats <- unique(as.character(stats))
  bad <- setdiff(stats, c("mean", "median", "min", "max", "sd", "cv"))
  if (length(bad) > 0) {
    stop("Unknown statistic(s): ", paste(bad, collapse = ", "),
         ". Use mean, median, min, max, sd and/or cv.", call. = FALSE)
  }

  # Filters
  if (!is.null(target_pollutants)) {
    pol <- .resolve_pollutants(target_pollutants)
    data <- data[data$pollutant %in% pol, , drop = FALSE]
  }
  ufs <- .resolve_states(target_states)
  if (!is.null(ufs)) data <- data[data$uf %in% ufs, , drop = FALSE]
  if (!is.null(target_municipalities)) {
    mun <- .resolve_municipalities(target_municipalities, target_states)
    data <- data[data$municipality_code %in% mun$code, , drop = FALSE]
  }
  if (nrow(data) == 0) {
    stop("No rows left after applying the filters.", call. = FALSE)
  }
  data$date <- as.Date(data$date)

  # Period boundaries and labels
  lab <- .period_labels(data$date, period)
  data$date_start <- lab$start
  data$date_end <- lab$end
  data$period <- lab$label

  keys <- c("municipality_code", "pollutant", "date_start")
  grp <- split(seq_len(nrow(data)),
               interaction(data[, keys], drop = TRUE, sep = "|"))

  rows <- lapply(grp, function(ix) {
    d <- data[ix, , drop = FALSE]
    d <- d[order(d$date), , drop = FALSE]
    v <- as.numeric(d$value)
    v <- if (isTRUE(na_rm)) v[!is.na(v)] else v
    m <- if (length(v)) mean(v, na.rm = na_rm) else NA_real_
    out <- data.frame(
      date_start        = d$date_start[1],
      date_end          = d$date_end[1],
      period            = d$period[1],
      year              = as.integer(format(d$date_start[1], "%Y")),
      municipality_code = d$municipality_code[1],
      municipality      = d$municipality[1],
      state             = d$state[1],
      uf                = d$uf[1],
      pollutant         = d$pollutant[1],
      pollutant_name    = d$pollutant_name[1],
      unit              = d$unit[1],
      n_days            = length(v),
      stringsAsFactors  = FALSE
    )
    if ("mean"   %in% stats) out$mean   <- m
    if ("median" %in% stats) out$median <- if (length(v)) stats::median(v) else NA_real_
    if ("min"    %in% stats) out$min    <- if (length(v)) min(v) else NA_real_
    if ("max"    %in% stats) out$max    <- if (length(v)) max(v) else NA_real_
    sd_v <- if (length(v) > 1) stats::sd(v) else NA_real_
    if ("sd"     %in% stats) out$sd     <- sd_v
    if ("cv"     %in% stats) {
      out$cv <- if (!is.na(sd_v) && !is.na(m) && m != 0) sd_v / m * 100 else NA_real_
    }
    out
  })
  out <- do.call(rbind, rows)
  out <- out[order(out$uf, out$municipality, out$pollutant, out$date_start), ,
             drop = FALSE]
  rownames(out) <- NULL
  if (format == "wide") out <- .aggregate_wide(out, stats)
  out
}

# Reshape the long aggregation to one row per municipality and period
.aggregate_wide <- function(long, stats) {
  pols <- unique(long$pollutant)
  loc <- c("date_start", "date_end", "period", "year", "municipality_code",
           "municipality", "state", "uf")
  key <- paste(long$municipality_code, long$period, sep = "|")
  split_rows <- split(seq_len(nrow(long)), key)
  out <- lapply(split_rows, function(ix) {
    d <- long[ix, , drop = FALSE]
    row <- d[1, loc, drop = FALSE]
    for (p in pols) {
      dp <- d[d$pollutant == p, , drop = FALSE]
      row[[paste0("n_days_", p)]] <- if (nrow(dp)) dp$n_days[1] else NA_integer_
      for (st in stats) {
        row[[paste0(p, "_", st)]] <- if (nrow(dp)) dp[[st]][1] else NA_real_
      }
    }
    row
  })
  out <- do.call(rbind, out)
  # Fill columns missing because a pollutant is absent for that period
  extra <- setdiff(c(paste0("n_days_", pols),
                     unlist(lapply(pols, function(p) paste0(p, "_", stats)))),
                   names(out))
  for (cl in extra) out[[cl]] <- NA
  out <- out[order(out$uf, out$municipality, out$date_start), , drop = FALSE]
  rownames(out) <- NULL
  out
}

# Start date, end date and label of each date's period
.period_labels <- function(date, period) {
  if (period == "daily") {
    return(list(start = date, end = date,
                label = as.character(date)))
  }
  if (period == "weekly") {
    start <- date - (as.integer(format(date, "%u")) - 1L)  # Monday
    return(list(start = start, end = start + 6,
                label = format(start, "%G-W%V")))
  }
  if (period == "monthly") {
    start <- as.Date(format(date, "%Y-%m-01"))
    nxt <- as.Date(format(start + 32, "%Y-%m-01"))
    return(list(start = start, end = nxt - 1, label = format(start, "%Y-%m")))
  }
  start <- as.Date(format(date, "%Y-01-01"))
  list(start = start, end = as.Date(format(date, "%Y-12-31")),
       label = format(start, "%Y"))
}
