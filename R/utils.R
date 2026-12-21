# =============================================================================
# Internal utilities for sisamR
# =============================================================================

`%||%` <- function(x, y) if (is.null(x)) y else x

.sisam_base_url <- function() {
  base <- getOption("sisamR.base_url", "https://data.inpe.br/queimadas/sisam")
  sub("/+$", "", base)
}

.sisam_user_agent <- function() {
  paste0("sisamR/", utils::packageVersion("sisamR"),
         " (https://github.com/wtassinari/sisamR)")
}

# Lowercase, accent-free, single-space text used for matching
.sisam_norm <- function(x) {
  x <- iconv(as.character(x), from = "", to = "ASCII//TRANSLIT")
  x <- tolower(trimws(x))
  x <- gsub("[[:space:]]+", " ", x)
  x[is.na(x)] <- ""
  x
}

# =============================================================================
# Pollutants
# =============================================================================

.pollutants_tbl <- function() {
  data.frame(
    pollutant = c("pm2_5", "pm10", "o3", "no2", "so2", "co"),
    endpoint  = c("pm25", "pm10", "o3", "no2", "so2", "co"),
    name      = c("Fine particulate matter (PM2.5)",
                  "Coarse particulate matter (PM10)",
                  "Ozone (O3)",
                  "Nitrogen dioxide (NO2)",
                  "Sulfur dioxide (SO2)",
                  "Carbon monoxide (CO)"),
    unit      = c(rep("\u00b5g/m\u00b3", 5), "ppm"),
    stringsAsFactors = FALSE
  )
}

.pollutant_aliases_tbl <- function() {
  data.frame(
    alias     = c("pm2.5", "pm25", "mp2.5", "mp25", "pm 2.5", "pm 2,5",
                  "fine particulate", "pm10", "mp10", "pm 10",
                  "coarse particulate", "o3", "ozone", "ozonio", "no2",
                  "nitrogen dioxide", "no 2", "so2", "sulfur dioxide",
                  "sulphur dioxide", "so 2", "co", "carbon monoxide", "monoxide"),
    pollutant = c(rep("pm2_5", 7), rep("pm10", 4), rep("o3", 3),
                  rep("no2", 3), rep("so2", 4), rep("co", 3)),
    stringsAsFactors = FALSE
  )
}

#' @noRd
.pollutant_info <- function(x) {
  tbl <- .pollutants_tbl()
  idx <- match(.sisam_norm(x), .sisam_norm(tbl$pollutant))
  if (is.na(idx)) {
    stop("Unknown pollutant: '", x, "'. Use one of: ",
         paste(tbl$pollutant, collapse = ", "), ".", call. = FALSE)
  }
  tbl[idx, , drop = FALSE]
}

#' @noRd
.resolve_pollutants <- function(pollutants) {
  tbl <- .pollutants_tbl()
  if (is.null(pollutants)) return(tbl$pollutant)
  if (!is.character(pollutants) || length(pollutants) == 0) {
    stop("`target_pollutants` must be a character vector or NULL.", call. = FALSE)
  }
  key <- .sisam_norm(pollutants)
  if (any(key %in% c("all", "todos"))) return(tbl$pollutant)
  al <- .pollutant_aliases_tbl()
  out <- character(length(key))
  for (i in seq_along(key)) {
    j <- match(key[i], .sisam_norm(tbl$pollutant))
    if (is.na(j)) j <- match(key[i], .sisam_norm(al$alias))
    if (is.na(j)) {
      stop("Unknown pollutant: '", pollutants[i], "'. Use one of: ",
           paste(tbl$pollutant, collapse = ", "), ".", call. = FALSE)
    }
    out[i] <- if (key[i] %in% .sisam_norm(tbl$pollutant)) {
      tbl$pollutant[match(key[i], .sisam_norm(tbl$pollutant))]
    } else {
      al$pollutant[j]
    }
  }
  unique(out)
}

#' @noRd
.pollutant_unit <- function(pollutants) {
  tbl <- .pollutants_tbl()
  unname(stats::setNames(tbl$unit, tbl$pollutant)[pollutants])
}

# =============================================================================
# Dates
# =============================================================================

