# CEE 9535 Assignment 4: Algonquin Park East Gate temperature comparison
# Save in R/A4_analysis.R. Run from the REPOSITORY ROOT:
# Rscript R/A4_analysis.R
# Offline analysis. Raw files are read only. No interactive file selection.
# Bootstrap uses base R; digest records the input SHA-256 checksums.

SEED <- 9535L
B <- 2000L
set.seed(SEED)
started <- proc.time()[['elapsed']]

grid_file <- 'data/raw/daymet_algonquin_2005_2025.csv'
obs_file <- 'data/raw/eccc_algonquin_6080192_2005_2025.csv'
stopifnot(file.exists(grid_file), file.exists(obs_file))
if (!requireNamespace('digest', quietly = TRUE)) {
  stop('Install digest during environment setup before running this analysis.')
}
for (folder in c('data/processed', 'results', 'figures')) {
  dir.create(folder, recursive = TRUE, showWarnings = FALSE)
}

# 1. Read the downloaded files without altering them.
header <- readLines(grid_file, n = 6L, warn = FALSE)
dm <- read.csv(grid_file, skip = 6L, check.names = FALSE)
obs <- read.csv(obs_file, check.names = FALSE, na.strings = c('', 'NA'))
needed_dm <- c('year', 'yday', 'tmax (deg c)', 'tmin (deg c)')
needed_obs <- c('CLIMATE_IDENTIFIER', 'LOCAL_DATE', 'MEAN_TEMPERATURE',
                'MEAN_TEMPERATURE_FLAG')
stopifnot(all(needed_dm %in% names(dm)), all(needed_obs %in% names(obs)))
stopifnot(all(as.character(obs$CLIMATE_IDENTIFIER) == '6080192'))

# Daymet yday counts actual calendar days; leap years omit December 31.
# Keep February 29. Do not shift dates after February or fill December 31.
dm$date <- as.Date(paste0(dm$year, '-01-01')) + dm$yday - 1L
dm$grid <- (dm[['tmax (deg c)']] + dm[['tmin (deg c)']]) / 2
bad_dm <- !is.finite(dm[['tmax (deg c)']]) |
  !is.finite(dm[['tmin (deg c)']]) |
  dm[['tmax (deg c)']] <= -9990 | dm[['tmin (deg c)']] <= -9990
dm$grid[bad_dm] <- NA_real_
obs$date <- as.Date(substr(obs$LOCAL_DATE, 1L, 10L))
flag <- trimws(as.character(obs$MEAN_TEMPERATURE_FLAG))
flag[is.na(flag)] <- ''
obs$flag <- flag
obs$obs_all <- obs$MEAN_TEMPERATURE
# Main analysis: exclude missing, estimated, and any other flagged readings.
obs$obs <- ifelse(flag == '' & is.finite(obs$obs_all), obs$obs_all, NA_real_)

calendar_dates <- seq(as.Date('2005-01-01'), as.Date('2025-12-31'), by = 'day')
expected_dm <- calendar_dates[format(calendar_dates, '%m-%d') != '12-31' |
  !(as.integer(format(calendar_dates, '%Y')) %% 4L == 0L)]
stopifnot(!anyNA(dm$date), !anyNA(obs$date),
          anyDuplicated(dm$date) == 0L, anyDuplicated(obs$date) == 0L,
          setequal(dm$date, expected_dm), setequal(obs$date, calendar_dates),
          all(dm$yday >= 1L & dm$yday <= 365L))
stopifnot(!any(dm[['tmax (deg c)']] < dm[['tmin (deg c)']], na.rm = TRUE))

flags <- as.data.frame(table(ifelse(flag == '', 'blank', flag)),
                       stringsAsFactors = FALSE)
names(flags) <- c('flag', 'records')
write.csv(flags, 'results/station_flags.csv', row.names = FALSE)

# Independent point check: the original project CSV 05.csv records -7.3 C
# for the station on 2005-01-01. This checks one returned value, not all years.
check_first <- obs$obs_all[obs$date == as.Date('2005-01-01')]
stopifnot(length(check_first) == 1L, abs(check_first - (-7.3)) < 1e-8)
input_checks <- data.frame(
  source = c('Daymet V4 R1', 'ECCC 6080192'),
  expected_records = c(length(expected_dm), length(calendar_dates)),
  actual_records = c(nrow(dm), nrow(obs)),
  valid_main_temperature = c(sum(is.finite(dm$grid)), sum(is.finite(obs$obs))),
  sha256 = vapply(c(grid_file, obs_file), function(f) {
    digest::digest(file = f, algo = 'sha256')
  }, character(1)),
  row.names = NULL
)
write.csv(input_checks, 'results/input_checks.csv', row.names = FALSE)

