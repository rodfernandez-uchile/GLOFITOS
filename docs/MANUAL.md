# Getting started

GLOFITOS · Release v7.5.3 · BSD 3-Clause License (BSD-3-Clause)

The LICENSE file in the program folder contains the full terms. MATLAB and its toolboxes require separate licences.

## AUTHORSHIP

Rodrigo A. Fernández conceived and designed the detection algorithm, manually wrote the initial code for the calculations, tested it, and directed the project. The final version of the code, GUI implementation, and documentation were written and cross-checked with assistance from ChatGPT and Claude.

Universidad de Chile  
https://orcid.org/0000-0003-4226-6010

## A first look at the series

GLOFITOS identifies possible glacial lake outburst floods from changes in river level or lake area. Each candidate links back to the observations that support it. Independent evidence helps establish when a lake drained and whether the drainage explains the river response.

## Opening the application

The application runs from the extracted folder containing pot_gpd_gui_7_5_3.m. With that folder selected as the MATLAB Current Folder, the command pot_gpd_gui_7_5_3 opens the interface. The target environment is MATLAB R2023a with Statistics and Machine Learning Toolbox.

River Level and Area Change identify the two types of analysis. Choosing the dataset type before loading a workbook helps the application recognise the headings. The first sheet should contain one ordered series with a header row. For area workbooks, the importer excludes a final summary if its first populated cell says subtotal. The loading status indicates whether it was excluded. The POT fit requires at least 100 finite rates.

## A first example

The two example workbooks contain synthetic observations. A convenient starting point is examples/river.xlsx. The example uses abs, uMin 0.05, uMax 0.30, uStep 0.025, minExceed 25 and gapSamples 1. POT declustering and AD bootstrapping are off for this exercise.

The Run POT button starts the fit. The river example in the Tab 9 chapter shows how two events can be distinguished. The complete set of expected results appears in tests/README.md.
# From rates to excesses

## Tab 1 · What was measured?

The horizontal axis shows the original signed rate, in units such as m/h or km²/day. Bar height counts observations. Red marks the mean, blue the median, dashed green the approximate mode and dotted purple the first and 99th percentiles. The mode is the centre of the most populated automatic bin. Changing the display width leaves this estimate and the fitted data unchanged.

A long negative tail in a lake record can include rapid drainage, mapping errors or very short image intervals. Inspect the observations that produced unusually large rates. The percentile query counts observations at or below the chosen percentile and those above it. Ties can change the proportions.

## Which tail enters the model?

Peaks over threshold (POT) uses the rate itself in positive mode, its negative in negative mode and its absolute value in abs mode. Call that transformed rate X. If X exceeds the positive threshold u, the excess is X − u. For example, a lake rate of −0.08 at u = 0.05 contributes 0.03 in negative mode.

## Setting up a scan

Zero requests automatic grid settings. The lower and upper limits use the 72nd and 97th percentiles of the nonzero magnitudes in the chosen tail. The automatic step divides the range into 45 intervals, subject to a minimum of 0.000001. Every fit needs at least minExceed observations before and after optional declustering. The default is 25.

POT and median absolute deviation (MAD) use distances between source rows. A gap of 1 joins adjacent exceedances. The separate event rules in Tabs 9 and 10 govern the inventory. The checks in Tabs 2–5 help assess the tail fit before choosing an event threshold.
# Tab 2 · Mean excess and stability

Both plots scan the threshold magnitude u from left to right. The dashed blue line marks the automatic choice u* (uBest). Grey traces, when present, show earlier runs. A tail model needs enough extremes to estimate its parameters while excluding rates that belong to the body of the distribution (Scarrott & MacDonald, 2012).

## Upper plot · Mean residual life

For a signed rate r, X is r in positive mode, −r in negative mode and |r| in abs mode. Each X > u gives an excess Y = X − u. The black circles on the left scale show the mean excess in rate units. With declustering on, each cluster contributes its peak. The bars span one estimated standard error on either side of the mean. Remaining dependence among peaks can make them too narrow.