#' @noRd
.parse_date <- function(x, arg = "date") {
  if (inherits(x, "Date")) return(x)
  if (inherits(x, c("POSIXct", "POSIXlt"))) return(as.Date(x))
  if (!is.character(x) || length(x) != 1 || is.na(x)) {
    stop("`", arg, "` must be a date: 'DD/MM/YYYY', 'YYYY-MM-DD' or a Date.",
         call. = FALSE)
  }
  txt <- trimws(x)
  for (fmt in c("%d/%m/%Y", "%Y-%m-%d", "%Y/%m/%d", "%d-%m-%Y", "%Y%m%d")) {
    d <- as.Date(strptime(txt, format = fmt, tz = "UTC"))
    if (!is.na(d) && format(d, fmt) == txt) return(d)
  }
  stop("Could not read `", arg, "` = '", x,
       "'. Use 'DD/MM/YYYY' or 'YYYY-MM-DD'.", call. = FALSE)
}

.date_br <- function(x) format(as.Date(x), "%d/%m/%Y")

# Split a period into blocks of at most `max_days` (SISAM limit: 366)
.split_period <- function(start, end, max_days = 366) {
  if (end < start) return(list())
  out <- list()
  cur <- start
  while (cur <= end) {
    stop_at <- min(cur + max_days - 1, end)
    out[[length(out) + 1]] <- list(start = cur, end = stop_at)
    cur <- stop_at + 1
  }
  out
}

#' @noRd
.na_date <- function() as.Date(NA_character_)

#' @noRd
.date_or_na <- function(x) {
  if (is.null(x) || length(x) == 0) return(.na_date())
  x <- as.character(x)[1]
  if (is.na(x) || !nzchar(x)) return(.na_date())
  as.Date(substr(x, 1, 10))
}

# =============================================================================
# HTTP layer
# =============================================================================

#' @noRd
.sisam_http <- function(path, query = NULL, body = NULL, timeout = 300,
                        retries = 3) {
  url <- paste0(.sisam_base_url(), path)
  req <- httr2::request(url)
  label <- if (!is.null(query)) {
    paste0(url, "?", paste(names(query), unlist(query), sep = "=", collapse = "&"))
  } else url
  req <- httr2::req_user_agent(req, .sisam_user_agent())
  req <- httr2::req_timeout(req, timeout)
  req <- httr2::req_retry(
    req,
    max_tries = retries + 1,
    backoff = function(i) 2^i,
    is_transient = function(resp) {
      httr2::resp_status(resp) %in%
        c(400L, 403L, 408L, 425L, 429L, 500L, 502L, 503L, 504L)
    }
  )
  if (!is.null(query)) {
    req <- do.call(httr2::req_url_query, c(list(req), query))
  }
  if (!is.null(body)) {
    json <- jsonlite::toJSON(body, auto_unbox = TRUE, null = "null")
    req <- httr2::req_body_raw(req, as.character(json),
                               type = "application/json")
  }
  resp <- tryCatch(
    httr2::req_perform(req),
    error = function(e) {
      stop("Could not reach SISAM (", label, "). Check your connection and the ",
           "service status with sisam_status().\nDetail: ",
           conditionMessage(e), call. = FALSE)
    }
  )
  status <- httr2::resp_status(resp)
  txt <- httr2::resp_body_string(resp)
  if (status >= 400) {
    stop("SISAM replied HTTP ", status, " at ", label, ".\nResponse: ",
         substr(txt, 1, 300), call. = FALSE)
  }
  txt
}

#' @noRd
.get_json <- function(path, query = NULL, timeout = 300, retries = 3) {
  txt <- .sisam_http(path, query = query, timeout = timeout, retries = retries)
  out <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE),
                  error = function(e) {
    stop("Unexpected non-JSON response from SISAM at ", path, ".\nResponse: ",
         substr(txt, 1, 300), call. = FALSE)
  })
  out
}

# Extract the JSON embedded in <script type="application/json" id="...">
#' @noRd
.html_json <- function(html, id) {
  pat <- paste0("(?s)<script[^>]*id=\"", id, "\"[^>]*>(.*?)</script>")
  m <- regmatches(html, regexec(pat, html, perl = TRUE))[[1]]
  if (length(m) < 2) return(NULL)
  txt <- trimws(m[2])
  if (!nzchar(txt)) return(NULL)
  tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL)
}

