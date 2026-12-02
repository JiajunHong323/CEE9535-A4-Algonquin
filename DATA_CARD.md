# Data card: Algonquin Park East Gate temperature

## Gridded product

| Field | Entry |
|---|---|
| Dataset name and version | Daymet Daily Surface Weather Data on a 1-km Grid for North America, Version 4 R1; downloaded header reports Daymet Software Version 4.0 and the V4 R1 DOI. |
| Provider and citation | ORNL DAAC; Thornton, M.M., et al. (2022). DOI: https://doi.org/10.3334/ORNLDAAC/2129. |
| Variables and units from metadata | `tmax (deg c)` and `tmin (deg c)`. Analysis derives daily mean temperature as `(tmax+tmin)/2`, degrees C; no Kelvin conversion. |
| Spatial coverage and resolution | North America, 1 km grid. Single-pixel request at 45.53 N, 78.27 W, representing the grid cell selected by the provider for that request. Tile 12111; header grid elevation 406 m. |
| Temporal coverage and resolution | Product begins in 1980; daily. Requested 2005-01-01 through 2025-12-31. Daymet has 365 days per year, retaining February 29 but omitting December 31 in leap years. |
| Access route and client | Single Pixel REST API using R `download.file(method='libcurl')`; exact R version is recorded by `results/sessionInfo.txt` when run. Metadata guide: https://daymet.ornl.gov/web_services.html. |
| Exact query | `https://daymet.ornl.gov/single-pixel/api/data?lat=45.53&lon=-78.27&vars=tmax,tmin&start=2005-01-01&end=2025-12-31` |
| Access date and time | The original download was performed on 2026-12-01 local Toronto time / 2026-12-02 UTC. Its exact request time was not logged. `R/A4_download.R` makes a separately labelled verification request and records its actual UTC start/end, client versions and returned checksum in `REQUESTS.jsonl`; that is not represented as the original timestamp. |
| Returned file and checksum | `data/raw/daymet_algonquin_2005_2025.csv`; SHA-256 `38b17e64636f393259087752407cf00e2e017ce6f7f6d271c485dd1c5c4991b5`. |
| Licence and redistribution | NASA Earth science data policy / ORNL DAAC data-use and citation policy: https://www.earthdata.nasa.gov/engage/open-data-services-and-software/data-and-information-policy and https://daac.ornl.gov/datapolicy.html. This small downloaded subset is redistributed openly with provider and dataset attribution. Retain its metadata header and cite the DOI. The repository's MIT code licence does not replace the data policy. |
| Known limitations | Interpolation and extrapolation from weather stations; 1 km estimates are not point observations. Input observations may overlap those used for this comparison, so independence is not assumed. Values can be revised. Calendar and station observation-day definitions may differ. |
| Conversions and exclusions | Average tmax and tmin; missing/sentinel values excluded. No infilling, shifting of days, spatial averaging or bias correction. |
| Retrieval checks | 7665 rows = 21 x 365, as expected; no duplicate dates, no missing tmax/tmin, tmax never below tmin. Column headers explicitly state degrees C. First record: 2005-01-01, tmax -1.30 C, tmin -10.49 C, derived mean -5.895 C. The independent observed-record check is described below. A separate Daymet viewer/API cross-check of this first value is not claimed. |

## Observed series