For a generalised Pareto distribution (GPD) with finite mean, the mean excess should follow an approximately straight line over a suitable range. It can rise, fall or stay level. The magenta curve on the right gives R² for a line fitted from each u through all higher valid thresholds. Fewer than three points give zero. A nearly flat mean can have low R² despite a plausible fit.

## Lower plot · Sample size and parameters

The left axis counts raw exceedances in black and those retained for fitting in red. The lines can overlap. On the right, blue ξ describes tail shape and green β describes scale in rate units. Compare trends in each line separately. ξ is dimensionless. For a stable GPD tail, ξ should vary little and β can change with u. The graph shows the ordinary scale β. The adjusted scale would be β − ξu (Coles, 2001).

## Choosing a range

Look for several nearby thresholds with an approximately linear mean excess and stable ξ. A sudden loss of peaks or wide error bars weakens the evidence. Compare that range with Tab 3 and check the selected fit in Tabs 4 and 5. Declustering can change which peaks enter successive fits (Davison & Smith, 1990).
# Tab 3 · Model fit and ranking

Both horizontal axes show the threshold magnitude u. The dashed blue vertical line marks u*, the automatic choice. Grey traces show earlier runs when available. Check whether nearby thresholds also fit reasonably well.

## Upper plot · Information criteria

The vertical axis shows the Akaike information criterion (AIC) in red and Bayesian information criterion (BIC) in blue. Both balance likelihood and model complexity as described by Akaike (1974) and Schwarz (1978). For n fitted excesses, two parameters and maximised log likelihood ℓ, AIC = 4 − 2ℓ and BIC = 2 ln(n) − 2ℓ. Lower values favour a model when it is compared with others fitted to the same observations.

Raising u changes both the excesses and the sample size. A low point can therefore reflect a change of sample. Treat the curves as exploratory evidence. Only BIC enters the composite score.

## Lower plot · Agreement and score

The left scale carries the black Anderson–Darling (AD) statistic and blue p-value. AD compares observed and fitted cumulative probabilities. Larger statistics indicate poorer agreement, especially in the tails. Compare the blue p-value alone with the horizontal red α line. Repeated values below α warrant inspection. A high value can also occur with too few peaks to detect a poor fit.

Calibration matters when GPD parameters are estimated (Choulakian & Stephens, 2001). The simulated p-value is the fraction of simulated statistics at least as large as the observed one. The simulation holds the fitted parameters fixed. The fast approximation has no fitted-GPD calibration here. Both p-values are screening aids.

The magenta curve on the right ranks thresholds. The default weights favour lower BIC (25%), larger p-values (35%), greater mean excess linearity (25%) and steadier local ξ (15%). A higher score indicates a more favourable combination of these diagnostics.

## Reading the selection

Strict EVT takes the highest score from the first stable ξ window’s start onward. By default the range of ξ must be at most 0.06 across six consecutive valid grid points. The winner can lie beyond the window. If strict selection is off or unavailable, the first stable five-point window for ξ and β takes priority. Otherwise the highest score wins. Tab 11 gives the rule used. Check isolated maxima against the sample size in Tab 2.
# Tab 4 · Quantiles and survival

These plots assess the fitted generalised Pareto distribution (GPD) at the selected threshold u*. Both use retained excesses Y = X − u*. In negative mode X is the magnitude of a negative rate, so stronger decreases appear farther to the right. Grey traces or points represent earlier runs when available.

## Upper plot · Quantile–quantile comparison

The horizontal axis gives theoretical GPD quantiles. The vertical axis gives ordered observed excesses in the same rate units. Each blue point pairs a model quantile with the observation at the matching rank. The black diagonal shows equality (Coles, 2001).

A sequence of points close to the diagonal supports the fit. If the largest points bend above it, the model underestimates large excesses. If they fall below it, the model overestimates them. One isolated point is weak evidence, particularly when only a few peaks remain.