# =============================================================================
# Local cache
# =============================================================================

#' @noRd
.cache_dir <- function(dir = NULL) {
  if (!is.null(dir)) return(dir)
  opt <- getOption("sisamR.cache_dir", NULL)
  if (!is.null(opt)) return(opt)
  tools::R_user_dir("sisamR", "cache")
}

#' @noRd
.cache_get <- function(path) {
  if (!file.exists(path)) return(NULL)
  tryCatch(jsonlite::fromJSON(readLines(path, warn = FALSE, encoding = "UTF-8"),
                              simplifyVector = FALSE),
           error = function(e) NULL)
}

#' @noRd
.cache_set <- function(obj, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".tmp")
  writeLines(as.character(jsonlite::toJSON(obj, auto_unbox = TRUE,
                                           null = "null", digits = NA)),
             tmp, useBytes = TRUE)
  ok <- file.rename(tmp, path)
  if (!ok) unlink(tmp)
  invisible(ok)
}

#' @noRd
.cache_file <- function(..., dir = NULL) {
  file.path(.cache_dir(dir), ...)
}

#' Manage the local cache of sisamR
#'
#' Every SISAM response that `download_sisam()` reads (one page per
#' municipality, pollutant and period block for the reanalysis, one JSON per
#' date and pollutant for the forecast) is stored on disk, so repeating a
#' request does not hit the INPE servers again. Responses carrying errors are
#' never cached.
#'
#' @param clear Logical. If `TRUE`, deletes the whole cache.
#' @param dir Cache directory. Defaults to `tools::R_user_dir("sisamR", "cache")`;
#'   it can also be changed with `options(sisamR.cache_dir = "...")`.
#'
#' @return Invisibly, the cache directory path.
#'
#' @examples
#' sisam_cache()              # show the cache directory
#' \dontrun{
#' sisam_cache(clear = TRUE)  # delete the cache
#' }
#'
#' @export
sisam_cache <- function(clear = FALSE, dir = NULL) {
  path <- .cache_dir(dir)
  if (isTRUE(clear) && dir.exists(path)) {
    unlink(path, recursive = TRUE, force = TRUE)
    message("Cache cleared: ", path)
  } else if (!dir.exists(path)) {
    dir.create(path, recursive = TRUE, showWarnings = FALSE)
  }
  invisible(path)
}

# =============================================================================
# States and municipalities
# =============================================================================

#' @noRd
.state_abbrs <- function() {
  c(AC = "Acre", AL = "Alagoas", AP = "Amap\u00e1", AM = "Amazonas",
    BA = "Bahia", CE = "Cear\u00e1", DF = "Distrito Federal",
    ES = "Esp\u00edrito Santo", GO = "Goi\u00e1s", MA = "Maranh\u00e3o",
    MT = "Mato Grosso", MS = "Mato Grosso do Sul", MG = "Minas Gerais",
    PA = "Par\u00e1", PB = "Para\u00edba", PR = "Paran\u00e1", PE = "Pernambuco",
    PI = "Piau\u00ed", RJ = "Rio de Janeiro", RN = "Rio Grande do Norte",
    RS = "Rio Grande do Sul", RO = "Rond\u00f4nia", RR = "Roraima",
    SC = "Santa Catarina", SP = "S\u00e3o Paulo", SE = "Sergipe",
    TO = "Tocantins")
}

# Accepts "SP", "sp", "S\u00e3o Paulo", "SAO PAULO" -> "SP"
#' @noRd
.state_abbr <- function(x) {
  if (is.null(x) || length(x) == 0 || is.na(x) || !nzchar(x)) return(NA_character_)
  abbrs <- .state_abbrs()
  key <- .sisam_norm(x)
  idx <- match(key, .sisam_norm(names(abbrs)))
  if (is.na(idx)) idx <- match(key, .sisam_norm(unname(abbrs)))
  if (is.na(idx)) return(NA_character_)
  names(abbrs)[idx]
}

