test_that("sisam_coverage reports the windows published by SISAM", {
  use_temp_cache()
  httr2::local_mocked_responses(function(req) mk_json(req, config_obj()))
  cov <- sisam_coverage()
  expect_equal(cov$product, c("reanalysis", "forecast", "calibrated"))
  expect_equal(cov$start[1], as.Date("2010-01-01"))
  expect_equal(cov$end[1], as.Date("2025-12-31"))
  cal <- sisam_coverage("calibrated", municipality = "Rio de Janeiro")
  expect_equal(cal$product, "calibrated")
  expect_equal(cal$start, as.Date("2015-01-01"))
  expect_equal(cal$note, "ok")
})

test_that("sisam_status reports each endpoint", {
  use_temp_cache()
  mock <- function(req) {
    if (grepl("downloads/config", req$url)) return(mk_json(req, config_obj()))
    if (grepl("/api/pollution/pm25", req$url)) {
      return(mk_json(req, forecast_obj("pm25", list("3550308" = 1))))
    }
    q <- httr2::url_parse(req$url)$query
    mk_response(req, reanalysis_html(q$municipio,
                                     as.Date(q$data_inicio) + 0:6, 4,
                                     "media_pm2_5_reanalyze"), type = "text/html")
  }
  httr2::local_mocked_responses(mock)
  out <- sisam_status(show_progress = FALSE)
  expect_equal(out$check, c("Portal configuration", "Pollutant API (today's forecast)",
                            "Historical series (reanalysis)"))
  expect_true(all(out$ok))
  expect_equal(out$message[3], "7 days")
})