## Lower plot · Tail survival

The horizontal axis gives excess size y. The logarithmic vertical axis shows the chance of exceeding y given that X already exceeded u*. The black line is fitted GPD survival. The blue points show empirical rank fractions. With n ordered excesses, the point at rank i has height (n − i + 1)/n. The largest observation therefore appears at 1/n.

Each step from 0.1 to 0.01 represents a tenfold drop. Blue points consistently above the line at large y suggest that the fit assigns too little probability to large excesses. The fitted curve has a display floor of 10⁻⁹.

## Cross-check

If both panels suggest underestimation, check the largest observations, review the peak count and compare a nearby threshold supported by Tab 2. Similar patterns across runs deserve more attention than one isolated discrepancy. Conditional tail probabilities describe retained excesses. Flood recurrence requires separate evidence on timing and independence (Davison & Smith, 1990).
# Tab 5 · Tail histogram and density

The histogram compares the observed distribution of retained excesses with the fitted generalised Pareto distribution (GPD) at u*. It complements the comparisons of ranks and probabilities in Tab 4 (Coles, 2001).

## Axes and bars

The horizontal axis gives y = X − u* in rate units. Zero is the fitted boundary. In negative mode a rate of −0.08 km²/day at u* = 0.05 km²/day has X = 0.08 and appears at y = 0.03 km²/day. The original signed rates appear in Tab 1.

The vertical axis measures probability density per unit of excess. A blue bar has height equal to its count divided by the retained sample size and the bin width. Its area gives the fraction in that bin. For example, a height of 4 over a width of 0.05 accounts for 20% of the peaks. The total area is one.

## Black curve · Fitted density

The curve shows the fitted GPD density. Its area over a bin gives the model probability for that interval. The title reports ξ (shape) and β (scale). Positive ξ gives a heavy upper tail, zero gives exponential decay and negative ξ gives a finite upper endpoint at −β/ξ on the excess scale.

## Judging agreement

Look for a curve that follows the broad distribution of bar areas. The model need not cross every bar top. An isolated empty bin or a tall first bar can reflect bin width, rounding or limited data. Persistent shoulders or several groups of peaks can signal distinct processes or measurement regimes.

Check any persistent mismatch against the original observations and the Q–Q and survival plots. Tab 5 evaluates a single fit. A defensible threshold also needs evidence of stability over neighbouring thresholds and enough peaks to describe the tail (Scarrott & MacDonald, 2012).
# Worked example · Choosing u*

## Tabs 2 and 3 · A synthetic rate series

These teaching plots use 2,800 simulated positive rates in arbitrary units. An independent Python calculation uses a GPD with ξ = 0.14 and β = 0.44 to generate the observations, a one-row gap, 399 fixed-parameter simulations per threshold and the default score weights. Dashed blue lines mark the example selection. The plots illustrate the method and are independent of the bundled workbooks.

![Mean excess, shape, scale and sample sizes](figures/tab2.png)

The mean excess rises roughly linearly over much of the scan. At u = 1.34, 216 observations exceed the threshold and 203 peaks remain. Raising u to 1.90 leaves only 90 peaks. Notice how the error bars widen.

![Information criteria, goodness of fit and ranking](figures/tab3.png)

The first stable six-point window starts at 0.54. The highest eligible score occurs at 1.34, beyond that window. The blue BIC curve continues down as the sample shrinks. Its lowest point alone would favour a much smaller sample. The next question is how well the chosen model describes the largest peaks.
# Worked example · Checking the fit

## Tabs 4 and 5 · The same 203 retained peaks

At u* = 1.34 the fitted shape ξ is about 0.18 and scale β is about 0.66. In panel A, follow the points from the centre to the far right. Then compare those same large excesses with the fitted survival curve in panel B.

![Quantiles and survival probabilities](figures/tab4.png)

