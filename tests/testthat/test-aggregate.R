make_df <- function() {
  d <- seq(as.Date("2025-01-01"), as.Date("2025-12-31"), by = "day")
  data.frame(
    date = d, year = as.integer(format(d, "%Y")),
    municipality_code = rep(c("3550308", "3509502"), each = length(d)),
    municipality = rep(c("São Paulo", "Campinas"), each = length(d)),
    state = "São Paulo", uf = "SP",
    pollutant = "pm2_5", pollutant_name = "Fine particulate matter (PM2.5)",
    value = c(rep(10, length(d)), rep(20, length(d))),
    unit = "µg/m³", product = "reanalysis", stringsAsFactors = FALSE
  )
}

test_that("monthly aggregation computes all statistics", {
  df <- make_df()
  m <- aggregate_sisam(df, "monthly")
  expect_equal(nrow(m), 24)
  jan <- m[m$municipality == "São Paulo" & m$period == "2025-01", ]
  expect_equal(jan$date_start, as.Date("2025-01-01"))
  expect_equal(jan$date_end, as.Date("2025-01-31"))
  expect_equal(jan$n_days, 31L)
  expect_equal(jan$mean, 10)
  expect_equal(jan$median, 10)
  expect_equal(jan$min, 10)
  expect_equal(jan$max, 10)
  expect_equal(jan$cv, 0)
  expect_equal(m$mean[m$municipality == "Campinas" & m$period == "2025-02"], 20)
})

test_that("weekly, annual and daily periods work", {
  df <- make_df()
  w <- aggregate_sisam(df, "weekly", stats = "mean")
  expect_true("2025-W01" %in% w$period)
  expect_equal(w$date_start[w$period == "2025-W01"][1], as.Date("2024-12-30"))
  expect_true(all(w$n_days <= 7))
  y <- aggregate_sisam(df, "annual", stats = "mean")
  expect_equal(y$period, c("2025", "2025"))
  expect_equal(y$n_days, c(365L, 365L))
  dd <- aggregate_sisam(df, "daily", target_municipalities = "Campinas",
                        stats = "mean")
  expect_equal(nrow(dd), 365)
  expect_equal(dd$period[1], "2025-01-01")
})

test_that("coefficient of variation and sd are computed", {
  df <- make_df()
  df$value[1] <- 20            # one 20 among 10s for São Paulo, Jan 1
  m <- aggregate_sisam(df, "monthly", stats = c("mean", "sd", "cv"),
                       target_municipalities = "Sao Paulo")
  v <- c(20, rep(10, 30))
  expect_equal(m$mean[1], mean(v))
  expect_equal(m$sd[1], stats::sd(v))
  expect_equal(m$cv[1], stats::sd(v) / mean(v) * 100)
})

test_that("filters select pollutants, states and municipalities", {
  df <- make_df()
  df2 <- df
  df2$pollutant <- "pm10"
  df2$value <- df2$value * 2
  both <- rbind(df, df2)
  m <- aggregate_sisam(both, "annual", target_pollutants = "MP10",
                       target_states = "SP")
  expect_equal(unique(m$pollutant), "pm10")
  expect_equal(sort(m$mean), c(20, 40))
  expect_error(aggregate_sisam(both, "annual", target_states = "RJ"),
               "No rows")
  expect_error(aggregate_sisam(both, "annual", stats = "mode"), "Unknown")
  expect_error(aggregate_sisam(data.frame(x = 1)), "download_sisam")
})

test_that("NA values are ignored or kept", {
  df <- make_df()
  df$value[1:5] <- NA
  m <- aggregate_sisam(df, "monthly", target_municipalities = "Sao Paulo")
  expect_equal(m$n_days[1], 26L)
  expect_equal(m$mean[1], 10)
  m2 <- aggregate_sisam(df, "monthly", target_municipalities = "Sao Paulo",
                        na_rm = FALSE)
  expect_true(is.na(m2$mean[1]))
})

test_that("wide format puts pollutants side by side", {
  df <- make_df()
  df10 <- df
  df10$pollutant <- "pm10"
  df10$value <- df10$value * 2
  both <- rbind(df, df10)
  w <- aggregate_sisam(both, "monthly", target_municipalities = "Campinas",
                       stats = c("mean", "max", "cv"), format = "wide")
  expect_equal(nrow(w), 12)
  expect_true(all(c("pm2_5_mean", "pm2_5_max", "pm2_5_cv", "pm10_mean",
                    "pm10_max", "pm10_cv", "n_days_pm2_5", "n_days_pm10") %in%
                  names(w)))
  expect_equal(w$pm2_5_mean, rep(20, 12))
  expect_equal(w$pm10_mean, rep(40, 12))
  expect_false("pollutant" %in% names(w))
  expect_error(aggregate_sisam(both, "monthly", format = "matrix"), "one of")
})