# 2. Completeness is assessed separately for each series against calendar days.
# The ECCC LOCAL_DATE is a local calendar label, not converted from UTC.
# Pair nominal calendar dates; exact station observation-day boundaries must
# be discussed in the data card rather than inferred from a midnight label.
all_days <- merge(data.frame(date = calendar_dates),
                  dm[, c('date', 'grid')], by = 'date', all.x = TRUE)
all_days <- merge(all_days, obs[, c('date', 'obs')], by = 'date', all.x = TRUE)
all_days <- all_days[order(all_days$date), ]
all_days$year <- as.integer(format(all_days$date, '%Y'))
completeness <- do.call(rbind, lapply(2005:2025, function(y) {
  x <- all_days[all_days$year == y, ]
  data.frame(year = y, calendar_days = nrow(x),
    station_days = sum(is.finite(x$obs)),
    daymet_days = sum(is.finite(x$grid)),
    paired_days = sum(is.finite(x$obs) & is.finite(x$grid)))
}))
completeness$station_fraction <- with(completeness, station_days/calendar_days)
completeness$daymet_fraction <- with(completeness, daymet_days/calendar_days)
completeness$eligible <- with(completeness,
  station_fraction >= 0.9 & daymet_fraction >= 0.9)
eligible_years <- completeness$year[completeness$eligible]
stopifnot(length(eligible_years) >= 5L)
write.csv(completeness, 'results/year_completeness.csv', row.names = FALSE)
paired <- all_days[all_days$year %in% eligible_years &
                    is.finite(all_days$obs) & is.finite(all_days$grid), ]
paired$month <- as.integer(format(paired$date, '%m'))
paired$error <- paired$grid - paired$obs
write.csv(paired, 'data/processed/paired_temperature.csv', row.names = FALSE)

# 3. Bias CI: resample WHOLE YEARS, preserving all paired days in each year.
bootstrap_bias <- function(d, B = 2000L) {
  sums <- tapply(d$grid - d$obs, d$year, sum)
  counts <- tapply(d$grid - d$obs, d$year, length)
  draws <- replicate(B, {
    ids <- sample.int(length(sums), length(sums), replace = TRUE)
    sum(sums[ids]) / sum(counts[ids])
  })
  unname(quantile(draws, c(0.025, 0.975)))
}
metrics <- function(d, label) {
  ci <- bootstrap_bias(d, B)
  data.frame(comparison = label, first_year = min(d$year),
    last_year = max(d$year), eligible_years = length(unique(d$year)),
    paired_steps = nrow(d), station_mean_C = mean(d$obs),
    daymet_mean_C = mean(d$grid), bias_C = mean(d$grid-d$obs),
    bias_lower_95_C = ci[1], bias_upper_95_C = ci[2],
    pearson = cor(d$obs, d$grid), rmse_C = sqrt(mean((d$grid-d$obs)^2)),
    temperature_ratio = 'not applicable (Celsius temperature)',
    bootstrap_replicates = B, seed = SEED)
}
comparison <- metrics(paired, 'Paired daily mean temperature')
write.csv(comparison, 'results/compare_table.csv', row.names = FALSE)

# 4. Project-relevant statistic: monthly seasonal cycle and August mean.
# Monthly means use identical paired days and require >=90% of calendar days.
monthly <- do.call(rbind, lapply(split(paired, interaction(
  paired$year, paired$month, drop = TRUE)), function(x) {
    month_start <- as.Date(sprintf('%04d-%02d-01', x$year[1], x$month[1]))
    days <- as.integer(seq(month_start, by = 'month', length.out = 2L)[2]-month_start)
    data.frame(year = x$year[1], month = x$month[1], paired_days = nrow(x),
      calendar_days = days, obs = mean(x$obs), grid = mean(x$grid),
      eligible_month = nrow(x)/days >= 0.9)
}))
monthly <- monthly[order(monthly$year, monthly$month), ]
rownames(monthly) <- NULL
write.csv(monthly, 'results/monthly_means.csv', row.names = FALSE)
good_months <- monthly[monthly$eligible_month, ]
seasonal <- aggregate(cbind(obs, grid) ~ month, good_months, mean)
names(seasonal)[2:3] <- c('station_mean_C', 'daymet_mean_C')
seasonal$years <- as.integer(table(factor(good_months$month, levels = seasonal$month)))
write.csv(seasonal, 'results/seasonal_cycle.csv', row.names = FALSE)
august <- good_months[good_months$month == 8L, ]
stopifnot(nrow(august) >= 5L)
august_comparison <- metrics(august, 'Paired August mean temperature')
write.csv(august_comparison, 'results/august_comparison.csv', row.names = FALSE)

# Sensitivity: retain estimated values E (but still exclude M/other flags).
obs_sens <- obs[, c('date', 'obs_all', 'flag')]
obs_sens$obs <- ifelse(obs_sens$flag %in% c('', 'E') &
                       is.finite(obs_sens$obs_all), obs_sens$obs_all, NA_real_)
