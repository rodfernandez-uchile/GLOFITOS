# Version history

## 7.5.3 · Release

- GLOFITOS is distributed under the [BSD 3-Clause License](LICENSE). The citation metadata use the SPDX identifier `BSD-3-Clause`.
- Area, change, rate and STSI labels use workbook headers and elapsed-time evidence. Unit detection leaves the numbers unchanged.
- Tabs 2–5 share the Tab 1 layout and open the corresponding Help topics. The diagnostic text, the illustrated manual and the bibliography describe the same calculations.
- The Tab 8 marker description in the summary now describes the log-density test. Tab 4 explicitly uses a logarithmic survival scale. Threshold ranking, grouping and classification calculations are unchanged.
- Rodrigo A. Fernández reported a successful functional test in MATLAB. The [technical audit](docs/AUDIT.md) distinguishes this check from automated regression testing and scientific validation.
- The entry point is `pot_gpd_gui_7_5_3`. The author statement and citation metadata identify Rodrigo A. Fernández.

## 7.5.2 · Internal review · 30 December 2026

- The area importer checks the last record for a subtotal label after leading blank cells. A raw first-sheet check can recover text lost during numeric import. Missing and out-of-order IDs and timestamps still block the affected gap mode.
- The Tab 8 report identifies grid points with a gpfit warning, the retained count and the warning at the selected threshold, if any. The application reuses the fitted parameters from the scan. Ranking, declustering and classification rules are unchanged.
- The MATLAB entry point is `pot_gpd_gui_7_5_2`. A fresh import and fit are required for workbooks that previously included a subtotal.

## 7.5.1 · Internal review · 30 December 2026

The MATLAB entry point is `pot_gpd_gui_7_5_1`. This version packages the lake-area updates from the final 7.5 review build. The selection rules, defaults and export columns are unchanged from that build.

- The preview and classification share the same grouping rules and identify the selected gap. Row spacing retains the previous sample behaviour. Numeric ID distance, hours and days are separate options.
- Consecutive exceedance rows merge first by default. Disabling this step applies the gap directly to individual exceedances. Changing either setting clears previous classifications and disables export until a new run.
- The area importer recognises headers with units and punctuation, prioritises explicit 2X uncertainty fields and excludes a labelled trailing subtotal in column A. Ambiguous matches remain unassigned.
- A separate layout row keeps the heading clear of the preview. The report displays the corrected C2 inequality.
- The manual, Help and regression tests illustrate how unequal observation intervals can describe one drainage. The STSI test applies to the retained observation.

## 7.5.0 · Internal review · 28 December 2026

- Level and Raw Level maxima have independent locations. Missing peaks leave the related fields empty. Unmapped optional columns are omitted.
- The exceedance and candidate tables include source rows. River events also include the gap between paired clusters. Existing columns retain their order.
- Changes to analysis settings invalidate the affected results. Display changes preserve the stored classifications. Area detection requires the timing and uncertainty inputs selected for the analysis.
- POT and MAD preserve source-row spacing across missing rates. Stored thresholds retain their precision. Probability estimates correspond to the selected tail.
- The distribution includes synthetic examples, regression tests, a manual and a [technical audit](docs/AUDIT.md). Run logs and exports have separate local folders.

### Interface · 29 December 2026

- Tab 2 divides the available height equally between the MRL and stability plots.
- Tab 7 scales the Q–Q grid to the available space. Six fitted models occupy two columns and three rows alongside the tail diagnostics.
- Tab 8 centres the distribution plot vertically and groups the probability result and POT / GPD report in the same column.
- The inactive detection tab remains empty after a fit, a column change or a display update. River Level uses Tab 9 and Area Change uses Tab 10. The detection criteria and export formats are unchanged.

### Documentation · 29 December 2026

The Help topics and manual describe the timing rules, default settings, optional fields and worked examples. The detection criteria remain unchanged.

## 7.4

The event timing basis is independent of the plot axis. This version introduced optional raw observations, an inclusive wavelength limit, invalidation after a threshold change and reporting of both IDs and timestamps.

## AUTHORSHIP

Rodrigo A. Fernández conceived and designed the detection algorithm, manually wrote the initial code for the calculations, tested it, and directed the project. The final version of the code, GUI implementation, and documentation were written and cross-checked with assistance from ChatGPT and Claude.

Universidad de Chile  
https://orcid.org/0000-0003-4226-6010
