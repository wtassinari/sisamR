test_that("reanalysis download returns a tidy data frame", {
  use_temp_cache()
  calls <- 0L
  mock <- function(req) {
    if (grepl("downloads/config", req$url)) return(mk_json(req, config_obj()))
    if (grepl("/reanalise", req$url)) {
      calls <<- calls + 1L
      q <- httr2::url_parse(req$url)$query
      key <- switch(q$poluente,
                    pm25 = "media_pm2_5_reanalyze",
                    pm10 = "media_pm10_reanalyze")
      val <- if (q$poluente == "pm25") 12.5 else 40
      return(mk_response(req, reanalysis_html(q$municipio,
                                              as.Date(c("2024-08-01", "2024-08-02")),
                                              val, key), type = "text/html"))
    }
    stop("Unexpected request: ", req$url)
  }
  httr2::local_mocked_responses(mock)

  df <- download_sisam("01/08/2024", "02/08/2024",
                       target_pollutants = c("pm2_5", "pm10"),
                       target_municipalities = "Campinas", target_states = "SP",
                       sleep_sec = 0, show_progress = FALSE)
  expect_s3_class(df, "data.frame")
  expect_equal(names(df), c("date", "year", "municipality_code", "municipality",
                            "state", "uf", "pollutant", "pollutant_name",
                            "value", "unit", "product"))
  expect_equal(nrow(df), 4)
  expect_equal(calls, 2)
  expect_equal(df$municipality_code, rep("3509502", 4))
  expect_equal(df$uf, rep("SP", 4))
  expect_equal(df$state, rep("São Paulo", 4))
  expect_equal(df$year, rep(2024L, 4))
  expect_equal(df$value[df$pollutant == "pm2_5"], c(12.5, 12.5))
  expect_equal(df$value[df$pollutant == "pm10"], c(40, 40))
  expect_true(all(df$product == "reanalysis"))
  expect_s3_class(df$date, "Date")

  # Second call is served from the cache: no new reanalysis request
  df2 <- download_sisam("01/08/2024", "02/08/2024",
                        target_pollutants = c("pm2_5", "pm10"),
                        target_municipalities = "Campinas",
                        target_states = "SP", sleep_sec = 0,
                        show_progress = FALSE)
  expect_equal(calls, 2)
  expect_equal(nrow(df2), 4)
})

test_that("whole states are accepted in the reanalysis", {
  use_temp_cache()
  n_mun <- 0L
  mock <- function(req) {
    if (grepl("downloads/config", req$url)) return(mk_json(req, config_obj()))
    n_mun <<- n_mun + 1L
    q <- httr2::url_parse(req$url)$query
    mk_response(req, reanalysis_html(q$municipio, as.Date("2024-08-01"), 5,
                                     "media_pm2_5_reanalyze"), type = "text/html")
  }
  httr2::local_mocked_responses(mock)
  df <- download_sisam("01/08/2024", "01/08/2024", target_pollutants = "pm2_5",
                       target_states = "AC", sleep_sec = 0,
                       show_progress = FALSE)
  expect_equal(n_mun, nrow(sisam_municipalities("AC")))
  expect_equal(nrow(df), n_mun)
  expect_true(all(df$uf == "AC"))
})

test_that("forecast download filters by state and municipality", {
  use_temp_cache()
  vals <- list("3550308" = 13.1, "3509502" = 9.4, "3304557" = 7.7,
               "5300108" = 2.2)
  mock <- function(req) {
    if (grepl("downloads/config", req$url)) return(mk_json(req, config_obj()))
    if (grepl("/api/pollution/pm25", req$url)) {
      return(mk_json(req, forecast_obj("pm25", vals)))
    }
    stop("Unexpected request: ", req$url)
  }
  httr2::local_mocked_responses(mock)

  sp <- download_sisam("01/03/2026", "02/03/2026", target_pollutants = "pm2_5",
                       target_states = "SP", product = "forecast",
                       sleep_sec = 0, show_progress = FALSE)
  expect_equal(nrow(sp), 4)             # 2 municipalities x 2 days
  expect_setequal(sp$municipality_code, c("3550308", "3509502"))
  expect_equal(unique(sp$date), as.Date(c("2026-03-01", "2026-03-02")))
  expect_true(all(sp$product == "forecast"))

  one <- download_sisam("01/03/2026", "01/03/2026", target_pollutants = "pm2_5",
                        target_municipalities = "Rio de Janeiro",
                        product = "forecast", sleep_sec = 0,
                        show_progress = FALSE)
  expect_equal(one$municipality_code, "3304557")
  expect_equal(one$value, 7.7)
})

