# GLOFITOS · GLOF detection in MATLAB

**Release v7.5.3**

[![DOI: 10.5281/zenodo.25797512](https://zenodo.org/badge/DOI/10.5281/zenodo.25797512.svg)](https://doi.org/10.5281/zenodo.25797512)

GLOFITOS identifies possible glacial lake outburst floods (GLOFs) from rates of change in river level (dL/dT) or lake area (dA/dT). The application displays threshold diagnostics and links each exported candidate to its original observations. Independent evidence is necessary to establish the cause of an event.

## AUTHORSHIP

Rodrigo A. Fernández conceived and designed the detection algorithm, manually wrote the initial code for the calculations, tested it, and directed the project. The final version of the code, GUI implementation, and documentation were written and cross-checked with assistance from ChatGPT and Claude.

Universidad de Chile  
https://orcid.org/0000-0003-4226-6010

## Getting started

The target environment is MATLAB R2023a with Statistics and Machine Learning Toolbox and a graphical desktop. Select the extracted folder containing `pot_gpd_gui_7_5_3.m` as the MATLAB Current Folder. The application writes local logs and exports in this folder.

```matlab
which pot_gpd_gui_7_5_3 -all
pot_gpd_gui_7_5_3
```

The first command shows which copy MATLAB will run. The second opens the application. The [illustrated manual](docs/GLOFITOS_v7_5_3_Manual.pdf) describes a first analysis with the synthetic workbooks in `examples/`.

## Testing and limitations

Rodrigo A. Fernández reported a successful functional test of v7.5.3 in MATLAB. Static analysis and independent checks of the synthetic examples also passed. The [technical audit](docs/GLOFITOS_v7_5_3_Audit.pdf) records the scope of these checks. Results from the two automated MATLAB tests and independent validation against field observations remain unconfirmed.

The following optional commands run the [regression checks](tests/README.md) in a writable copy of the repository.

```matlab
pot_gpd_gui_7_5_3('selftest')
pot_gpd_gui_7_5_3('guitest')
```

## From observations to an event table

1. The dataset type determines which columns the application suggests on import. Each workbook contains one ordered series.
2. Run POT fits the tail of the distribution. Tab 9 uses positive and negative thresholds for river levels. Tab 10 uses a negative threshold for lake area.
3. Apply updates the exceedance preview. The Run button in the active tab starts detection using the selected timing rules and criteria.
4. The exported source rows, IDs and dates link candidates to the input. A distinct export name for each analysis preserves earlier results.

## Interpreting a threshold

The [illustrated manual](docs/GLOFITOS_v7_5_3_Manual.pdf) compares mean excess and parameter stability in Tab 2 with fit and ranking in Tab 3. A worked example follows the same peaks through the Q–Q, survival and density plots in Tabs 4 and 5. The diagnostic panels and Help share the same explanations and references. The automated choice remains provisional until the source observations and sensitivity to nearby thresholds have been checked.

## Units in area mode

Area and dA can be in m² or km². For example, Area (Km2), dA (Km2), dT (days) and dAdT (Km2/d) give km², days and km²/day. Case does not matter. A threshold of −0.054 km²/day is equivalent to −54,000 m²/day. The program displays the units and leaves all numbers unchanged.

When a header omits units, the program uses compatible related headers. It also checks positive dT values against elapsed times between successive timestamps. With at least two usable intervals, 90% must agree within 1% to infer days or hours. A question mark identifies an unresolved unit. A warning calls for a check of inconsistent mappings, headers or times.

The STSI limit always uses the units of dT. A 21-day limit is 504 hours for hourly dT. Choosing hours for the declustering gap changes only the grouping rule. Before classification, check that dA and its uncertainty share units and that the threshold and rate uncertainty use the rate units. Existing limits are never converted automatically.

## Reproducibility

The MATLAB application runs locally. The optional independent example check uses Python and openpyxl. Logs contain local paths and analysis settings. Research observations, logs, exports and the rationale for study-specific parameters belong in the private study record.

## How to cite GLOFITOS

Fernández, R. A. (2026). *GLOFITOS: Glacial lake outburst flood detection from river-level and lake-area time series* (Version v7.5.3) [Computer software]. Zenodo. [https://doi.org/10.5281/zenodo.25797512](https://doi.org/10.5281/zenodo.25797512)

[Machine-readable citation](CITATION.cff)

## Licence

GLOFITOS is distributed under the [BSD 3-Clause License](LICENSE) (`BSD-3-Clause`). The [rights statement](RIGHTS.md) describes the scope of the licence and the separate MATLAB requirements.

[Manual](docs/MANUAL.md) · [Audit and limitations](docs/AUDIT.md) · [Version history](CHANGELOG.md)
