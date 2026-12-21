# Shared helpers for mocked SISAM responses

mk_response <- function(req, body, status = 200L, type = "application/json") {
  httr2::response(status_code = as.integer(status),
                  url = req$url,
                  headers = list(`content-type` = type),
                  body = charToRaw(enc2utf8(body)))
}

mk_json <- function(req, obj, ...) {
  mk_response(req, jsonlite::toJSON(obj, auto_unbox = TRUE, null = "null",
                                    digits = NA, ...))
}

config_obj <- function() {
  list(
    period_types = list(
      reanalyze = list(available = TRUE, label = "Reanálise",
                       min = "2010-01-01", max = "2025-12-31", rule = "2010-2025"),
      forecast = list(available = TRUE, label = "Previsão",
                      min = "2024-01-01", max = NULL, rule = "2024 onwards"),
      calibrado = list(available = TRUE, label = "Reanálise calibrada",
                       min = "2015-01-01", max = "2025-12-31", rule = "per municipality")
    ),
    calibrado = list(municipios = list(
      list(codigo = "3550308", nome = "São Paulo", uf = "SP",
           label = "São Paulo (SP)", min = "2015-01-01", max = "2025-12-31",
           message = "São Paulo (SP) possui dados calibrados de 2015 a 2025"),
      list(codigo = "3304557", nome = "Rio de Janeiro", uf = "RJ",
           label = "Rio de Janeiro (RJ)", min = "2015-01-01", max = "2025-12-31",
           message = "ok")
    ))
  )
}

reanalysis_html <- function(municipio, dates, value, key = "media_pm2_5_reanalyze",
                            extra = list()) {
  tl <- lapply(dates, function(d) {
    it <- list(CD_MUN = 3550308, data = paste0(format(d), " 00:00:00"),
               estado = toupper(municipio), municipio = toupper(municipio))
    it[[key]] <- value
    c(it, extra)
  })
  js <- jsonlite::toJSON(list(timeline = tl), auto_unbox = TRUE, digits = NA,
                         null = "null")
  paste0("<!doctype html><html><body><script type=\"application/json\" ",
         "id=\"reanalise-page-data\">", js, "</script></body></html>")
}

forecast_obj <- function(pollutant = "pm25", vals) {
  items <- lapply(names(vals), function(nm) {
    it <- list(CD_MUN = as.numeric(nm), data = "2026-03-01 00:00:00",
               estado = "X", municipio = "Y")
    it[[paste0(pollutant, "_forecast_0")]] <- vals[[nm]]
    it
  })
  out <- list()
  out[[paste0(pollutant, "_data")]] <- list(municipios = items)
  out
}

use_temp_cache <- function(env = parent.frame()) {
  d <- file.path(tempdir(), paste0("sisamR-cache-", sample.int(1e6, 1)))
  old <- getOption("sisamR.cache_dir")
  options(sisamR.cache_dir = d)
  withr::defer(options(sisamR.cache_dir = old), envir = env)
  invisible(d)
}

# Route mocked requests by URL
route <- function(handlers) {
  function(req) {
    url <- req$url
    for (h in handlers) {
      if (grepl(h$pattern, url)) return(h$fun(req))
    }
    stop("Unexpected request: ", url)
  }
}
