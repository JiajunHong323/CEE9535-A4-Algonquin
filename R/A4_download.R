# Separate ONLINE retrieval command: Rscript R/A4_download.R
# Run from the repository root after R/setup.R. Existing inputs are never replaced.
for (pkg in c('jsonlite', 'digest')) {
  if (!requireNamespace(pkg, quietly = TRUE)) stop('Run R/setup.R first: missing ', pkg)
}
options(timeout = max(180, getOption('timeout')))
dir.create('data/raw', recursive = TRUE, showWarnings = FALSE)
stamp <- function() format(Sys.time(), '%Y-%m-%dT%H:%M:%SZ', tz = 'UTC')
sha <- function(f) digest::digest(file = f, algo = 'sha256')
log_record <- function(x) {
  x$client <- list(R = as.character(getRversion()),
    jsonlite = as.character(utils::packageVersion('jsonlite')),
    digest = as.character(utils::packageVersion('digest')))
  cat(jsonlite::toJSON(x, auto_unbox = TRUE, null = 'null'), '\n',
      file = 'data/raw/REQUESTS.jsonl', append = TRUE)
}

daymet_url <- paste0('https://daymet.ornl.gov/single-pixel/api/data?',
  'lat=45.53&lon=-78.27&vars=tmax,tmin&start=2005-01-01&end=2025-12-31')
daymet_file <- 'data/raw/daymet_algonquin_2005_2025.csv'
# This fresh verification request records a real timestamp even when the original
# Daymet download was not logged. It never substitutes a time for the original.
tmp <- tempfile(fileext = '.csv')
begin <- stamp()
download.file(daymet_url, tmp, mode = 'wb', method = 'libcurl', quiet = FALSE)
probe <- read.csv(tmp, skip = 6, check.names = FALSE)
stopifnot(nrow(probe) == 7665L,
  all(c('year', 'yday', 'tmax (deg c)', 'tmin (deg c)') %in% names(probe)))
already_present <- file.exists(daymet_file)
returned_sha <- sha(tmp)
same_bytes <- if (already_present) identical(returned_sha, sha(daymet_file)) else TRUE
log_record(list(event = if (already_present) 'verification_request' else 'download',
  source = 'Daymet V4 R1', request = daymet_url, utc_start = begin,
  utc_end = stamp(), file = basename(daymet_file), returned_sha256 = returned_sha,
  existing_file_unchanged = already_present, bytes_match = same_bytes))
if (!same_bytes) {
  unlink(tmp)
  stop('The live Daymet response differs from the archived input. Archived input retained; investigate before using new data.')
}
if (!already_present) stopifnot(file.copy(tmp, daymet_file, overwrite = FALSE))
unlink(tmp)

eccc_file <- 'data/raw/eccc_algonquin_6080192_2005_2025.csv'
if (!file.exists(eccc_file)) {
  next_url <- paste0('https://api.weather.gc.ca/collections/climate-daily/items?',
    'f=json&CLIMATE_IDENTIFIER=6080192&',
    'datetime=2005-01-01T00:00:00Z/2025-12-31T23:59:59Z&',
    'sortby=LOCAL_DATE&limit=1000')
  pages <- list()
  page <- 1L
  repeat {
    begin <- stamp()
    response <- jsonlite::fromJSON(next_url)
    values <- response$features$properties
    if (is.null(values) || nrow(values) == 0L) stop('Empty ECCC response.')
    pages[[page]] <- values
    log_record(list(event = 'page_request', source = 'ECCC climate-daily',
      request = next_url, page = page, utc_start = begin, utc_end = stamp(),
      records = nrow(values)))
    next_page <- response$links$href[response$links$rel == 'next']
    if (!length(next_page)) break
    next_url <- next_page[[1]]
    page <- page + 1L
  }
  eccc <- do.call(rbind, pages)
  stopifnot(nrow(eccc) == 7670L,
    all(as.character(eccc$CLIMATE_IDENTIFIER) == '6080192'),
    anyDuplicated(eccc$LOCAL_DATE) == 0L)
  tmp <- tempfile(fileext = '.csv')
  write.csv(eccc, tmp, row.names = FALSE, na = '')
  stopifnot(file.copy(tmp, eccc_file, overwrite = FALSE))
  unlink(tmp)
  log_record(list(event = 'assembled_download', source = 'ECCC climate-daily',
    file = basename(eccc_file), utc = stamp(), sha256 = sha(eccc_file)))
} else {
  log_record(list(event = 'local_file_verification', source = 'ECCC climate-daily',
    file = basename(eccc_file), utc = stamp(), sha256 = sha(eccc_file),
    note = 'No new ECCC HTTP request; original page requests remain in this log.'))
}
cat('Retrieval/verification complete. Inputs were not overwritten.\n')
