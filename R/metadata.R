# =============================================================================
# Metadata helpers: municipalities, pollutants, coverage and service status
# =============================================================================

#' List and search Brazilian municipalities
#'
#' Returns the municipalities covered by SISAM, taken from the list published
#' on the SISAM portal and shipped with the package (5,573 municipalities), so
#' the function works offline. Use it to check names and IBGE codes before
#' calling [download_sisam()].
#'
#' @param state Optional state filter: two-letter code (`"SP"`) or name
#'   (`"Sao Paulo"`).
#' @param search Optional text to match against municipality names, ignoring
#'   case and accents (e.g., `"rio"`).
#'
#' @return A data frame with columns `municipality_code`, `municipality`,
#'   `state` and `uf`.
#'
#' @examples
#' sisam_municipalities(state = "RJ")
#' sisam_municipalities(search = "campinas")
#'
#' @export
sisam_municipalities <- function(state = NULL, search = NULL) {
  base <- .municipalities_base()
  ufs <- .resolve_states(state)
  if (!is.null(ufs)) base <- base[base$uf %in% ufs, , drop = FALSE]
  if (!is.null(search)) {
    base <- base[grepl(.sisam_norm(search), .sisam_norm(base$municipality),
                       fixed = TRUE), , drop = FALSE]
  }
  base <- base[order(base$state, base$municipality), , drop = FALSE]
  rownames(base) <- NULL
  base
}

#' Pollutants available in SISAM
#'
#' Table with the pollutant codes accepted by [download_sisam()], their
#' names, units and the products in which each is available.
#'
#' @return A data frame with columns `pollutant`, `name`, `unit`,
#'   `reanalysis`, `forecast` and `calibrated`.
#'
#' @examples
#' sisam_pollutants()
#'
#' @export
sisam_pollutants <- function() {
  tbl <- .pollutants_tbl()
  data.frame(
    pollutant  = tbl$pollutant,
    name       = tbl$name,
    unit       = tbl$unit,
    reanalysis = TRUE,
    forecast   = TRUE,
    calibrated = tbl$pollutant == "pm2_5",
    stringsAsFactors = FALSE
  )
}

#' Coverage period of each SISAM product
#'
#' Reads the coverage limits published by the SISAM configuration endpoint.
#' For the calibrated reanalysis, the available window depends on the
#' municipality, so pass `municipality` to get its specific range.
#'
#' @param product Optional product filter: `"reanalysis"`, `"forecast"` or
#'   `"calibrated"`.
#' @param municipality For the calibrated product, the municipality (name or
#'   IBGE code) whose window should be reported.
#'
#' @return A data frame with columns `product`, `start`, `end` and `note`.
#'
#' @examples
#' \dontrun{
#' sisam_coverage()
#' sisam_coverage("calibrated", municipality = "Sao Paulo")
#' }
#'
#' @export
sisam_coverage <- function(product = NULL, municipality = NULL) {
  if (!is.null(product)) {
    product <- match.arg(product, c("reanalysis", "forecast", "calibrated"))
  }
  cfg <- .product_config()
  rows <- lapply(c("reanalysis", "forecast", "calibrated"), function(p) {
    b <- .product_bounds(p)
    data.frame(product = p, start = b$start, end = b$end,
               note = cfg$period_types[[switch(p, reanalysis = "reanalyze",
                                               forecast = "forecast",
                                               calibrated = "calibrado")]]$rule,
               stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)

  if (identical(product, "calibrated") && !is.null(municipality)) {
    m <- .resolve_municipalities(municipality)
    cals <- cfg$calibrado$municipios %||% list()
    codes <- vapply(cals, function(x) as.character(x$codigo), character(1))
    res <- lapply(seq_len(nrow(m)), function(i) {
      j <- match(m$code[i], codes)
      if (is.na(j)) {
        data.frame(product = "calibrated", start = .na_date(),
                   end = .na_date(),
                   note = paste0(m$municipality[i], " (", m$uf[i],
                                 ") has no calibrated reanalysis."),
                   stringsAsFactors = FALSE)
      } else {
        data.frame(product = "calibrated",
                   start = .date_or_na(cals[[j]]$min),
                   end = .date_or_na(cals[[j]]$max),
                   note = cals[[j]]$message %||% "", stringsAsFactors = FALSE)
      }
    })
    out <- out[out$product != "calibrated", , drop = FALSE]
    out <- rbind(out, do.call(rbind, res))
  }
  if (!is.null(product)) out <- out[out$product == product, , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' Check the SISAM service status
#'
#' Quick diagnostic of the public SISAM endpoints used by the package: portal
#' configuration, the pollutant (forecast) API and the historical series. Use
#' it when a download fails, to tell a temporary INPE outage from a problem in
#' the request.
#'
#' @param show_progress Logical. If `TRUE`, prints a short report.
#'
#' @return Invisibly, a data frame with columns `check`, `ok` and `message`.
#'
#' @examples
#' \dontrun{
#' sisam_status()
#' }
#'
#' @export
sisam_status <- function(show_progress = TRUE) {
  today <- format(Sys.Date(), "%Y-%m-%d")
  checks <- list(
    list(name = "Portal configuration", fun = function() {
      cfg <- .get_json("/api/downloads/config", timeout = 30)
      if (is.null(cfg$period_types)) stop("missing period_types")
      "ok"
    }),
    list(name = "Pollutant API (today's forecast)", fun = function() {
      js <- .get_json("/api/pollution/pm25",
                      query = list(data = today, forecast = "forecast0"),
                      timeout = 60)
      obj <- js$pm25_data %||% list()
      if (!is.null(obj$error)) stop(obj$error)
      n <- length(obj$municipios %||% list())
      if (n == 0) stop("no municipalities in the response")
      paste(n, "municipalities")
    }),
    list(name = "Historical series (reanalysis)", fun = function() {
      d0 <- min(as.Date("2024-01-01"), Sys.Date() - 8)
      html <- .sisam_http("/reanalise", query = list(
        scope = "municipio", estado = "SP", municipio = "Sao Paulo",
        data_inicio = format(d0), data_fim = format(d0 + 6),
        poluente = "pm25"), timeout = 120, retries = 2)
      page <- .html_json(html, "reanalise-page-data")
      if (is.null(page)) stop("page without embedded data")
      tl <- page$timeline %||% list()
      if (length(tl) == 0) stop(page$timelineError %||% "empty series")
      paste(length(tl), "days")
    })
  )

  res <- lapply(checks, function(ch) {
    msg <- tryCatch(ch$fun(), error = function(e) {
      structure(conditionMessage(e), class = "sisam_error")
    })
    ok <- !inherits(msg, "sisam_error")
    data.frame(check = ch$name, ok = ok,
               message = if (ok) msg else as.character(msg),
               stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, res)

  if (isTRUE(show_progress)) {
    cat("SISAM status (", format(Sys.time(), "%Y-%m-%d %H:%M"), ")\n", sep = "")
    for (i in seq_len(nrow(out))) {
      cat(if (out$ok[i]) " [ok]    " else " [failed] ", out$check[i], ": ",
          out$message[i], "\n", sep = "")
    }
  }
  invisible(out)
}
