# -----------------------------------------------------------------------------
# sisamR 0.2.0 - basic usage examples
# Run with:  source("examples/basic_usage.R")
# -----------------------------------------------------------------------------
library(sisamR)

# --- Example 1: PM2.5 and PM10 for two municipalities, one month ------------
df_sp <- download_sisam(
  start_date_str        = "01/08/2024",
  end_date_str          = "31/08/2024",
  target_pollutants     = c("pm2_5", "pm10"),
  target_municipalities = c("Sao Paulo", "Campinas"),
  target_states         = "SP"
)
head(df_sp)

# --- Example 2: a whole state, all pollutants -------------------------------
df_sp_all <- download_sisam("01/06/2024", "30/06/2024", target_states = "SP")

# --- Example 3: multi-year reanalysis of one municipality -------------------
df_hist <- download_sisam("01/01/2010", "31/12/2025",
                          target_pollutants = "pm2_5",
                          target_municipalities = "Campinas")

# --- Example 4: 2026 data through the operational forecast ------------------
df_2026 <- download_sisam("01/11/2026", "30/11/2026",
                          target_pollutants = "pm2_5",
                          target_states = c("SP", "RJ"),
                          product = "forecast", sleep_sec = 0.5)

# --- Example 5: calibrated PM2.5 --------------------------------------------
df_cal <- download_sisam("01/01/2023", "31/12/2023",
                         target_pollutants = "pm2_5",
                         target_municipalities = "Sao Paulo",
                         product = "calibrated")

# --- Example 6: weekly / monthly / annual summaries (long and wide) ---------
monthly <- aggregate_sisam(df_2026, "monthly", target_municipalities = "Campinas",
                           stats = c("mean", "median", "min", "max", "cv"))
weekly  <- aggregate_sisam(df_2026, "weekly", target_pollutants = "pm2_5",
                           stats = "mean")
wide    <- aggregate_sisam(df_2026, "annual", format = "wide",
                           stats = c("mean", "max", "cv"))
print(monthly)
print(wide)

# --- Example 7: export ------------------------------------------------------
# write.csv(df_sp, "sisam_SP_aug2024.csv", row.names = FALSE)
