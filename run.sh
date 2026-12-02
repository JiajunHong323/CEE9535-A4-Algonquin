#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
Rscript -e 'renv::load(); source("R/A4_analysis.R")'
