@echo off
cd /d "%~dp0"
Rscript -e "renv::load(); source('R/A4_analysis.R')"
if errorlevel 1 exit /b 1
