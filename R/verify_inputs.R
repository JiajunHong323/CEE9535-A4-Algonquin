# Offline checksum verification: Rscript R/verify_inputs.R
if (!requireNamespace('digest', quietly = TRUE)) stop('Run R/setup.R first.')
manifest <- read.table('data/raw/CHECKSUMS.txt', header = FALSE,
                       col.names = c('sha256', 'file'), stringsAsFactors = FALSE)
for (i in seq_len(nrow(manifest))) {
  path <- file.path('data/raw', manifest$file[i])
  stopifnot(file.exists(path))
  actual <- digest::digest(file = path, algo = 'sha256')
  if (!identical(actual, manifest$sha256[i])) stop('Checksum mismatch: ', path)
  cat('OK:', path, '\n')
}