#' @noRd
.resolve_states <- function(states) {
  if (is.null(states) || length(states) == 0) return(NULL)
  abbrs <- vapply(states, .state_abbr, character(1))
  if (anyNA(abbrs)) {
    stop("Unknown state: ", paste(states[is.na(abbrs)], collapse = ", "),
         ". Use the two-letter code or the state name.", call. = FALSE)
  }
  unique(abbrs)
}

#' @noRd
.municipalities_base <- function() {
  e <- new.env(parent = emptyenv())
  utils::data("sisam_municipalities", package = "sisamR", envir = e)
  get("sisam_municipalities", envir = e)
}

# Resolve names or IBGE codes into a data frame of code/municipality/uf.
# `states = NULL` keeps every match; otherwise only municipalities in them.
#' @noRd
.resolve_municipalities <- function(municipalities = NULL, states = NULL) {
  base <- .municipalities_base()
  ufs <- .resolve_states(states)

  if (is.null(municipalities)) {
    if (is.null(ufs)) return(base)
    out <- base[base$uf %in% ufs, , drop = FALSE]
    rownames(out) <- NULL
    return(out)
  }

  sel <- base[0, , drop = FALSE]
  for (m in as.character(municipalities)) {
    key <- trimws(m)
    if (grepl("^[0-9]{6,7}$", key)) {
      hit <- base[base$code == key, , drop = FALSE]
      if (nrow(hit) == 0) stop("IBGE code not found: ", key, call. = FALSE)
    } else {
      hit <- base[.sisam_norm(base$municipality) == .sisam_norm(key), , drop = FALSE]
      if (!is.null(ufs)) hit <- hit[hit$uf %in% ufs, , drop = FALSE]
      if (nrow(hit) == 0) {
        stop("Municipality not found: '", key, "'. See sisam_municipalities(search = \"",
             key, "\").", call. = FALSE)
      }
      if (nrow(hit) > 1 && is.null(ufs)) {
        stop("'", key, "' exists in more than one state (",
             paste(unique(hit$uf), collapse = ", "),
             "). Add `target_states` or use the IBGE code.", call. = FALSE)
      }
    }
    if (!is.null(ufs)) hit <- hit[hit$uf %in% ufs, , drop = FALSE]
    sel <- rbind(sel, hit)
  }
  sel <- unique(sel)
  rownames(sel) <- NULL
  sel
}

# =============================================================================
# Parsing of SISAM JSON payloads
# =============================================================================

.meta_keys <- c("codigo", "id_municipio", "cd_mun", "cod_mun", "codigo_municipio",
                "uf", "estado", "sigla", "sigla_uf", "municipio", "nome",
                "municipio_nome", "nm_mun", "data", "data_pas", "id",
                "dias_amostragem", "dias", "faixas")

#' @noRd
.item_value <- function(item) {
  if (is.null(item)) return(NULL)
  if (is.numeric(item) && length(item) == 1) return(as.numeric(item))
  if (!is.list(item)) return(NULL)
  for (nm in names(item)) {
    if (.sisam_norm(nm) %in% .meta_keys) next
    v <- item[[nm]]
    if (is.null(v) || length(v) != 1) next
    if (is.numeric(v)) return(as.numeric(v))
    if (is.character(v) && grepl("^-?[0-9]+([.,][0-9]+)?$", trimws(v))) {
      return(as.numeric(sub(",", ".", v)))
    }
  }
  NULL
}

# Possible value keys for a pollutant and product
#' @noRd
.value_keys <- function(pollutant, product, forecast_day = 0) {
  info <- .pollutant_info(pollutant)
  p <- info$pollutant
  ep <- info$endpoint
  if (identical(product, "forecast")) {
    c(sprintf("%s_forecast_%d", p, forecast_day),
      sprintf("%s_forecast%d", p, forecast_day),
      sprintf("%s_forecast_%d", ep, forecast_day))
  } else if (identical(product, "calibrated")) {
    c("cams_ra_corr_ugm3", "pm2_5_calibrated", "media_pm2_5_calibrated",
      sprintf("%s_calibrated", p), sprintf("%s_reanalise", p))
  } else {
    c(sprintf("media_%s_reanalyze", p), sprintf("media_%s_reanalysis", p),
      sprintf("%s_reanalise", p), sprintf("%s_reanalyze", p),
      sprintf("%s_reanalysis", p), sprintf("media_%s", p), p, ep)
  }
}

