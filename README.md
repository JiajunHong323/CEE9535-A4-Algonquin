# Algonquin temperature comparison - CEE 9535 Assignment 4

Jiajun Hong. This workflow compares Daymet V4 R1 daily mean temperature with
ECCC station 6080192, ALGONQUIN PARK EAST GATE, over eligible years in 2005-2025.
It tests the suitability of gridded temperature for the Algonquin peak-colour
project, especially its August temperature predictor. It does not fit the
peak-colour model or test the representativeness of East Gate for the entire park.

## 1. Install the environment (once; internet required)

Install R and Git. Open a terminal in the repository root and run:

```sh
Rscript R/setup.R
```

For the author, this installs jsonlite 2.0.0 and digest 0.6.39 in an renv project
and exports the actual environment to `renv.lock`. Commit that generated lockfile,
`.Rprofile`, `renv/activate.R` and `renv/settings.json` before releasing v1.0.
For a reader with the committed lockfile, the same command restores that environment.
R must be on PATH on Windows; with the standard R installation, add its `bin`
directory to PATH if needed. Analysis uses base R plus digest; jsonlite is used
only for the optional retrieval step.

## 2. Run (offline, after setup)

macOS/Linux:

```sh
bash run.sh
```

Windows Command Prompt:

```bat
run.bat
```

Both wrappers change to the repository root and run `R/A4_analysis.R` with the
restored renv environment. No account, network, manual file selection or live
download is required. The two archived CSVs must remain in `data/raw/`.

## 3. Outputs and runtime

- `figures/compare.png`: paired-series daily-temperature comparison and scatter.
- `figures/project_temperature.png`: seasonal cycle and August means.
- `results/compare_table.csv`: daily means, bias, 95% year-bootstrap interval,
  Pearson correlation and RMSE.
- `results/august_comparison.csv`: the project-relevant August comparison.
- `results/year_completeness.csv`, `station_flags.csv`, `monthly_means.csv`,
  `seasonal_cycle.csv`, `flag_sensitivity.csv`, `input_checks.csv`.
- `data/processed/paired_temperature.csv`: paired eligible daily observations.
- `results/sessionInfo.txt`: the running software environment.

The author's reported run took 0.55 seconds; allow several seconds on another
laptop, excluding installation and downloads. Seed: 9535; bootstrap replicates:
2000. The main analysis excludes all flagged station temperatures, including E
(estimated) and M (missing), and requires each series to have >=90% of calendar
days in each retained year. It retains 16 years and 5755 paired days. August
requires >=90% paired days within that month, retaining 15 years (2020 excluded).

Expected daily bias is +0.30822 degrees C, with a 95% bootstrap interval of
0.24985 to 0.37141 degrees C; RMSE is 0.83543 degrees C. August bias is
+0.26886 degrees C, interval 0.20583 to 0.33700, and RMSE 0.29936 degrees C.
These are from the author's R run, not a separate Python bootstrap.

## 4. Data provenance, redistribution and optional retrieval

See `DATA_CARD.md`. The raw Daymet and ECCC CSVs and the small independently
downloaded 2005 ECCC reference CSV are redistributed with attribution. Daymet
follows NASA Earth science data policy and its dataset citation requirement;
ECCC uses the Open Government Licence - Canada. These data permissions are
separate from the MIT licence for code. No confidential data or credentials are
needed or included.

To verify the archived input checksums offline:

```sh
Rscript R/verify_inputs.R
```

To retrieve missing inputs or verify the archived Daymet request online:

```sh
Rscript R/A4_download.R
```

This separate command never overwrites existing inputs. It makes a fresh Daymet
request to a temporary file, logs the real time and checksum, and checks whether
the response matches the archived input. A changed response stops verification
and leaves the archived input untouched. Existing ECCC data are not downloaded
again; their original eight page requests remain in `data/raw/REQUESTS.jsonl`.
The original Daymet request's exact time was not logged; a later verification
request is explicitly labelled and does not replace that missing original time.

## 5. Scope and limitations

Daymet daily mean is `(tmax+tmin)/2` in degrees C. In leap years Daymet retains
February 29 and omits December 31. Dates are paired as calendar labels; no missing
day is filled or shifted. Exact station observation-day cutoffs have not been
verified and remain a comparison limitation. Daymet is interpolated from station
observations, so this is an agreement check, not an independent validation.
The annual cycle contributes to the very high daily correlation. No annual
extreme return level or trend test is claimed from only 16 eligible years.

## 6. Citation and release

Adapted from the instructor's CEE 9535 Assignment 4 starter repository and R
starter. See `CITATION.cff`, the course handout and the sources in the data card.
Code licence: MIT (retain the starter's LICENSE and attribution).
The author should record several meaningful commits, restore and run a fresh
clone, and only then publish the v1.0 tag. No clean-clone test, tag or GitHub
publication is claimed merely by distributing these files.

## Repository layout

This is the R adaptation of the starter: R scripts live in `R/` rather than
`src/`; `run.sh` and `run.bat` invoke R. The two original worked-example inputs
are replaced with the Algonquin inputs. The independent 2005 reference CSV is
in `data/reference/`. See `docs/NEXT_STEPS.txt` for author setup and release steps.
