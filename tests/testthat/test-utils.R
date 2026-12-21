test_that("dates are parsed in several formats", {
  d <- as.Date("2024-08-01")
  expect_equal(.parse_date("01/08/2024"), d)
  expect_equal(.parse_date("2024-08-01"), d)
  expect_equal(.parse_date("2024/08/01"), d)
  expect_equal(.parse_date("01-08-2024"), d)
  expect_equal(.parse_date("20240801"), d)
  expect_equal(.parse_date(d), d)
  expect_error(.parse_date("31/02/2024", "start_date_str"), "start_date_str")
})

test_that("periods are split into blocks of at most 366 days", {
  b <- .split_period(as.Date("2010-01-01"), as.Date("2012-01-01"))
  expect_length(b, 2)
  expect_equal(b[[1]]$start, as.Date("2010-01-01"))
  expect_equal(b[[1]]$end, as.Date("2011-01-01"))   # 366 days
  expect_equal(b[[2]]$start, as.Date("2011-01-02"))
  expect_equal(b[[2]]$end, as.Date("2012-01-01"))
  expect_equal(.split_period(as.Date("2024-01-01"), as.Date("2024-12-31")),
               list(list(start = as.Date("2024-01-01"),
                         end = as.Date("2024-12-31"))))
})

test_that("pollutant names and aliases resolve", {
  expect_equal(.resolve_pollutants(NULL), c("pm2_5", "pm10", "o3", "no2", "so2", "co"))
  expect_equal(.resolve_pollutants("ALL"), c("pm2_5", "pm10", "o3", "no2", "so2", "co"))
  expect_equal(.resolve_pollutants(c("PM2.5", "mp10", "ozone")),
               c("pm2_5", "pm10", "o3"))
  expect_equal(.resolve_pollutants(c("pm2_5", "pm25")), "pm2_5")
  expect_error(.resolve_pollutants("ch4"), "Unknown pollutant")
})

test_that("states accept codes and names", {
  expect_equal(.state_abbr("SP"), "SP")
  expect_equal(.state_abbr("sp"), "SP")
  expect_equal(.state_abbr("São Paulo"), "SP")
  expect_equal(.state_abbr("SAO PAULO"), "SP")
  expect_equal(.resolve_states(c("Rio de Janeiro", "SP")), c("RJ", "SP"))
  expect_null(.resolve_states(NULL))
  expect_error(.resolve_states("XX"), "Unknown state")
})

test_that("municipalities resolve by name, code and state", {
  m <- .resolve_municipalities("Campinas", "SP")
  expect_equal(m$code, "3509502")
  m <- .resolve_municipalities("3509502")
  expect_equal(m$uf, "SP")
  m <- .resolve_municipalities(c("Niterói", "Rio de Janeiro"), "RJ")
  expect_equal(nrow(m), 2)
  sp <- .resolve_municipalities(states = "SP")
  expect_true(all(sp$uf == "SP"))
  expect_gt(nrow(sp), 600)
  expect_error(.resolve_municipalities("Atlantida"), "Municipality not found")
})

test_that("municipality list can be filtered and searched", {
  rj <- sisam_municipalities("RJ")
  expect_true(all(rj$uf == "RJ"))
  expect_equal(names(rj), c("code", "municipality", "state", "uf"))
  hit <- sisam_municipalities(search = "sao paulo")
  expect_true("3550308" %in% hit$code)
  expect_equal(nrow(sisam_municipalities()), 5573)
})

test_that("pollutant table lists units and products", {
  p <- sisam_pollutants()
  expect_equal(p$pollutant, c("pm2_5", "pm10", "o3", "no2", "so2", "co"))
  expect_equal(p$unit[p$pollutant == "co"], "ppm")
  expect_equal(p$pollutant[p$calibrated], "pm2_5")
})

test_that("error payloads are detected", {
  expect_true(.response_has_error(list(timeline = list(), timelineError = "x")))
  expect_true(.response_has_error(list(pm25_data = list(error = "db down"))))
  expect_false(.response_has_error(list(timeline = list(list(data = "2024-01-01")))))
})

test_that("timelines and forecast payloads are parsed", {
  js <- .html_json(reanalysis_html("Campinas",
                                   as.Date(c("2024-08-01", "2024-08-02")), 12.5),
                   "reanalise-page-data")
  tl <- .parse_timeline(js, "pm2_5")
  expect_equal(tl$date, as.Date(c("2024-08-01", "2024-08-02")))
  expect_equal(tl$value, c(12.5, 12.5))

  js2 <- .html_json(reanalysis_html("SP", as.Date("2024-08-01"), 3,
                                    key = "cams_ra_corr_ugm3"),
                    "reanalise-page-data")
  expect_equal(.parse_timeline(js2, "pm2_5", "calibrated")$value, 3)

  fc <- .parse_forecast(forecast_obj(vals = list("3550308" = 13.1)), "pm2_5")
  expect_equal(fc$code, "3550308")
  expect_equal(fc$value, 13.1)
  expect_equal(.parse_timeline(list(timeline = list()), "pm2_5")$value,
               numeric())
})