The largest observed excess is 8.26. Its model quantile is 6.79. This point lies above the diagonal, and its empirical survival rank is 1/203, about 0.005. Such an isolated difference merits a source check. Stronger evidence of a systematic mismatch would come from several neighbouring ranks departing in the same direction.

![Histogram and fitted density](figures/tab5.png)

The first bins dominate the density display. The large excess at the far right is easy to overlook. Panels A and B give it more visual weight. A threshold decision should document these observations, the retained count and the sensitivity to nearby thresholds. The fit alone cannot identify the origin of a flood.
# Body fits and probability

## Tab 6 · How well does the model fit ordinary rates?

The body includes rates at or below u* in positive mode and at or above −u* in negative mode. In abs mode the fit uses nonzero magnitudes up to u*. The split table still includes finite zeros.

The density panel compares a histogram with fitted curves across the rate axis. The cumulative plot shows the fraction at or below each value. The P–P plot pairs fitted and empirical probabilities. Agreement follows the diagonal. Systematic departures near a boundary warrant review. The lowest finite BIC identifies the preferred body fit among models using the same sample.

## Tab 7 · Where do models disagree?

Each Q–Q panel places theoretical quantiles on the horizontal axis and empirical quantiles on the vertical axis. Look for departures from the diagonal near the end that meets the fitted tail. The accompanying probability plots magnify the lower and upper extremes of the body on logarithmic scales.

## Tab 8 · Two different boundaries

The histogram shows counts on the left. Model curves use the density axis on the right. The signed boundary corresponds to u*. PDF-u* marks a sustained change in the observed-to-model log-density ratio. Three successive bins beyond the median must each have at least 20 observations and a departure from baseline exceeding max(0.55, 3.5/√count). Without a resolved departure the marker defaults to u*. Inspect any gpfit warning at the selected u* before interpreting uncertainty.

For a magnitude v ≥ u*, multiply the original exceedance fraction by fitted conditional survival at v − u*. For example, 0.05 × 0.20 = 0.01 per observation. Its reciprocal is 100 sample intervals. Irregular sampling and clustering limit interpretation as a waiting time. The result does not estimate an independent GLOF recurrence interval.
# A threshold decision in practice

## A sequence of checks

First identify a range in Tab 2 with approximately linear mean excess and a reasonably steady shape parameter. Prefer the lower part of that range when the larger sample still fits well. Compare the scores and p-values in Tab 3. Tabs 4 and 5 then show where the selected tail model misses the observations (Coles, 2001).

A large score next to a sudden fall in sample size deserves particular care. A boundary warning at the selected fit means its usual standard errors and confidence intervals are unreliable. Tab 8 distinguishes this from warnings at other grid points.

## How GLOFITOS ranks candidates

Strict EVT uses the first complete window with a range of ξ no greater than xiTolAbs. The defaults are six thresholds and 0.06. The eligible set extends from the start of that window through the end of the scan. If strict selection is unavailable or off, the first five-point window with relative ranges below 0.15 for both ξ and β takes priority. Otherwise the largest composite score wins.

## A second perspective

The MAD panel uses the median m and median absolute deviation median(|r − m|) of the original signed rates r. The reference limits are m ± k × b × MAD, with b = 1.4826 and k = 3.5 by default. Differences from a fitted tail threshold can reflect asymmetry or a few large observations.

## Moving from the fit to detection

Tab 11 records the selection rule and settings. A change to the grid requires a fresh POT run. Reference checkboxes display lines. Add stores a custom value, Apply activates a threshold, and Run in Tab 9 or 10 starts a classification. Applying a custom threshold leaves the fitted plots in Tabs 2–5 at u*. A separate POT fit is needed to reassess the distribution.
# River detection · Tab 9

## Two measurements of the same river

Level represents the declared series, which may include interpolated values. Raw Level is optional. Its highest observation may occur earlier or later. Detection uses signed dL/dT and cross-correlation values calculated before import. The optional dL and dT columns add context.

