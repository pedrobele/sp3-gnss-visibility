# SP3 Satellite Azimuth/Elevation and Skyplot Processing

This MATLAB project reads satellite orbit positions from an SP3 file, computes azimuth and elevation angles for a ground station, and plots the selected satellites in a constellation-colored skyplot.

## Files

- `testing.m` - Example script that reads the SP3 file, computes azimuth/elevation values, and creates a skyplot with one color per constellation.
- `read_sp3.m` - Reads SP3 satellite position records and stores each epoch as a MATLAB structure.
- `compute_az_el.m` - Computes azimuth and elevation for each satellite relative to a receiver ECEF position.
- `COD0MGXFIN_20250010000_01D_05M_ORB.SP3` - Example SP3 orbit file.

## Main Workflow

1. Define the receiver position in ECEF XYZ coordinates, in meters.
2. Read the SP3 orbit file with `read_sp3`.
3. Compute azimuth and elevation with `compute_az_el`.
4. Select the GNSS constellations to keep in the output table.
5. Plot the selected satellite tracks in a skyplot, using one legend entry per constellation.

## Example

```matlab
clear; close all; clc

receiver_xyz = [-2508506.1541 -4637174.7958 3579499.9356];
sp3_file = 'COD0MGXFIN_20250010000_01D_05M_ORB.SP3';

sp3_data = read_sp3(sp3_file);

Tazel = compute_az_el(receiver_xyz, sp3_data, ...
    'minEl', 5, ...
    'constellations', 'GE');
```

The first example, `GE` keeps only GPS (`G`) and Galileo (`E`) satellites in the final output table.
The second example, `GERC` keeps GPS (`G`), Galileo (`E`), GLONASS (`R`), and Beidou (`C`) satellites in the final output table.

## Example Skyplots

<p align="center">
  <img src="GE.png" alt="GPS and Galileo skyplot" width="48%">
  <img src="GERC.png" alt="GPS, Galileo, GLONASS, and BeiDou skyplot" width="48%">
</p>

## `compute_az_el` Options

- `minEl` - Minimum elevation angle in degrees. Default: `-90`.
- `sp3Unit` - SP3 coordinate unit. Accepted values: `'auto'`, `'m'`, or `'km'`. Default: `'auto'`.
- `constellations` - Constellations to keep in the output table. Use `'all'` for every constellation, or a compact string such as `'GE'` for GPS and Galileo.

## Output Table

`compute_az_el` returns a MATLAB table with one row per epoch and satellite:

```text
datetime | sat | az | el | X | Y | Z
```

- `datetime` - SP3 epoch time.
- `sat` - Satellite PRN, such as `G01` or `E11`.
- `az` - Azimuth angle in degrees.
- `el` - Elevation angle in degrees.
- `X`, `Y`, `Z` - Satellite ECEF coordinates in meters.