sens <- merge(dm[, c('date', 'grid')], obs_sens[, c('date', 'obs')], by = 'date')
sens$year <- as.integer(format(sens$date, '%Y'))
# Hold the main analysis's eligible years fixed to isolate the flag decision.
sens <- sens[sens$year %in% eligible_years &
               is.finite(sens$obs) & is.finite(sens$grid), ]
sensitivity <- data.frame(
  treatment = c('exclude E (main)', 'retain E (same eligible years)'),
  paired_days = c(nrow(paired), nrow(sens)),
  bias_C = c(mean(paired$error), mean(sens$grid-sens$obs)),
  rmse_C = c(sqrt(mean(paired$error^2)), sqrt(mean((sens$grid-sens$obs)^2)))
)
write.csv(sensitivity, 'results/flag_sensitivity.csv', row.names = FALSE)

# 5. Figures. Missing/unqualified dates remain NA so lines do not bridge gaps.
plot_daily <- all_days
plot_daily[!plot_daily$year %in% eligible_years, c('obs', 'grid')] <- NA_real_
png('figures/compare.png', width = 1800, height = 760, res = 160)
par(mfrow = c(1, 2), mar = c(4.5, 4.5, 2, 1), oma = c(0, 0, 2.5, 0))
plot(plot_daily$date, plot_daily$obs, type = 'l', col = 'grey35',
     xlab = 'Calendar date', ylab = 'Daily mean temperature (deg C)',
     ylim = range(c(paired$obs, paired$grid)))
lines(plot_daily$date, plot_daily$grid, col = adjustcolor('steelblue', 0.6))
legend('topleft', c('ECCC station', 'Daymet grid cell'),
       col = c('grey35', 'steelblue'), lty = 1, bty = 'n', cex = 0.8)
lims <- range(c(paired$obs, paired$grid))
plot(paired$obs, paired$grid, xlim = lims, ylim = lims, asp = 1,
     pch = 16, cex = 0.35, col = adjustcolor('steelblue', 0.25),
     xlab = 'ECCC daily mean temperature (deg C)',
     ylab = 'Daymet daily mean temperature (deg C)')
abline(0, 1, col = 'grey35', lty = 2)
mtext('Daymet V4 R1 vs ECCC | Algonquin Park East Gate | 2005-2025',
      outer = TRUE, side = 3, line = 0.5, cex = 0.95)
dev.off()

png('figures/project_temperature.png', width = 1800, height = 760, res = 160)
par(mfrow = c(1, 2), mar = c(4.5, 4.5, 2, 1), oma = c(0, 0, 2.5, 0))
plot(seasonal$month, seasonal$station_mean_C, type = 'o', pch = 16,
     xaxt = 'n', xlab = 'Month', ylab = 'Monthly mean temperature (deg C)',
     ylim = range(c(seasonal$station_mean_C, seasonal$daymet_mean_C)))
axis(1, at = 1:12, labels = month.abb)
lines(seasonal$month, seasonal$daymet_mean_C, type = 'o', pch = 15,
      col = 'steelblue')
legend('topleft', c('ECCC station', 'Daymet grid cell'),
       col = c('black', 'steelblue'), lty = 1, pch = c(16, 15), bty = 'n', cex = 0.8)
plot(august$year, august$obs, type = 'p', pch = 16,
     xlab = 'Year', ylab = 'August mean temperature (deg C)',
     ylim = range(c(august$obs, august$grid)))
points(august$year, august$grid, pch = 15, col = 'steelblue')
segments(august$year, august$obs, august$year, august$grid, col = 'grey65')
mtext('Daymet V4 R1 vs ECCC | Algonquin East Gate | eligible years in 2005-2025',
      outer = TRUE, side = 3, line = 0.5, cex = 0.9)
dev.off()

# 6. Reproduction checks and recorded software information.
numbers <- comparison[, vapply(comparison, is.numeric, logical(1))]
stopifnot(nrow(paired) > 0L, all(is.finite(as.matrix(numbers))),
          all(abs(paired$grid) < 70), all(abs(paired$obs) < 70),
          all(file.exists(c('figures/compare.png', 'results/compare_table.csv',
                            'figures/project_temperature.png'))))
capture.output(sessionInfo(), file = 'results/sessionInfo.txt')
cat('\nEligible years:', paste(eligible_years, collapse = ', '), '\n')
cat('Paired days:', nrow(paired), '\n')
print(comparison, row.names = FALSE, digits = 5)
print(august_comparison, row.names = FALSE, digits = 5)
print(sensitivity, row.names = FALSE, digits = 5)
cat('Elapsed seconds:', round(proc.time()[['elapsed']]-started, 2), '\n')
cat('Done: figures/compare.png and results/compare_table.csv\n')