## Time and distance

Plot X-axis changes the display. Event basis controls grouping and pairing. In IDs mode, gapSamples measures ID differences and the hours-per-ID factor converts the pairing gap to hours. In Datetime mode, gapSamples and λ both use hours. A missing, duplicate or backwards step in the selected coordinate breaks continuity.

## From clusters to an event

Positive and negative exceedances form separate clusters. A separation equal to the gap limit stays within a cluster. Export Declustered records the peak rows. Each positive cluster pairs in source order with the nearest unused later negative cluster when the gap from positive end to negative start is at most λ.

The interval extends from the first positive exceedance through the last negative exceedance. The maximum finite correlation must reach the cutoff. Red bands indicate accepted pairs. Grey bands indicate pairs that meet the timing rule alone.

## A worked example

With the settings on page 1, the example uses +1 and −1, λ of 24 h, one hour per ID and a correlation cutoff of 0.20. After both thresholds are applied, Run GLOF Algorithm produces two intervals in ID mode, 1100–1126 and 1300–1304.

The first event has a declared maximum of 10 at ID 1110 and a raw maximum of 9 at ID 1111. The second event has no finite raw observation. Its gap spans four ID steps but 52 hours. A fresh run with Datetime as the event basis retains only the first event.
# Lake area and time units

## Reading the labels

Area and dA can be in m² or km². For example, Area (Km2), dA (Km2), dT (days) and dAdT (Km2/d) give km², days and km²/day. Case does not matter. A threshold of −0.054 km²/day is equivalent to −54,000 m²/day. The program displays the units and leaves all numbers unchanged.

When a header omits units, the program uses compatible related headers. It also checks positive dT values against elapsed times between successive timestamps. With at least two usable intervals, 90% must agree within 1% to infer days or hours. A question mark identifies an unresolved unit. A warning calls for a check of inconsistent mappings, headers or times.

The STSI limit always uses the units of dT. A 21-day limit is 504 hours for hourly dT. Choosing hours for the declustering gap changes only the grouping rule. Before classification, check that dA and its uncertainty share units and that the threshold and rate uncertainty use the rate units. Existing limits are never converted automatically.

## When a label is inferred

A lake header containing km, Km or KM indicates square kilometres in the area context. Examples include Area (km²), Area [KM2] and Area_Km. A square-metre label can use m², m2 or m^2. Time labels can use days, d, hours, hrs or h. Explicit labels take priority for each field. The program cannot distinguish m² from km² by the size of a lake alone.

## A timing example

Images taken on days 0, 1 and 3 have elapsed intervals of 24 and 48 hours. If the corresponding dT values are 1 and 2, the inferred unit is days. If they are 24 and 48, it is hours. Neither interpretation requires a regular sampling schedule. Zero and missing steps are excluded from the unit check.

## Before exporting

The controls, diagnostic axes, threshold preview and report display the interpreted units. The tooltips on the left explain the checks. A changed mapping that changes unit metadata clears the fit to prevent stale labels. The Excel tables retain their original numerical values and field names. The companion report and run log preserve the unit context.
# Area detection · Tab 10

## The measurements

The Area Change analysis uses area, signed dA, positive dT and dA/dT. The dA_Error column provides the uncertainty bound in area units. The optional dA/dT_Error column provides a separate bound in rate units. Explicit 2X error headers take priority. The selected bounds enter the analysis directly. A review of the suggested columns helps confirm the intended uncertainty level.

## One drainage in several images

The declustering gap links observations that may describe the same drainage. Unequal image spacing is common. The plot axis has no effect on grouping. Rows use gapSamples, ID units use numeric differences, and hours or days use timestamps. Selected coordinates must increase strictly.

By default, Merge adjacent exceedance rows first retains one minimum per consecutive run, even across long gaps. Turning it off applies the gap directly to all exceedances. Neighbours at or within the limit form a chain. The most negative rate represents the cluster. Ties favour the first row.

