# Run once from the repository root: Rscript R/setup.R
options(repos = c(CRAN = 'https://cloud.r-project.org'))
options(renv.config.consent = TRUE)
if (!requireNamespace('renv', quietly = TRUE)) install.packages('renv')
if (file.exists('renv.lock')) {
  renv::restore(prompt = FALSE)
} else {
  renv::init(bare = TRUE, restart = FALSE)
  renv::install(c('jsonlite@2.0.0', 'digest@0.6.39'))
  renv::snapshot(packages = c('jsonlite', 'digest'), prompt = FALSE)
}
cat('Environment ready. Commit renv.lock, .Rprofile and renv/activate.R.\n')
