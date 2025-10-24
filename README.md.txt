# Air Pollutant Time Series Quick Plots (MATLAB)

## Summary
This repository contains a small MATLAB script that loads a public air quality dataset (UCI "Air Quality" dataset), generates time-series plots for two sensors/pollutants, and exports the plots as PNG and PDF into a `plots/` folder. It is designed to run offline on a standard MATLAB installation (no extra toolboxes required).

## Dataset
**Name:** Air Quality Data Set (UCI Machine Learning Repository)  
**Source / Download:** https://archive.ics.uci.edu/ml/datasets/air+quality  
**File expected by script:** `AirQualityUCI.csv`

> Note: Download the CSV `AirQualityUCI.csv` from the UCI page above and place it in the same folder as `air_quality_plot.m`.

## Files
- `air_quality_plot.m` — MATLAB script that imports, preprocesses, plots, and exports PNG/PDF.
- `plots/` — directory created by the script; contains example PNG and PDF outputs after running the script.
- `README.md` — this file.

## Usage
1. Download `AirQualityUCI.csv` from the UCI repository (link above) and place it in the same directory as `air_quality_plot.m`.
2. Open MATLAB and set current folder to the script folder.
3. Run the script in MATLAB:
   ```matlab
   air_quality_plot
