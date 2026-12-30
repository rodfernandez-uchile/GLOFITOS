# Scope and principal findings

## AUTHORSHIP

Rodrigo A. Fernández conceived and designed the detection algorithm, manually wrote the initial code for the calculations, tested it, and directed the project. The final version of the code, GUI implementation, and documentation were written and cross-checked with assistance from ChatGPT and Claude.

Universidad de Chile  
https://orcid.org/0000-0003-4226-6010

## Scope and evidence

The audit covered the v7.4 MATLAB source across import, GUI callbacks, POT/GPD, body fitting, MAD, plots, candidate selection, reporting, Help and export. Priority was given to traceability in Tabs 9 and 10. The author verified the Tab 10 gap modes in v7.5.2 and reported a successful functional test of the v7.5.3 interface in MATLAB. The release preserves the tested MATLAB source. The repository includes the BSD 3-Clause License in LICENSE and records BSD-3-Clause in CITATION.cff.

## Resolved in v7.5 · Missing Raw Level

In v7.4 onRunGLOF passed xIdx(maxRawI) to a regular ternary function. MATLAB evaluates the arguments before calling it. A missing peak left NaN as the index even when the condition was false. The same pattern affected declared Level and unselected fields in both exceedance reports.

v7.5.3 stores source rows and removes unused plot coordinates. finiteMaximum returns a missing value and row together. Guarded helpers handle optional cells. A missing raw column omits the raw fields. A selected but empty interval retains the event and missing raw entries. This failure could interrupt a run. It does not establish why a particular historical export differed.

## Resolved in v7.5 · Stale results and output

v7.4 already cleared the results when a threshold was applied. However, changes to the shared gap, dA, dT or dataset type and new POT runs could leave earlier results available. Some display changes also reran detection. The updated callbacks clear affected results and exports, retain manual event runs and rebuild markers from stored source rows. A failed workbook read retains the previous file identity.

Saved arbitrary thresholds now use the selected menu entry at round-trip precision. Exported POT parameters reflect the fitted run. An XLSX rewrite clears the target sheet, removing stale rows and obsolete raw columns. Event exports append source-row keys. The river table also records the actual intercluster gap.
# Effects on the inventory

## River timing and pairing

The inclusive λ boundary, order of assignment, accepted-event numbering and full cluster boundaries are preserved. A break in the selected metric now blocks clustering and pairing across it, including a break hidden between two exceedance rows. This can remove previous pairs. The original timestamps and IDs at each break help explain any difference.

A missing selected ID stays missing. If no ID column is mapped, row numbering is used. A poor display coordinate may hide a point or band. The other display basis and the exported source row can help locate the observation. Duplicate IDs alone cannot identify a unique observation.

## Area classification

An enabled uncertainty tier previously reverted to unadjusted classification without a usable rate-error column. Time-based gaps could silently revert to samples. Classification now requires the selected inputs. STSI must be positive. Nonpositive dT fails C2. Negative uncertainties fail their applicable gates. Missing inputs no longer receive a more permissive rule.

The original samples setting used row distance. Its replacement, rows, preserves that behaviour. ID gaps use numeric ID differences. Hours and days use elapsed time. The default first stage merges consecutive exceedance rows even across long time gaps. Disabling it applies the gap directly. Unequal sampling intervals alone do not indicate different events. C2 tests the retained interval after grouping.

The preview and classifier share a single grouping routine. A final subtotal can start after blank cells. The importer checks the first populated value, consulting raw cells when table conversion hides the label. Missing or nonincreasing coordinates block the selected coordinate mode. Auto-detection favours explicit 2X error headers. The selected columns determine the uncertainty bounds.

## Scientific assumptions

Greedy river pairing consumes a negative cluster before the correlation check. Alternative pairings can change the inventory. The signed rate extrema come from the paired clusters. With overlapping events they can differ from unrestricted extrema over the entire interval. Ambiguous overlaps warrant individual review.

The GUI defaults are 24 h and 0.20 with an inclusive correlation comparison. A study protocol specifies its own settings and whether equality at the correlation cutoff is acceptable. A GLOF label is a detection result. Source attribution still requires independent evidence.
# Statistical review and test status

## POT, MAD and probability calculations

POT and MAD now use original row distances when rates are missing. Earlier filtering could merge separated exceedances. Records with gaps may therefore yield different counts, thresholds or fitted tails. Invalid grids and count settings are checked. Probability readouts follow the selected tail, use stable survival calculations and respect a finite upper endpoint.

The report records the last gpfit warning at each affected threshold. Warnings do not alter the ranking. A selected fit with a boundary warning requires review before inference. The selected parameters come directly from the scan.

## Interpretation and limitations

The composite score compares fits with different exceedance subsets. The resulting ranking is a heuristic. Strict selection searches from the first stable window onward. The winning candidate need not itself start a stable window. Loose stability can take priority over the composite fallback. The report identifies the rule that determined the selection.

The bootstrap simulates from a fixed fitted GPD without refitting each replicate. The fast AD approximation is not calibrated here for an estimated GPD. The AD values serve as screening diagnostics. Absolute-mode body fitting excludes zero magnitudes. Density overlays are approximations. Using the raw exceedance fraction with declustered tail magnitudes does not estimate an independent flood recurrence interval.

## Verification record

Static checks passed. MISS_HIT 0.9.44 parsed and linted the release source with its MATLAB 2022a grammar. The target release is R2023a. This check cannot establish runtime compatibility.

Example checks passed. An independent Python calculation read the two synthetic Excel examples and checked peak IDs, elapsed-time selection, uncertainty boundaries and expected classes. A further check covers one drainage observed over successive one-day and two-day intervals.

The author reported that v7.5.3 worked correctly in MATLAB. The test record does not specify the MATLAB release, operating system or individual test cases. Independent comparison with a field inventory remains outstanding.
# Diagnostic panels and documentation

## Consistency checks

The panels on Tabs 2–5 and their corresponding Help topics use a common text source. Each panel shares the Tab 1 statistics column dimensions. The Tab 4 survival axis is explicitly logarithmic. Grey traces are prior fits. Text revisions distinguish the transformed observation X from the excess Y = X − u.

## Interpretation

The scale curve in Tab 2 is the ordinary fitted scale. Score components and selection windows in Tab 3 are implementation choices. The plotted Anderson–Darling p-values are screening aids. Tab 4 uses empirical survival ranks down to 1/n. Tab 5 shows density per rate unit. The Tab 11 description of PDF-u* now agrees with the log-density test.

## Worked figures

The manual uses an independent synthetic example to illustrate the four panels. The figures are teaching material. They do not test MATLAB rendering or establish accuracy on a particular lake or river. The reference list covers extreme-value modelling, information criteria, threshold selection and goodness of fit. Local parameter defaults and event criteria are documented separately.

## Area and time metadata

Area units come from headers. The check for days or hours uses at least two positive intervals with 90% agreement within 1%. Header conflicts remain visible. The check does not rescale observations, uncertainties or thresholds. Unlabelled fields can inherit related units. These are assumptions to verify against the source.

## Scope of the functional test

The author’s functional test confirms that the application ran successfully in MATLAB. Separate results for selftest and guitest have not been recorded. These commands exercise calculation routines and interface callbacks. The test instructions also cover window resizing and reopening exported files.

## Source identification

The SHA-256 checksum below identifies pot_gpd_gui_7_5_3.m in this release. The packaged script matches the source supplied for testing byte for byte.

e04b95fc3034c67652f517a6306a1fd10ec21372d21726c5a0bbc02da41f4af5