#' @noRd
.item_value_for <- function(item, pollutant, product, forecast_day = 0) {
  if (is.null(item) || !is.list(item)) return(NA_real_)
  for (k in .value_keys(pollutant, product, forecast_day)) {
    v <- item[[k]]
    if (is.null(v) || length(v) != 1) next
    if (is.numeric(v)) return(as.numeric(v))
    if (is.character(v) && grepl("^-?[0-9]+([.,][0-9]+)?$", trimws(v))) {
      return(as.numeric(sub(",", ".", v)))
    }
  }
  v <- .item_value(item)
  if (is.null(v)) NA_real_ else v
}

# True when SISAM answered with an error marker instead of data
#' @noRd
.response_has_error <- function(obj) {
  if (is.null(obj)) return(TRUE)
  if (!is.list(obj)) return(FALSE)
  if (!is.null(obj$timelineError)) return(TRUE)
  if (!is.null(obj$error)) return(TRUE)
  for (el in obj) {
    if (is.list(el) && !is.null(el$error)) return(TRUE)
  }
  FALSE
}

#' @noRd
.item_code <- function(item) {
  if (!is.list(item)) return(NA_character_)
  for (k in c("codigo", "id_municipio", "CD_MUN", "cd_mun", "cod_mun",
              "codigo_municipio")) {
    v <- item[[k]]
    if (!is.null(v) && length(v) == 1 && nzchar(as.character(v))) {
      return(as.character(v))
    }
  }
  NA_character_
}

# Pull the municipalities out of a /api/pollution payload
#' @noRd
.extract_items <- function(payload, pollutant) {
  info <- .pollutant_info(pollutant)
  for (k in c(paste0(info$endpoint, "_data"), paste0(info$pollutant, "_data"),
              "municipios", "data")) {
    if (!is.null(payload[[k]])) {
      obj <- payload[[k]]
      if (is.list(obj) && !is.null(obj$error)) {
        stop("SISAM returned an error for ", pollutant, ": ", obj$error,
             "\nThe data backend may be down; check with sisam_status().",
             call. = FALSE)
      }
      if (is.list(obj) && !is.null(obj$municipios)) return(obj$municipios)
      if (is.list(obj) && is.null(names(obj))) return(obj)
      return(list())
    }
  }
  list()
}

#' @noRd
.parse_forecast <- function(payload, pollutant, forecast_day = 0) {
  items <- .extract_items(payload, pollutant)
  empty <- data.frame(code = character(), value = numeric(),
                      stringsAsFactors = FALSE)
  if (length(items) == 0) return(empty)
  out <- data.frame(
    code  = vapply(items, .item_code, character(1)),
    value = vapply(items, .item_value_for, numeric(1), pollutant = pollutant,
                   product = "forecast", forecast_day = forecast_day),
    stringsAsFactors = FALSE
  )
  out[!is.na(out$code) & !is.na(out$value), , drop = FALSE]
}

# Parse the daily timeline embedded in the /reanalise page
#' @noRd
.parse_timeline <- function(page, pollutant, product = "reanalysis") {
  timeline <- page$timeline
  if (is.null(timeline) || length(timeline) == 0) {
    return(data.frame(date = as.Date(character()), value = numeric()))
  }
  out <- data.frame(
    date  = as.Date(vapply(timeline, function(it) {
      d <- it$data %||% it$data_pas %||% it$date
      if (is.null(d)) NA_character_ else substr(as.character(d), 1, 10)
    }, character(1))),
    value = vapply(timeline, .item_value_for, numeric(1),
                   pollutant = pollutant, product = product),
    stringsAsFactors = FALSE
  )
  out[!is.na(out$date) & !is.na(out$value), , drop = FALSE]
}

#' @noRd
.progress_bar <- function(n, label = "Downloading SISAM data") {
  utils::txtProgressBar(min = 0, max = n, style = 3, label = label)
}