test_that("periods outside the coverage are clipped or rejected", {
  use_temp_cache()
  mock <- function(req) {
    if (grepl("downloads/config", req$url)) return(mk_json(req, config_obj()))
    q <- httr2::url_parse(req$url)$query
    expect_equal(q$data_fim, "2025-12-31")
    mk_response(req, reanalysis_html(q$municipio, as.Date("2025-12-31"), 8,
                                     "media_pm2_5_reanalyze"), type = "text/html")
  }
  httr2::local_mocked_responses(mock)

  expect_output(
    df <- download_sisam("01/12/2025", "10/01/2026", target_pollutants = "pm2_5",
                         target_municipalities = "Campinas",
                         sleep_sec = 0),
    "clipped"
  )
  expect_equal(df$date, as.Date("2025-12-31"))

  expect_error(
    download_sisam("01/01/2026", "31/01/2026", target_pollutants = "pm2_5",
                   target_municipalities = "Campinas", show_progress = FALSE),
    "No SISAM reanalysis data"
  )
})

test_that("SISAM error payloads raise informative errors and are not cached", {
  use_temp_cache()
  n <- 0L
  mock <- function(req) {
    if (grepl("downloads/config", req$url)) return(mk_json(req, config_obj()))
    n <<- n + 1L
    js <- jsonlite::toJSON(list(timeline = list(),
                                timelineError = "invalid_payload"),
                           auto_unbox = TRUE)
    mk_response(req, paste0("<script id=\"reanalise-page-data\">", js,
                            "</script>"), type = "text/html")
  }
  httr2::local_mocked_responses(mock)
  expect_error(
    download_sisam("01/08/2024", "31/08/2024", target_pollutants = "pm2_5",
                   target_municipalities = "Campinas", sleep_sec = 0,
                   show_progress = FALSE),
    "invalid_payload"
  )
  expect_error(
    download_sisam("01/08/2024", "31/08/2024", target_pollutants = "pm2_5",
                   target_municipalities = "Campinas", sleep_sec = 0,
                   show_progress = FALSE)
  )
  expect_equal(n, 2L)
})

test_that("calibrated download clips to each municipality window", {
  use_temp_cache()
  mock <- function(req) {
    if (grepl("downloads/config", req$url)) return(mk_json(req, config_obj()))
    q <- httr2::url_parse(req$url)$query
    expect_equal(q$modo, "calibrado")
    expect_equal(q$data_inicio, "2019-01-01")
    expect_equal(q$data_fim, "2019-01-01")
    mk_response(req, reanalysis_html(q$municipio, as.Date("2019-01-01"), 15,
                                     "cams_ra_corr_ugm3"), type = "text/html")
  }
  httr2::local_mocked_responses(mock)
  expect_error(
    download_sisam("01/01/2019", "01/01/2019", target_pollutants = "pm10",
                   target_municipalities = "Campinas", product = "calibrated",
                   show_progress = FALSE),
    "only available for PM2.5"
  )
  expect_error(
    download_sisam("01/01/2019", "01/01/2019", target_pollutants = "pm2_5",
                   target_municipalities = "Campinas", product = "calibrated",
                   show_progress = FALSE),
    "No calibrated PM2.5"
  )
  df <- download_sisam("01/01/2019", "01/01/2019", target_pollutants = "pm2_5",
                       target_municipalities = "Sao Paulo",
                       product = "calibrated", sleep_sec = 0,
                       show_progress = FALSE)
  expect_equal(df$value, 15)
  expect_equal(df$product, "calibrated")
})

test_that("invalid arguments are rejected", {
  expect_error(download_sisam("31/08/2024", "01/08/2024", target_states = "SP"),
               "earlier")
  expect_error(download_sisam("01/08/2024", "31/08/2024"),
               "target_states")
  use_temp_cache()
  mock <- function(req) mk_json(req, config_obj())
  httr2::local_mocked_responses(mock)
  expect_error(download_sisam("01/08/2024", "31/08/2024", target_states = "SP",
                              product = "forecast", forecast_day = 9),
               "forecast_day")
})