| Field | Entry |
|---|---|
| Station | ALGONQUIN PARK EAST GATE, Ontario, Canada; ECCC Climate Identifier 6080192; GHCN cross-reference CA006080192. |
| Provider, product and version | ECCC MSC GeoMet OGC API, `climate-daily` collection, live archive snapshot retrieved 2026-12-02 UTC. No numbered release is claimed. |
| Variables and units | `MEAN_TEMPERATURE` (degrees C), with `MEAN_TEMPERATURE_FLAG`; downloaded CSV preserves all other returned station fields as well. Units are cross-checked against the independent 2005 ECCC CSV, whose header is `Mean Temp (degrees C)`. |
| Coordinates and elevation | Original project CSV reports rounded coordinates 45.53 N, -78.27 W. NOAA/NCEI station metadata reports 45.5333 N, -78.2667 W and 397 m elevation. Source: https://www.ncdc.noaa.gov/cdo-web/datasets/GHCND/stations/GHCND:CA006080192/detail. |
| Distance and elevation difference | Request point is approximately 0.45 km from the more precise station coordinates; selected cell-centre distance was not supplied in the CSV and is not assumed to be exactly this distance. Daymet elevation 406 m minus station elevation 397 m = +9 m. This compares one station with one grid cell, not with the park average. |
| Exact initial query | `https://api.weather.gc.ca/collections/climate-daily/items?f=json&CLIMATE_IDENTIFIER=6080192&datetime=2005-01-01T00:00:00Z/2025-12-31T23:59:59Z&sortby=LOCAL_DATE&limit=1000` |
| Pagination and format | Eight GeoJSON pages, following each `rel=next` link; all feature properties combined into a CSV without changing values. Full page URLs are archived in `REQUESTS.jsonl`. |
| Original request time | Eight requests logged between `2026-12-02T04:35:41Z` and `2026-12-02T04:35:44Z`. |
| Client | R with jsonlite 2.0.0 and digest 0.6.39, as installed in the provided console transcript. The environment is exported by `R/setup.R` to `renv.lock` and recorded by `sessionInfo()`. |
| Returned file and checksum | `data/raw/eccc_algonquin_6080192_2005_2025.csv`; SHA-256 `b8837155b66766a28d61a5031b67ec9720d2529100356d46f62ace3653531d2a`. This matches the original request-log checksum. |
| Period and retrieval checks | 2005-01-01 through 2025-12-31; 7670 rows = expected calendar days; no duplicates and only station 6080192. A date row does not guarantee a temperature value. |
| Independent value check | `data/reference/05.csv` was separately downloaded for the original project. It records mean temperature -7.3 C on 2005-01-01, matching GeoMet; the analysis asserts this value. It is a retrieval/units cross-check, not independent climate validation. |
| Flags and missing days | 454 M flags, 218 E flags, and 6998 blank flags. Main analysis uses finite temperatures with blank flags only; a sensitivity check retains E while holding eligible years fixed. No missing temperatures are filled. Flag definitions: https://climate.weather.gc.ca/doc/Technical_Documentation.pdf. |
| Licence and redistribution | Open Government Licence - Canada: https://open.canada.ca/en/open-government-licence-canada. Reproduction, adaptation and redistribution are permitted with attribution to Environment and Climate Change Canada. Neither endorsement nor a warranty of accuracy is implied. The downloaded station CSV and 2005 reference file are included with this attribution. |
| Day boundaries | `LOCAL_DATE` is parsed as a calendar date. Its midnight label is not interpreted as proof that the physical observation window ends at midnight, and no UTC-to-local shift is applied. Exact observation-day cutoffs were not independently verified; this limitation is stated in the report. |

## Pairing, completeness and uncertainty

- Require each series separately to have valid temperatures on >=90% of calendar
  days. Eligible years: 2005-2009 and 2015-2025 (16 years).
- Pair only dates where both main-analysis temperatures are finite: 5755 pairs.
- Monthly means require >=90% paired calendar days. August retains 15 years;
  2020 has only 27 valid paired days and is excluded from that comparison.
- Daily bias is Daymet minus station. Its 95% percentile bootstrap interval uses
  2000 resamples of entire eligible years with seed 9535. Whole-year resampling
  preserves within-year dependence but treats different years as independent.
- Celsius ratios are not used. With fewer than 20 eligible years, the extra
  project statistic is the monthly seasonal cycle and August mean, not an
  annual-extreme return level. No trend test is claimed.
- Retaining E gives daily bias +0.30955 C and RMSE 0.83793 C, compared with
  +0.30822 C and 0.83543 C in the main analysis.

## Verification command

After environment setup, from the repository root:

```sh
Rscript R/verify_inputs.R
```

Raw inputs and the original request log are retained. The improved download
script appends new, clearly labelled verification/download records and never
overwrites either input CSV.