Images on days 0, 1 and 3 yield intervals of one and two days. If both rates fall below the threshold, a two-day gap groups them even with adjacent merging off. If the second rate is more negative, its two-day interval is tested against the satellite time sampling interval (STSI) limit. It passes a three-day limit and fails a two-day limit.

## Reading the criteria

C0 identifies each retained minimum r below the signed event threshold u. C1 requires |dA| > dA_Error. C2 requires 0 < dT < STSI, in the same units as dT.

With rate tiers off, a C0 candidate qualifies when both C1 and C2 pass. With tiers on, the rate uncertainty e must also be available. The GLOF tier requires r < u − e. The potential tier requires u − e ≤ r < u − e/2. Gold and white stars distinguish the two outcomes.

## A worked example

The area.xlsx example uses the grid on page 1, a row gap of 1, threshold −1, STSI of 5 days and both error columns with rate tiers enabled. ID 2100 meets the GLOF criteria. ID 2200 lies on the boundary of the potential tier. ID 2300 falls outside both tiers. At ID 2400, dT equals STSI and therefore fails C2.

The export includes every C0 candidate. A blank Class preserves the other criteria for inspection. The num field numbers candidates, and Source_Row identifies each original observation.
# Tracing results to observations

## Matching rows, IDs and dates

Source rows count from one in the imported table. With a single header and no skipped lines, source row 1 corresponds to Excel row 2. If the ID column is omitted, row numbers serve as IDs. A missing value in a selected ID column remains missing. Long numeric identifiers can lose precision in Excel.

Native spreadsheet dates or unambiguous ISO timestamps with a common time zone help preserve the sequence. A clock time alone lacks a date. Numeric serial dates are interpreted heuristically. Displaying seconds in Excel may clarify an apparent mismatch.

## A river event in the spreadsheet

GLOF_ID numbers accepted events in order. Start_Row and End_Row locate the full interval. Pair_Gap_Hours measures only the separation between clusters. The interval itself may be longer than λ.

Max_Level, Max_Raw_Level and Max_XCorr each refer to their own maximum and location. The first tied observation determines the row. A missing raw maximum leaves its fields blank. An unmapped raw column omits those fields. Max_dLdT and Min_dLdT locate the peaks of the paired clusters.

## Keeping the evidence together

The exports folder is the default destination. A unique base name keeps each run distinct. Existing report and split sets are protected. Reusing an event workbook replaces the first worksheet. A separate output workbook protects the original observations.

The local logs/runs.jsonl file records UTC time, input paths, mappings, settings and counts. Bootstrap fits also record the initial random stream. These records belong with the private data. A comparison across runs is most reliable when it uses source intervals, even if event numbers change. Independent observations support the final inventory decision.
# References

Akaike, H. (1974). A new look at the statistical model identification. *IEEE Transactions on Automatic Control, 19*(6), 716–723. https://doi.org/10.1109/TAC.1974.1100705

Choulakian, V., & Stephens, M. A. (2001). Goodness-of-fit tests for the generalized Pareto distribution. *Technometrics, 43*(4), 478–484. https://doi.org/10.1198/00401700152672573

Coles, S. (2001). *An introduction to statistical modeling of extreme values*. Springer. https://doi.org/10.1007/978-1-4471-3675-0

Davison, A. C., & Smith, R. L. (1990). Models for exceedances over high thresholds. *Journal of the Royal Statistical Society: Series B (Methodological), 52*(3), 393–425. https://doi.org/10.1111/j.2517-6161.1990.tb01796.x

Scarrott, C., & MacDonald, A. (2012). A review of extreme value threshold estimation and uncertainty quantification. *REVSTAT – Statistical Journal, 10*(1), 33–60. https://doi.org/10.57805/revstat.v10i1.110

Schwarz, G. (1978). Estimating the dimension of a model. *The Annals of Statistics, 6*(2), 461–464. https://doi.org/10.1214/aos/1176344136
