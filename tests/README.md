# Acceptance checks

The checks use a writable copy of the application and synthetic observations. The [technical audit](../docs/AUDIT.md) records the verification status of v7.5.3. The expected results below provide a basis for reproducing these checks.

## Automated checks

- `pot_gpd_gui_7_5_3('selftest')` prints PASS on success. Coverage includes missing, shifted and tied peaks, source rows, IDs and timestamps, gaps at and just beyond λ, missing and duplicate times, sign-specific splits, MAD spacing, the GPD endpoint, area boundaries, unavailable error or timing inputs, and replacement of a longer Excel table.
- `pot_gpd_gui_7_5_3('guitest')` exercises the application callbacks in MATLAB Desktop, closes the window and prints PASS on success. Visual rendering and save dialogs require separate checks.
- `python tests/check_examples.py` independently checks the example values from the repository root using Python 3 and openpyxl. It does not execute the MATLAB code.

## Example settings

Each workbook has 600 rows. The dataset type matches the example. The common settings are abs, uMin 0.05, uMax 0.30, uStep 0.025, minExceed 25 and gapSamples 1. POT declustering and AD bootstrapping are off. Tab 10 uses gapSamples in rows mode regardless of the POT checkbox. After Run POT, Add stores each custom threshold and Apply activates it.

### River level

The river.xlsx mapping includes ID, Datetime, Level, RawLevel, dLdT and XCorr. The dL field is unassigned. With thresholds +1 and −1, ID timing, one hour per ID, λ of 24 h and a correlation cutoff of 0.20, the six declustered peaks occur at IDs 1101, 1125, 1300, 1304, 1450 and 1454.

| GLOF_ID | IDs inclusive | Source rows | Gap h | Level peak ID | Raw peak ID | XCorr peak ID |
|---|---|---|---|---|---|---|
| 1 | 1100–1126 | 101–127 | 24 | 1110 | 1111 | 1112 |
| 2 | 1300–1304 | 301–305 | 4 | 1302 | missing | 1303 |

Event 1 starts 2020-01-05 04:00 and ends 2020-01-06 06:00. Its maxima are 10, 9 and 0.7. Peak rates are +4 and −5. Event 2 passes exactly at 0.20. The third pair fails at 0.19.

Changing the plot axis alone leaves the exported table unchanged. Switching the event basis to Datetime disables export until the next run. Only event 1 remains because the second gap is 52 h. With Raw Level set to (none), raw fields disappear. Replacing a longer, disposable output workbook clears obsolete rows and fields. The source workbook remains separate.

### Lake area

The area.xlsx mapping includes ID, Datetime, Area, dAdT, dA, dT, dA_Error and dAdT_Error. Row mode, a threshold of −1, STSI of 5 days and enabled rate tiers yield four candidates.

| ID | Expected outcome |
|---|---|
| 2100 | GLOF |
| 2200 | Potential GLOF at the lower boundary |
| 2300 | Outside both tiers at the upper boundary |
| 2400 | C2 fails because dT equals STSI |

With tiers enabled and no rate error selected, classification stops. With tiers off, the first three candidates pass C1 and C2.

### Area gap and import checks

In the synthetic area example with adjacent merging enabled, a 200-day gap and a 4,800-hour gap both retain IDs 2100 and 2400. Returning to a row gap of 1 restores four candidates. Changing only the plot axis retains the same classification.

The selftest also covers nonconsecutive IDs, equal gaps, a sub-day separation, tied minima, direct grouping, invalid coordinates, unit-bearing headers, doubled uncertainties and trailing subtotals in both the first and a later column. It checks that an unlabelled missing timestamp still blocks time gaps and that the report distinguishes a warning at the selected fit from warnings elsewhere in the scan. The GUI test checks the gap display, the heading placement and export invalidation.

### One drainage across uneven observation intervals

Synthetic images on days 0, 1 and 3 show areas of 12, 10 and 4 km². Rates of −2 and −3 km² per day both fall below a threshold of −1. With adjacent merging off, a gap of two days retains only the third row. Its dT of two days passes an STSI limit of three days and fails a limit of two days. The failed candidate remains in C0. A one-day gap separates the observations when adjacent merging is off. Turning it on restores the single cluster.

### State and outputs

Applying a new threshold clears old event results and disables export. A change to gapSamples invalidates the POT fit and downstream results. Changes to the plot axis or a reference line preserve stored results. Further checks cover the log entries, saved figures and correspondence between the exported rows and independently reviewed field observations.

## Display checks

The GUI regression covers the grid assignments, probability output and inactive detection axes. A visual check at the initial window size and again with the window maximised covers label clipping and the distribution of space.

| Tab | Expected display |
|---|---|
| 2 | The two diagnostics share the full height equally and expand with the window. |
| 7 | Six successful Q–Q fits occupy three rows and two columns. The right side retains both tail diagnostics. |
| 8 | The distribution plot is centred vertically. Compute P(>v) displays a value or a validity message immediately above the POT / GPD report. |
| 9 and 10 | With river.xlsx in River Level mode, only Tab 9 has detection plots. With area.xlsx in Area Change mode, only Tab 10 has detection plots. |

The inactive tab remains empty after changes to Raw Level, time coordinates, reference lines and thresholds. Switching the dataset type clears earlier results. A new fit restores only the selected preview.

## Diagnostic panels

The GUI test compares each reading panel with the Tab 1 statistics box and its matching Help topic, and checks the survival scale. At the initial window size and when maximised, check that both axes, labels, the last reference and the Help button are reachable. Changing Help topics must preserve the selected threshold and any completed classification.

## Area units

The selftest checks m², km², mixed case, timing evidence, conflicts and unknown units. For the same physical threshold, −0.054 km²/day corresponds to −54,000 m²/day. No automatic conversion is applied.

## AUTHORSHIP

Rodrigo A. Fernández conceived and designed the detection algorithm, manually wrote the initial code for the calculations, tested it, and directed the project. The final version of the code, GUI implementation, and documentation were written and cross-checked with assistance from ChatGPT and Claude.

Universidad de Chile  
https://orcid.org/0000-0003-4226-6010
