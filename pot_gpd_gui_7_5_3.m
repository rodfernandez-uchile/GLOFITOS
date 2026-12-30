function pot_gpd_gui_7_5_3(action)
% GLOFITOS 7.5.3 | GLOF candidate detection from river-level and lake-area time series.
% AUTHORSHIP
% Rodrigo A. Fernández conceived and designed the detection algorithm, manually wrote the
% initial code for the calculations, tested it, and directed the project. The final
% version of the code, GUI implementation, and documentation were written and
% cross-checked with assistance from ChatGPT and Claude.
% Universidad de Chile
% https://orcid.org/0000-0003-4226-6010

if nargin
    if strcmpi(action,'selftest'), regression753(); return; end
    if ~strcmpi(action,'guitest'), error('Valid actions are selftest and guitest. No argument opens the application.'); end
end
testingGUI=nargin>0;
appRoot = fileparts(mfilename('fullpath'));
exportRoot = fullfile(appRoot,'exports');
if ~isfolder(exportRoot), mkdir(exportRoot); end
%% -------- State --------
S = struct();
S.T            = [];
S.file         = "";
S.results      = [];
S.bodyFits     = [];
S.x            = [];
S.best         = struct('u',NaN,'xi',NaN,'beta',NaN,'tailMode','abs','pdfUStar',NaN);
S.reportText   = "";
S.summaryText  = "";
S.split        = struct('body',[],'tail',[]);
S.AX           = [];
S.madResults   = [];
S.datasetMode  = 'river';
S.areaUnits = [];
S.runHistory   = {};
S.dataChanged  = true;
S.colData      = struct('idTime',[],'dtCol',[],'xCorr',[],'areaLevel',[], ...
                        'rate',[],'deltaVal',[],'deltaT',[],'dErr',[],'dAErr',[],'n',0);
S.activeThreshPos = NaN;
S.activeThreshNeg = NaN;
S.gloFResults     = [];
S.gloFPairs       = [];
S.activeThreshNegA = NaN;   % Tab 10 (dA/dT) operative negative threshold
S.gloFResultsA     = [];    % Tab 10 detected GLOF events
S.idTimeIsDatetime = false; % detected type of the ID/Datetime column

%% -------- Figure & top-level layout --------
fig = uifigure('Name','GLOFITOS | POT/GPD Tail Modeling v7.5.3', ...
    'Position',[40 40 1480 1000]);   % taller to accommodate all controls

gl = uigridlayout(fig,[1 2]);
gl.ColumnWidth = {440,'1x'};
gl.RowHeight   = {'1x'};

%% -------- Left control panel  (nested layout) --------
% The scrollable analysis panel sits above the MAD controls.

p   = uipanel(gl,'Title','Controls','FontWeight','bold');
ogl = uigridlayout(p,[2 1]);          % outer 2-row grid inside the panel
ogl.RowHeight  = {'1x', 185};         % top stretches, bottom fixed 185 px
ogl.ColumnWidth= {'1x'};
ogl.Padding    = [2 2 2 2];
ogl.RowSpacing = 3;

% ── TOP sub-panel : 33 rows × 22 px ──────────────────────────────────────
topP  = uipanel(ogl,'BorderType','none');
topgl = uigridlayout(topP,[35 2]);
topgl.RowHeight   = repmat({21},1,35);
topgl.ColumnWidth = {200,'1x'};
topgl.Padding     = [3 2 3 2];
topgl.RowSpacing  = 2;
topgl.Scrollable = 'on';

% Row 1: Load button (1/3 width) + file name label (2/3 width) – same row
pRow1 = uipanel(topgl,'BorderType','none');
pRow1.Layout.Row=1; pRow1.Layout.Column=[1 2];
glR1 = uigridlayout(pRow1,[1 2]);
glR1.ColumnWidth = {105,'1x'};
glR1.Padding     = [0 0 0 0];
glR1.RowSpacing  = 0;
btnLoad = uibutton(glR1,'Text','Load .xlsx','ButtonPushedFcn',@onLoadFile);
btnLoad.Layout.Row=1; btnLoad.Layout.Column=1;
lblFile = uilabel(glR1,'Text','File: (none)','Interpreter','none','WordWrap','on', ...
    'FontColor',[0.3 0.3 0.3]);
lblFile.Layout.Row=1; lblFile.Layout.Column=2;

% Row 2: Dataset type
lbl2dt = uilabel(topgl,'Text','Dataset type:','FontWeight','bold');
lbl2dt.Layout.Row=2; lbl2dt.Layout.Column=1;
ddDataType = uidropdown(topgl, ...
    'Items',{'River Level (dL/dT)','Area Change (dA/dT)'}, ...
    'Value','River Level (dL/dT)', ...
    'ValueChangedFcn',@onDataTypeChange);
ddDataType.Layout.Row=2; ddDataType.Layout.Column=2;

% Rows 3-10: column selectors (labels updated by onDataTypeChange)
%   Order: ID | Datetime | Cross-corr | Area/Level | Raw Level | Rate | dA/dL | dT
lbl3 = uilabel(topgl,'Text','ID column (opt):','FontColor',[0.35 0.35 0.35]);
lbl3.Layout.Row=3; lbl3.Layout.Column=1;
ddIDTime = uidropdown(topgl,'Items',{'(none)'},'ValueChangedFcn',@onIDColumnChanged);
ddIDTime.Layout.Row=3; ddIDTime.Layout.Column=2;

lbl3b = uilabel(topgl,'Text','Datetime col (opt):','FontColor',[0.35 0.35 0.35]);
lbl3b.Layout.Row=4; lbl3b.Layout.Column=1;
ddDateTime = uidropdown(topgl,'Items',{'(none)'}, ...
    'ValueChangedFcn',@onDateTimeColChanged);
ddDateTime.Layout.Row=4; ddDateTime.Layout.Column=2;

lbl4 = uilabel(topgl,'Text','Cross-corr col (opt):','FontColor',[0.35 0.35 0.35]);
lbl4.Layout.Row=5; lbl4.Layout.Column=1;
ddXCorr = uidropdown(topgl,'Items',{'(none)'},'ValueChangedFcn',@onCoreColumnChanged);
ddXCorr.Layout.Row=5; ddXCorr.Layout.Column=2;

lbl5 = uilabel(topgl,'Text','Area / Level col:');
lbl5.Layout.Row=6; lbl5.Layout.Column=1;
ddLevel = uidropdown(topgl,'Items',{'(no workbook)'},'ValueChangedFcn',@onCoreColumnChanged);
ddLevel.Layout.Row=6; ddLevel.Layout.Column=2;

lbl5b = uilabel(topgl,'Text','Raw Level col (opt):','FontColor',[0.35 0.35 0.35]);
lbl5b.Layout.Row=7; lbl5b.Layout.Column=1;
ddRawLevel = uidropdown(topgl,'Items',{'(none)'}, ...
    'Tooltip','Optional non-interpolated/raw river-level column; gaps are allowed.', ...
    'ValueChangedFcn',@onRawLevelChanged);
ddRawLevel.Layout.Row=7; ddRawLevel.Layout.Column=2;

lbl6 = uilabel(topgl,'Text','Rate col (dL/dT):','FontWeight','bold', ...
    'Tooltip','Main analysis column: dL/dT for river level, dA/dT for area change');
lbl6.Layout.Row=8; lbl6.Layout.Column=1;
ddDLDT = uidropdown(topgl,'Items',{'(no workbook)'}, ...
    'ValueChangedFcn',@onRateColumnChanged);
ddDLDT.Layout.Row=8; ddDLDT.Layout.Column=2;

lbl7 = uilabel(topgl,'Text','dA or dL col (opt):','FontColor',[0.35 0.35 0.35]);
lbl7.Layout.Row=9; lbl7.Layout.Column=1;
ddOptField = uidropdown(topgl,'Items',{'(none)'});
ddOptField.Layout.Row=9; ddOptField.Layout.Column=2;

lbl8 = uilabel(topgl,'Text','dT step col (opt):','FontColor',[0.35 0.35 0.35]);
lbl8.Layout.Row=10; lbl8.Layout.Column=1;
ddDT = uidropdown(topgl,'Items',{'(none)'});
ddDT.Layout.Row=10; ddDT.Layout.Column=2;

% Tail mode
lbl9tm = uilabel(topgl,'Text','Tail mode:');  lbl9tm.Layout.Row=11; lbl9tm.Layout.Column=1;
ddTail = uidropdown(topgl,'Items',{'abs','positive','negative'},'Value','abs');
ddTail.Layout.Row=11; ddTail.Layout.Column=2;

% Threshold section header
lblSep1 = uilabel(topgl,'Text','── Threshold u (dL/dT or dA/dT) ──','FontAngle','italic','FontColor',[0.35 0.35 0.35]);
lblSep1.Layout.Row=12; lblSep1.Layout.Column=[1 2];

lbl11 = uilabel(topgl,'Text','uMin  (0 = auto)');  lbl11.Layout.Row=13; lbl11.Layout.Column=1;
edUMin = uieditfield(topgl,'numeric','Value',0);    edUMin.Layout.Row=13; edUMin.Layout.Column=2;
lbl12 = uilabel(topgl,'Text','uMax  (0 = auto)');  lbl12.Layout.Row=14; lbl12.Layout.Column=1;
edUMax = uieditfield(topgl,'numeric','Value',0);    edUMax.Layout.Row=14; edUMax.Layout.Column=2;
lbl13 = uilabel(topgl,'Text','uStep (0 = auto)');  lbl13.Layout.Row=15; lbl13.Layout.Column=1;
edUStep = uieditfield(topgl,'numeric','Value',0);   edUStep.Layout.Row=15; edUStep.Layout.Column=2;
lbl14 = uilabel(topgl,'Text','minExceed');          lbl14.Layout.Row=16; lbl14.Layout.Column=1;
edMinExc = uieditfield(topgl,'numeric','Value',25); edMinExc.Layout.Row=16; edMinExc.Layout.Column=2;

cbDecl = uicheckbox(topgl,'Text','Decluster exceedances (POT / MAD)','Value',true);
cbDecl.Layout.Row=17; cbDecl.Layout.Column=[1 2];
lbl16 = uilabel(topgl,'Text','  gapSamples'); lbl16.Layout.Row=18; lbl16.Layout.Column=1;
edGap  = uieditfield(topgl,'numeric','Value',24); edGap.Layout.Row=18; edGap.Layout.Column=2;

cbStrict = uicheckbox(topgl,'Text','Strict EVT (xi-stability)','Value',true);
cbStrict.Layout.Row=19; cbStrict.Layout.Column=[1 2];
lbl18 = uilabel(topgl,'Text','  xiWindowK'); lbl18.Layout.Row=20; lbl18.Layout.Column=1;
edXiK  = uieditfield(topgl,'numeric','Value',6);     edXiK.Layout.Row=20;  edXiK.Layout.Column=2;
lbl19 = uilabel(topgl,'Text','  xiTolAbs');  lbl19.Layout.Row=21; lbl19.Layout.Column=1;
edXiTol= uieditfield(topgl,'numeric','Value',0.06);  edXiTol.Layout.Row=21; edXiTol.Layout.Column=2;

lblSep2 = uilabel(topgl,'Text','── Composite weights (sum to 1) ──','FontAngle','italic','FontColor',[0.35 0.35 0.35]);
lblSep2.Layout.Row=22; lblSep2.Layout.Column=[1 2];

lbl21 = uilabel(topgl,'Text','  w_BIC');            lbl21.Layout.Row=23; lbl21.Layout.Column=1;
edWbic = uieditfield(topgl,'numeric','Value',0.25);  edWbic.Layout.Row=23; edWbic.Layout.Column=2;
lbl22 = uilabel(topgl,'Text','  w_AD_pval');         lbl22.Layout.Row=24; lbl22.Layout.Column=1;
edWad  = uieditfield(topgl,'numeric','Value',0.35);  edWad.Layout.Row=24;  edWad.Layout.Column=2;
lbl23 = uilabel(topgl,'Text','  w_MRL_linearity');   lbl23.Layout.Row=25; lbl23.Layout.Column=1;
edWmrl = uieditfield(topgl,'numeric','Value',0.25);  edWmrl.Layout.Row=25; edWmrl.Layout.Column=2;
lbl24 = uilabel(topgl,'Text','  w_xi_stability');    lbl24.Layout.Row=26; lbl24.Layout.Column=1;
edWxi  = uieditfield(topgl,'numeric','Value',0.15);  edWxi.Layout.Row=26; edWxi.Layout.Column=2;

cbBoot = uicheckbox(topgl,'Text','AD bootstrap p-values (slow)','Value',true);
cbBoot.Layout.Row=27; cbBoot.Layout.Column=[1 2];
lbl26 = uilabel(topgl,'Text','  bootstrapN');  lbl26.Layout.Row=28; lbl26.Layout.Column=1;
edBootN= uieditfield(topgl,'numeric','Value',399);   edBootN.Layout.Row=28; edBootN.Layout.Column=2;
lbl27 = uilabel(topgl,'Text','  alphaGOF');    lbl27.Layout.Row=29; lbl27.Layout.Column=1;
edAlpha= uieditfield(topgl,'numeric','Value',0.05);  edAlpha.Layout.Row=29; edAlpha.Layout.Column=2;

btnRun = uibutton(topgl,'Text','▶  Run POT + fit body PDFs', ...
    'ButtonPushedFcn',@onRun,'Enable','off','FontWeight','bold');
btnRun.Layout.Row=30; btnRun.Layout.Column=[1 2];

btnClearHist = uibutton(topgl,'Text','🗑  Clear run history', ...
    'ButtonPushedFcn',@onClearHistory, ...
    'BackgroundColor',[0.96 0.94 0.88],'FontSize',10);
btnClearHist.Layout.Row=31; btnClearHist.Layout.Column=[1 2];

lbl30 = uilabel(topgl,'Text','Export base name'); lbl30.Layout.Row=32; lbl30.Layout.Column=1;
edBase = uieditfield(topgl,'text','Value','POT_output'); edBase.Layout.Row=32; edBase.Layout.Column=2;

btnExportSplit = uibutton(topgl,'Text','Export split tables (.xlsx)', ...
    'ButtonPushedFcn',@onExportSplit,'Enable','off');
btnExportSplit.Layout.Row=33; btnExportSplit.Layout.Column=[1 2];

btnExportReport = uibutton(topgl,'Text','Export report + params (.txt)', ...
    'ButtonPushedFcn',@onExportReport,'Enable','off');
btnExportReport.Layout.Row=34; btnExportReport.Layout.Column=[1 2];

lblStatus = uilabel(topgl,'Text','Status: idle','FontWeight','bold','FontColor',[0 0.4 0.8]);
lblStatus.Layout.Row=35; lblStatus.Layout.Column=[1 2];

% ── BOTTOM sub-panel : MAD analysis ──────────────────────────────────────
botP  = uipanel(ogl,'Title','MAD Robust Threshold Analysis', ...
    'FontWeight','bold');
botgl = uigridlayout(botP,[4 4]);
botgl.RowHeight   = {24, 28, 14, '1x'};
botgl.ColumnWidth = {60,'1x',60,'1x'};
botgl.Padding     = [4 4 4 4];
botgl.RowSpacing  = 3;

% Row 1: k and b parameters on the SAME row (4-column layout)
lbl_k = uilabel(botgl,'Text','k :','HorizontalAlignment','right');
lbl_k.Layout.Row=1; lbl_k.Layout.Column=1;
edK   = uieditfield(botgl,'numeric','Value',3.5,'Tooltip','Spread factor (typically 3–5)');
edK.Layout.Row=1;   edK.Layout.Column=2;

lbl_b = uilabel(botgl,'Text','b :','HorizontalAlignment','right');
lbl_b.Layout.Row=1; lbl_b.Layout.Column=3;
edB   = uieditfield(botgl,'numeric','Value',1.4826,'Tooltip','Scale factor (1.4826 for Normal)');
edB.Layout.Row=1;   edB.Layout.Column=4;

% Row 2: Compute MAD button (full width)
btnMAD = uibutton(botgl,'Text','⚙  Compute MAD Thresholds', ...
    'ButtonPushedFcn',@onComputeMAD,'Enable','off', ...
    'FontWeight','bold','BackgroundColor',[0.93 0.97 1.0]);
btnMAD.Layout.Row=2; btnMAD.Layout.Column=[1 4];

% Row 3: Results label
lbl_mr = uilabel(botgl,'Text','MAD Results:','FontWeight','bold', ...
    'FontColor',[0.18 0.35 0.65]);
lbl_mr.Layout.Row=3; lbl_mr.Layout.Column=[1 4];

% Row 4: Results textarea (flexible height fills remainder)
taMAD = uitextarea(botgl,'Editable','off','FontName','Courier New','FontSize',12, ...
    'Value',{'MAD thresholds require a loaded rate series.'});
taMAD.Layout.Row=5; taMAD.Layout.Column=[1 4];

%% -------- Right panel: tabs --------
tg   = uitabgroup(gl);
tab0     = uitab(tg,'Title','Tab 1 – Data Overview');
tab1     = uitab(tg,'Title','Tab 2 – MRL & Stability');
tab2     = uitab(tg,'Title','Tab 3 – IC & GOF');
tab3     = uitab(tg,'Title','Tab 4 – QQ & Survival');
tab4     = uitab(tg,'Title','Tab 5 – Tail Histogram');
tab_bpdf = uitab(tg,'Title','Tab 6 – Body PDF & CDF');
tab_bqq  = uitab(tg,'Title','Tab 7 – Body Q-Q Plots');
tab5     = uitab(tg,'Title','Tab 8 – Final & Probability');
tab_ts   = uitab(tg,'Title','Tab 9 – River detection');
tab_ts2  = uitab(tg,'Title','Tab 10 – Area detection');
tab6     = uitab(tg,'Title','Tab 11 – Summary & Statistics');
tab7     = uitab(tg,'Title','Help');

% ---- Tab 1: Data Overview -- histogram + descriptive stats ----

% Histogram and bin-width controls
[overviewGrid,statsSide]=diagnosticFrame(tab0,{'1x',52});
ax00 = uiaxes(overviewGrid);
ax00.Layout.Row=1; ax00.Layout.Column=1;
binPanel=uipanel(overviewGrid,'BorderType','none');
binPanel.Layout.Row=2; binPanel.Layout.Column=1;
statsKey=uipanel(statsSide,'BorderType','none');
statsKey.Layout.Row=1; statsKey.Layout.Column=1;
queryPanel=uipanel(statsSide,'BorderType','none');
queryPanel.Layout.Row=3; queryPanel.Layout.Column=1;
title(ax00,'Data Distribution Overview'); grid(ax00,'on');

% -- Bin-width control row (bottom-left, beneath histogram) --
uilabel(binPanel,'Text','Histogram bin width:', ...
    'Position',[0 16 148 20],'FontSize',10);
edBinWidth = uieditfield(binPanel,'numeric','Value',0, ...
    'Position',[150 12 70 26], ...
    'Tooltip','Bin width in rate units. Zero selects automatic spacing.');
uilabel(binPanel,'Text','(0 = auto)', ...
    'Position',[224 16 68 20],'FontSize',9,'FontColor',[0.5 0.5 0.5]);
btnUpdateBins = uibutton(binPanel,'Text','▶  Update Histogram', ...
    'Position',[296 12 168 26],'FontSize',10, ...
    'ButtonPushedFcn',@onUpdateBins);

% -- Descriptive Statistics panel (right side) --
uilabel(statsKey,'Text','Descriptive Statistics', ...
    'Position',[0 44 340 22],'FontWeight','bold','FontSize',12);

% Colour-coded legend for the vertical lines
legData = { ...
    [0.85 0.10 0.10], 'Mean'; ...
    [0.05 0.35 0.85], 'Median'; ...
    [0.10 0.65 0.20], 'Mode (approx)'; ...
    [0.60 0.10 0.70], 'P1 / P99'};
for li = 1:4
    xL = 0 + (li-1)*80;
    uilabel(statsKey,'Text','─── ', ...
        'Position',[xL 24 55 18],'FontColor',legData{li,1},'FontWeight','bold');
    uilabel(statsKey,'Text',legData{li,2}, ...
        'Position',[xL 6 75 16],'FontSize',9,'FontColor',[0.2 0.2 0.2]);
end

taDesc=uitextarea(statsSide,'Editable','off','FontName','Courier New','FontSize',12, ...
    'Value',{'No POT fit available.'});
taDesc.Layout.Row=2; taDesc.Layout.Column=1;

% -- Percentile query row (bottom-right, beneath stats box) --
uilabel(queryPanel,'Text','Query percentile:', ...
    'Position',[0 86 122 20],'FontSize',10);
edPctQuery = uieditfield(queryPanel,'numeric','Value',95, ...
    'Position',[125 82 60 26], ...
    'Tooltip','Percentile from 0 to 100');
btnComputePct = uibutton(queryPanel,'Text','▶  Compute', ...
    'Position',[190 82 155 26],'FontSize',10, ...
    'ButtonPushedFcn',@onComputePct);

% Result label (two lines: value + counts)
lblPctResult = uilabel(queryPanel, ...
    'Text','Percentile results appear here.', ...
    'Position',[0 8 345 70], ...
    'FontSize',10,'FontName','Courier New', ...
    'WordWrap','on','VerticalAlignment','top', ...
    'FontColor',[0.15 0.35 0.65]);

% The explanatory boxes use the same right-hand grid as the Tab 1 statistics.
guideBoxes=gobjects(4,1);
[diag1,side1]=diagnosticFrame(tab1,{'1x','1x'});
guideBoxes(1)=makeReadingPanel(side1,'Where does tail behaviour begin?','Start near the lower end of a stable range. Check how many peaks support it.',4, ...
    @(~,~)jumpHelpSection(4));
ax11=uiaxes(diag1); ax11.Layout.Row=1; ax11.Layout.Column=1;
ax12=uiaxes(diag1); ax12.Layout.Row=2; ax12.Layout.Column=1;
[diag2,side2]=diagnosticFrame(tab2,{'1x','1x'});
guideBoxes(2)=makeReadingPanel(side2,'Why did the program choose u*?','Check the selection rule in Tab 11 and fit warnings in Tab 8.',5, ...
    @(~,~)jumpHelpSection(5));
ax21=uiaxes(diag2); ax21.Layout.Row=1; ax21.Layout.Column=1;
ax22=uiaxes(diag2); ax22.Layout.Row=2; ax22.Layout.Column=1;
[diag3,side3]=diagnosticFrame(tab3,{'1x','1x'});
guideBoxes(3)=makeReadingPanel(side3,'Does the model capture the largest excesses?','A consistent departure across several large excesses deserves closer inspection.',6, ...
    @(~,~)jumpHelpSection(6));
ax31=uiaxes(diag3); ax31.Layout.Row=1; ax31.Layout.Column=1;
ax32=uiaxes(diag3); ax32.Layout.Row=2; ax32.Layout.Column=1;
[diag4,side4]=diagnosticFrame(tab4,{'1x'});
guideBoxes(4)=makeReadingPanel(side4,'Does the fitted curve describe the excesses?','Compare broad patterns across several bars. Check the sparsely sampled tail in Tab 4.',7, ...
    @(~,~)jumpHelpSection(7));
ax41=uiaxes(diag4); ax41.Layout.Row=1; ax41.Layout.Column=1;

% ---- Tab 9: Time Series — 3 stacked plots ----
ax_ts_level = uiaxes(tab_ts,'Position',[20 560 650 252]);
title(ax_ts_level,'Level vs ID / Datetime'); grid(ax_ts_level,'on');
xlabel(ax_ts_level,'ID / Datetime'); ylabel(ax_ts_level,'Level');

ax_ts_rate = uiaxes(tab_ts,'Position',[20 295 650 252]);
title(ax_ts_rate,'River rate (dL/dT) vs ID / Datetime'); grid(ax_ts_rate,'on');
xlabel(ax_ts_rate,'ID / Datetime'); ylabel(ax_ts_rate,'Rate');

ax_ts_xcorr = uiaxes(tab_ts,'Position',[20 30 650 252]);
title(ax_ts_xcorr,'Cross-correlation vs ID / Datetime'); grid(ax_ts_xcorr,'on');
xlabel(ax_ts_xcorr,'ID / Datetime'); ylabel(ax_ts_xcorr,'Cross-corr');

% Right panel ─────────────────────────────────────────────────────
% Statistical threshold checkboxes
uilabel(tab_ts,'Text','Statistical thresholds:', ...
    'Position',[685 806 325 18],'FontWeight','bold');
cbThP1   = uicheckbox(tab_ts,'Text','P1', 'Position',[685 782 100 22],'Value',false, ...
    'ValueChangedFcn',@onCheckboxThresh);
cbThP99  = uicheckbox(tab_ts,'Text','P99','Position',[790 782 100 22],'Value',false, ...
    'ValueChangedFcn',@onCheckboxThresh);
cbThUStar= uicheckbox(tab_ts,'Text','u* (POT threshold)', ...
    'Position',[685 758 325 22],'Value',false, ...
    'ValueChangedFcn',@onCheckboxThresh);

% Arbitrary threshold entry
uilabel(tab_ts,'Text','Arbitrary thresholds:', ...
    'Position',[685 730 325 18],'FontWeight','bold');
uilabel(tab_ts,'Text','Pos (+):','Position',[685 705 62 18]);
edThPos  = uieditfield(tab_ts,'numeric','Value',0, ...
    'Position',[750 702 78 24],'Tooltip','Positive rate threshold');
btnAddPos = uibutton(tab_ts,'Text','Add +', ...
    'Position',[832 702 178 24],'ButtonPushedFcn',@onAddPosThresh);
uilabel(tab_ts,'Text','Neg (–):','Position',[685 673 62 18]);
edThNeg  = uieditfield(tab_ts,'numeric','Value',0, ...
    'Position',[750 670 78 24],'Tooltip','Negative rate threshold');
btnAddNeg = uibutton(tab_ts,'Text','Add –', ...
    'Position',[832 670 178 24],'ButtonPushedFcn',@onAddNegThresh);

% River threshold controls
uilabel(tab_ts,'Text','Active threshold selection', ...
    'Position',[685 640 325 18],'FontWeight','bold');
ddPosThresh = uidropdown(tab_ts,'Items',{'(none)','P99','u*'}, ...
    'Position',[685 612 200 26]);
btnApplyPos = uibutton(tab_ts,'Text','▶ Apply (+)', ...
    'Position',[890 612 120 26],'ButtonPushedFcn',@(~,~)onApplyThresh('pos'));
ddNegThresh = uidropdown(tab_ts,'Items',{'(none)','P1','-u*'}, ...
    'Position',[685 580 200 26]);
btnApplyNeg = uibutton(tab_ts,'Text','▶ Apply (–)', ...
    'Position',[890 580 120 26],'ButtonPushedFcn',@(~,~)onApplyThresh('neg'));
btnClearThresh = uibutton(tab_ts,'Text','Clear all threshold lines', ...
    'Position',[685 548 325 26],'ButtonPushedFcn',@onClearThresholds);

% Axis display and ID-to-hours conversion
uilabel(tab_ts,'Text','Plot X-axis:','Position',[685 520 72 18]);
ddXAxis = uidropdown(tab_ts,'Items',{'IDs','Datetime'},'Value','IDs', ...
    'Position',[758 518 92 22], ...
    'Tooltip','IDs or timestamps for display only.', ...
    'ValueChangedFcn',@onXAxisModeChanged);
uilabel(tab_ts,'Text','ID→hours:','Position',[856 520 62 18]);
edIDtoHours = uieditfield(tab_ts,'numeric','Value',1, ...
    'Position',[920 518 90 22], ...
    'Tooltip','Hours per ID step. Used for lambda conversion when Event basis = IDs.', ...
    'ValueChangedFcn',@onGLOFParamChanged);

% Independent basis for Tab-9 declustering and wavelength pairing
uilabel(tab_ts,'Text','Event basis:','Position',[685 494 80 18]);
ddEventBasis = uidropdown(tab_ts,'Items',{'IDs','Datetime'},'Value','IDs', ...
    'Position',[768 492 112 22], ...
    'Tooltip',['Controls declustering and lambda only. IDs uses sample/ID spacing; ' ...
               'Datetime uses actual elapsed hours (gapSamples value is interpreted as hours).'], ...
    'ValueChangedFcn',@onEventBasisChanged);

% Declustered exceedances report + export
uilabel(tab_ts,'Text','Declustered exceedances:', ...
    'Position',[685 468 165 18],'FontWeight','bold');
btnExportExceed = uibutton(tab_ts,'Text','Export Declustered (.xlsx)', ...
    'Position',[852 465 158 24], ...
    'ButtonPushedFcn',@onExportExceedTab9,'Enable','off');
taExceedRpt = uitextarea(tab_ts,'Position',[685 342 325 120], ...
    'Editable','off','FontName','Courier New','FontSize',9.2, ...
    'Value',{'Exceedances appear after a threshold is applied.'});


% ── GLOF Detection Parameters ─────────────────────────────────────
uilabel(tab_ts,'Text','── GLOF Detection ─────────────────', ...
    'Position',[685 316 325 20],'FontAngle','italic', ...
    'FontColor',[0.15 0.30 0.65],'FontWeight','bold');

uilabel(tab_ts,'Text','Wavelength (hours):','Position',[685 288 148 20]);
edWaveIdx = uieditfield(tab_ts,'numeric','Value',24, ...
    'Position',[836 285 80 24], ...
    'Tooltip',['Maximum gap in hours from the positive cluster end to the negative cluster start. ' ...
               'Equality qualifies. In ID mode the gap uses hours per ID.'], ...
    'ValueChangedFcn',@onGLOFParamChanged);

uilabel(tab_ts,'Text','XCorr threshold:','Position',[685 258 148 20]);
edXCorrThresh = uieditfield(tab_ts,'numeric','Value',0.2, ...
    'Position',[836 255 80 24], ...
    'Tooltip','Minimum cross-correlation value required within the GLOF interval', ...
    'ValueChangedFcn',@onGLOFParamChanged);

btnRunGLOF = uibutton(tab_ts,'Text','▶  Run GLOF Algorithm', ...
    'Position',[685 222 325 28],'FontWeight','bold', ...
    'BackgroundColor',[0.88 0.96 0.88], ...
    'ButtonPushedFcn',@onRunGLOF);

% GLOF results text box
uilabel(tab_ts,'Text','GLOF Results:', ...
    'Position',[685 196 325 20],'FontWeight','bold', ...
    'FontColor',[0.15 0.30 0.65]);
taGLOFRpt = uitextarea(tab_ts,'Position',[685 86 325 104], ...
    'Editable','off','FontName','Courier New','FontSize',9.5, ...
    'Value',{'No river classification available.'});

btnExportGLOF = uibutton(tab_ts,'Text','Export GLOF table (.xlsx)', ...
    'Position',[685 56 325 24], ...
    'ButtonPushedFcn',@onExportGLOF,'Enable','off');

% ---- Export a Tab-9 plot as a MATLAB .fig figure ----
ddFigSel = uidropdown(tab_ts, ...
    'Items',{'Top: Level','Middle: Rate','Bottom: Cross-corr','All three (combined)'}, ...
    'Position',[685 26 200 24], ...
    'Tooltip','Tab 9 figure for export');
btnExportFig = uibutton(tab_ts,'Text','Export .fig', ...
    'Position',[890 26 120 24], ...
    'ButtonPushedFcn',@onExportTSFig);

% =====================================================================
% ----  Tab 10: dA/dT GLOF Detection (Area Change)  -------------------
% =====================================================================
areaGrid = uigridlayout(tab_ts2,[3 2]);
areaGrid.RowHeight = {'1x','1x','1x'};
areaGrid.ColumnWidth = {'2x','1x'};
areaGrid.Padding = [6 6 6 6]; areaGrid.RowSpacing = 6; areaGrid.ColumnSpacing = 8;
areaControls = uigridlayout(areaGrid,[23 4]);
areaControls.Layout.Row = [1 3]; areaControls.Layout.Column = 2;
areaControls.Padding = [2 4 4 4]; areaControls.RowSpacing = 4; areaControls.ColumnSpacing = 4;
areaControls.ColumnWidth = {88,'1x','1x',88};
areaControls.RowHeight = {18,20,18,24,18,24,24,22,22,20,18,'1x', ...
    20,22,22,20,20,22,25,18,'1x',24,24};
areaControls.Scrollable = 'on';

ax_a_area = uiaxes(areaGrid);
ax_a_area.Layout.Row = 1; ax_a_area.Layout.Column = 1;
title(ax_a_area,'Area vs ID / Datetime'); grid(ax_a_area,'on');
xlabel(ax_a_area,'ID / Datetime'); ylabel(ax_a_area,'Area');

ax_a_rate = uiaxes(areaGrid);
ax_a_rate.Layout.Row = 2; ax_a_rate.Layout.Column = 1;
title(ax_a_rate,'dA/dT vs ID / Datetime'); grid(ax_a_rate,'on');
xlabel(ax_a_rate,'ID / Datetime'); ylabel(ax_a_rate,'dA/dT');

ax_a_dadt = uiaxes(areaGrid);
ax_a_dadt.Layout.Row = 3; ax_a_dadt.Layout.Column = 1;
title(ax_a_dadt,'dA vs dT'); grid(ax_a_dadt,'on');
xlabel(ax_a_dadt,'dT'); ylabel(ax_a_dadt,'dA');

% Right panel ─────────────────────────────────────────────────────
% Statistical threshold checkboxes (negative-relevant only)
areaLabel1 = uilabel(areaControls,'Text','Statistical thresholds:','FontWeight','bold');
areaLabel1.Layout.Row = 1; areaLabel1.Layout.Column = [1 4];
cbThP1a   = uicheckbox(areaControls,'Text','P1','Value',false, ...
    'ValueChangedFcn',@onCheckboxThreshA);
cbThP1a.Layout.Row = 2; cbThP1a.Layout.Column = 1;
cbThUStara= uicheckbox(areaControls,'Text','−u* (POT threshold)','Value',false, ...
    'ValueChangedFcn',@onCheckboxThreshA);
cbThUStara.Layout.Row = 2; cbThUStara.Layout.Column = [2 4];

% Arbitrary NEGATIVE threshold entry only
areaLabel3 = uilabel(areaControls,'Text','Arbitrary negative threshold:','FontWeight','bold');
areaLabel3.Layout.Row = 3; areaLabel3.Layout.Column = [1 4];
areaLabel4 = uilabel(areaControls,'Text','Neg (–):');
areaLabel4.Layout.Row = 4; areaLabel4.Layout.Column = 1;
edThNegA  = uieditfield(areaControls,'numeric','Value',0,'Tooltip','Negative lake-area rate threshold');
edThNegA.Layout.Row = 4; edThNegA.Layout.Column = [2 3];
btnAddNegA = uibutton(areaControls,'Text','Add –','ButtonPushedFcn',@onAddNegThreshA);
btnAddNegA.Layout.Row = 4; btnAddNegA.Layout.Column = 4;

% Negative threshold for area change
areaLabel5 = uilabel(areaControls,'Text','Active threshold selection','FontWeight','bold');
areaLabel5.Layout.Row = 5; areaLabel5.Layout.Column = [1 4];
ddNegThreshA = uidropdown(areaControls,'Items',{'(none)','P1','-u*'});
ddNegThreshA.Layout.Row = 6; ddNegThreshA.Layout.Column = [1 3];
btnApplyNegA = uibutton(areaControls,'Text','▶ Apply (–)','ButtonPushedFcn',@(~,~)onApplyThreshA());
btnApplyNegA.Layout.Row = 6; btnApplyNegA.Layout.Column = 4;
btnClearThreshA = uibutton(areaControls,'Text','Clear all threshold lines','ButtonPushedFcn',@onClearThreshA);
btnClearThreshA.Layout.Row = 7; btnClearThreshA.Layout.Column = [1 4];

% X-axis mode (Tab 10)
areaLabel8 = uilabel(areaControls,'Text','X-axis:');
areaLabel8.Layout.Row = 8; areaLabel8.Layout.Column = 1;
ddXAxisA = uidropdown(areaControls,'Items',{'IDs','Datetime'},'Value','IDs', ...
    'Tooltip','Horizontal axis in IDs or timestamps', ...
    'ValueChangedFcn',@onXAxisModeChangedA);
ddXAxisA.Layout.Row = 8; ddXAxisA.Layout.Column = [2 4];

% Row mode mirrors gapSamples. Coordinate modes have a separate gap control.
areaLabel9 = uilabel(areaControls,'Text','Decluster gap');
areaLabel9.Layout.Row = 9; areaLabel9.Layout.Column = 1;
ddGapModeA = uidropdown(areaControls,'Items',{'rows','ID units','hours','days'}, ...
    'Value','rows','Tooltip','Rows use gapSamples. ID units use the mapped IDs. Hours and days use Datetime.', ...
    'ValueChangedFcn',@onGLOFParamChangedA);
ddGapModeA.Layout.Row = 9; ddGapModeA.Layout.Column = [2 3];
edGapTimeA = uieditfield(areaControls,'numeric','Value',24,'Limits',[0 Inf], ...
    'UserData',24,'ValueChangedFcn',@onGLOFParamChangedA);
edGapTimeA.Layout.Row = 9; edGapTimeA.Layout.Column = 4;
cbMergeRunsA = uicheckbox(areaControls,'Text','Merge adjacent exceedance rows first', ...
    'Value',true,'Tooltip',['On retains one minimum per consecutive run before the gap test. ' ...
    'Off applies the gap directly to all exceedances.'],'ValueChangedFcn',@onGLOFParamChangedA);
cbMergeRunsA.Layout.Row = 10; cbMergeRunsA.Layout.Column = [1 4];

% Declustered exceedances report
areaLabel11 = uilabel(areaControls,'Text','Declustered exceedances (criterion 0):','FontWeight','bold');
areaLabel11.Layout.Row = 11; areaLabel11.Layout.Column = [1 4];
taExceedRptA = uitextarea(areaControls, ...
    'Editable','off','FontName','Courier New','FontSize',9.5, ...
    'Value',{'Minima appear after a negative threshold is applied.'});
taExceedRptA.Layout.Row = 12; taExceedRptA.Layout.Column = [1 4];

% ── GLOF Detection Parameters (dA/dT) ─────────────────────────────
areaHeading = uilabel(areaControls,'Text','GLOF Detection (dA/dT)','FontAngle','italic', ...
    'FontColor',[0.15 0.30 0.65],'FontWeight','bold');
areaHeading.Layout.Row = 13; areaHeading.Layout.Column = [1 4];

% Criterion 1: |dA| > dA_Error(i) — area difference vs its (area-unit) error
areaLabel14 = uilabel(areaControls,'Text','dA_Error col (C1):');
areaLabel14.Layout.Row = 14; areaLabel14.Layout.Column = [1 2];
ddDAErr = uidropdown(areaControls,'Items',{'(none)'},'Value','(none)', ...
    'Tooltip',['Criterion 1 requires |dA| to exceed dA_Error ' ...
               'on the same row. Both quantities use area units.'], ...
    'ValueChangedFcn',@onCoreColumnChanged);
ddDAErr.Layout.Row = 14; ddDAErr.Layout.Column = [3 4];

% Rate error: dA/dT_Error(i) — used by the C0b/C0c rate tiers (rate units)
areaLabel15 = uilabel(areaControls,'Text','dA/dT_Error col:');
areaLabel15.Layout.Row = 15; areaLabel15.Layout.Column = [1 2];
ddDErr = uidropdown(areaControls,'Items',{'(none)'},'Value','(none)', ...
    'Tooltip',['Rate error (dA/dT units), used by the C0b/C0c threshold tiers: ' ...
               'dA/dT < threshold − dA/dT_Error → GLOF; threshold − err ≤ dA/dT < threshold − err/2 → potential.'], ...
    'ValueChangedFcn',@onCoreColumnChanged);
ddDErr.Layout.Row = 15; ddDErr.Layout.Column = [3 4];

% Optional stronger threshold test: dA/dT < threshNeg − dA/dT_Error(i)
cbUseDErrThresh = uicheckbox(areaControls, ...
    'Text','Use dA/dT_Error tiers (GLOF / potential)','Value',false, ...
    'Tooltip',['When checked, declustered events that also pass C1 & C2 are tiered by rate: ' ...
               'dA/dT < threshold − dA/dT_Error → GLOF (high confidence); ' ...
               'threshold − err ≤ dA/dT < threshold − err/2 → potential GLOF (needs confirmation).'], ...
    'ValueChangedFcn',@onGLOFParamChangedA);
cbUseDErrThresh.Layout.Row = 16; cbUseDErrThresh.Layout.Column = [1 4];

% Show/hide the dark/light grey error-criteria reference lines (C0b & C0c)
cbShowDELines = uicheckbox(areaControls, ...
    'Text','Show error-criteria lines (C0b dark, C0c light grey)','Value',true, ...
    'Tooltip','Toggle the per-row threshold−err (C0b) and threshold−err/2 (C0c) reference lines on the middle & bottom plots', ...
    'ValueChangedFcn',@onCheckboxThreshA);
cbShowDELines.Layout.Row = 17; cbShowDELines.Layout.Column = [1 4];

areaLabel18 = uilabel(areaControls,'Text','STSI (dT limit)');
areaLabel18.Layout.Row = 18; areaLabel18.Layout.Column = [1 2];
edSTSI = uieditfield(areaControls,'numeric','Value',0, ...
    'Tooltip',['Criterion 2 requires 0 < dT < STSI. ' ...
               'The sampling interval and STSI use the same units.'], ...
    'ValueChangedFcn',@onGLOFParamChangedA);
edSTSI.Layout.Row = 18; edSTSI.Layout.Column = [3 4];

btnRunGLOFA = uibutton(areaControls,'Text','▶  Run dA/dT GLOF Algorithm','FontWeight','bold', ...
    'BackgroundColor',[0.88 0.96 0.88], ...
    'ButtonPushedFcn',@onRunGLOFA);
btnRunGLOFA.Layout.Row = 19; btnRunGLOFA.Layout.Column = [1 4];

% GLOF results text box
areaLabel20 = uilabel(areaControls,'Text','GLOF Results:','FontWeight','bold', ...
    'FontColor',[0.15 0.30 0.65]);
areaLabel20.Layout.Row = 20; areaLabel20.Layout.Column = [1 4];
taGLOFRptA = uitextarea(areaControls, ...
    'Editable','off','FontName','Courier New','FontSize',9.5, ...
    'Value',{'No area classification available.'});
taGLOFRptA.Layout.Row = 21; taGLOFRptA.Layout.Column = [1 4];

btnExportGLOFA = uibutton(areaControls,'Text','Export GLOF table (.xlsx)', ...
    'ButtonPushedFcn',@onExportGLOFA,'Enable','off');
btnExportGLOFA.Layout.Row = 22; btnExportGLOFA.Layout.Column = [1 4];

% ---- Export a Tab-10 plot as a MATLAB .fig figure ----
ddFigSelA = uidropdown(areaControls, ...
    'Items',{'Top: Area','Middle: dA/dT','Bottom: dA vs dT','All three (combined)'}, ...
    'Tooltip','Tab 10 figure for export');
ddFigSelA.Layout.Row = 23; ddFigSelA.Layout.Column = [1 3];
btnExportFigA = uibutton(areaControls,'Text','Export .fig', ...
    'ButtonPushedFcn',@onExportAFig);
btnExportFigA.Layout.Row = 23; btnExportFigA.Layout.Column = 4;

% ---- Tab 6: Body PDF & CDF ----
ax_bpdf = uiaxes(tab_bpdf,'Position',[20 440 650 375]);
title(ax_bpdf,'Body data: histogram + all fitted PDFs'); grid(ax_bpdf,'on');

ax_bcdf = uiaxes(tab_bpdf,'Position',[20 30 650 385]);
title(ax_bcdf,'ECDF vs all fitted CDFs'); grid(ax_bcdf,'on');

ax_bpp  = uiaxes(tab_bpdf,'Position',[685 548 325 265]);
title(ax_bpp,'P-P plot (best AIC/BIC)'); grid(ax_bpp,'on');

ax_baic = uiaxes(tab_bpdf,'Position',[685 288 325 240]);
title(ax_baic,'AIC / BIC by model (lower = better)'); grid(ax_baic,'on');

uilabel(tab_bpdf,'Text','Model Report:','Position',[685 260 325 22],...
    'FontWeight','bold','FontSize',11);
taBodyRpt = uitextarea(tab_bpdf,'Position',[685 30 325 225],...
    'Editable','off','FontName','Courier New','FontSize',10.5,...
    'Value',{'No POT fit available.'});

% Tab 7 reserves the right column for the two tail diagnostics.
bodyGrid = uigridlayout(tab_bqq,[2 2]);
bodyGrid.ColumnWidth = {'2x','1x'};
bodyGrid.RowHeight = {'1x','1x'};
bodyGrid.Padding = [6 6 6 6];
bodyGrid.RowSpacing = 6; bodyGrid.ColumnSpacing = 6;
pnlBodyQQ = uigridlayout(bodyGrid,[3 2]);
pnlBodyQQ.Layout.Row = [1 2]; pnlBodyQQ.Layout.Column = 1;
pnlBodyQQ.Padding = [0 0 0 0];
pnlBodyQQ.RowSpacing = 4; pnlBodyQQ.ColumnSpacing = 4;

ax_bsurv = uiaxes(bodyGrid);
ax_bsurv.Layout.Row = 1; ax_bsurv.Layout.Column = 2;
title(ax_bsurv,'Right-tail survival  P(X > x)  [log]'); grid(ax_bsurv,'on');
ax_bsurv_left = uiaxes(bodyGrid);
ax_bsurv_left.Layout.Row = 2; ax_bsurv_left.Layout.Column = 2;
title(ax_bsurv_left,'Left-tail CDF  P(X < x)  [log]'); grid(ax_bsurv_left,'on');

% Tab 8 uses equal margins above and below the combined distribution plot.
finalGrid = uigridlayout(tab5,[3 2]);
finalGrid.ColumnWidth = {'2x','1x'};
finalGrid.RowHeight = {'1x','6x','1x'};
finalGrid.Padding = [8 8 8 8];
finalGrid.RowSpacing = 0; finalGrid.ColumnSpacing = 10;
ax51 = uiaxes(finalGrid);
ax51.Layout.Row = 2; ax51.Layout.Column = 1;
title(ax51,'Full distribution and fitted densities'); grid(ax51,'on');

reportGrid = uigridlayout(finalGrid,[7 2]);
reportGrid.Layout.Row = [1 3]; reportGrid.Layout.Column = 2;
reportGrid.ColumnWidth = {'1x',126};
reportGrid.RowHeight = {22,28,48,20,'3x',20,'2x'};
reportGrid.Padding = [0 0 0 0];
reportGrid.RowSpacing = 4; reportGrid.ColumnSpacing = 6;
lblProbV = uilabel(reportGrid,'Text','Magnitude v in rate units');
lblProbV.Layout.Row = 1; lblProbV.Layout.Column = [1 2];
edProbV = uieditfield(reportGrid,'numeric','Value',0.03);
edProbV.Layout.Row = 2; edProbV.Layout.Column = 1;
btnProb = uibutton(reportGrid,'Text','Compute P(>v)','ButtonPushedFcn',@onProb);
btnProb.Layout.Row = 2; btnProb.Layout.Column = 2;
lblProbOut = uilabel(reportGrid,'Text','Probability requires a POT fit.', ...
    'FontWeight','bold','WordWrap','on','VerticalAlignment','bottom');
lblProbOut.Layout.Row = 3; lblProbOut.Layout.Column = [1 2];
lblPotReport = uilabel(reportGrid,'Text','POT / GPD Report','FontWeight','bold');
lblPotReport.Layout.Row = 4; lblPotReport.Layout.Column = [1 2];
taReport = uitextarea(reportGrid,'Editable','off','FontName','Courier New','FontSize',12);
taReport.Layout.Row = 5; taReport.Layout.Column = [1 2];
lblBodyReport = uilabel(reportGrid,'Text','Body PDF Best Fit', ...
    'FontWeight','bold','FontColor',[0.55 0.15 0.55]);
lblBodyReport.Layout.Row = 6; lblBodyReport.Layout.Column = [1 2];
taBodyRptTab6 = uitextarea(reportGrid,'Editable','off','FontName','Courier New', ...
    'FontSize',10.5,'Value',{'No POT fit available.'});
taBodyRptTab6.Layout.Row = 7; taBodyRptTab6.Layout.Column = [1 2];

S.AX = struct('Overview',ax00,'DescStats',taDesc, ...
              'MRL',ax11,'Stab',ax12,'IC',ax21,'GOF',ax22, ...
              'QQ',ax31,'Surv',ax32,'TailHist',ax41,'Final',ax51, ...
              'BodyPDF',ax_bpdf,'BodyCDF',ax_bcdf,'BodyPP',ax_bpp,'BodyAIC',ax_baic, ...
              'BodySurv',ax_bsurv,'BodySurvLeft',ax_bsurv_left,'BodyQQPane',pnlBodyQQ, ...
              'BodyRpt',taBodyRpt,'BodyRptTab6',taBodyRptTab6, ...
              'TSLevel',ax_ts_level,'TSRate',ax_ts_rate,'TSXCorr',ax_ts_xcorr,'TSRpt',taExceedRpt);

% Tab 10 (dA/dT) axes + report handles
S.AX2 = struct('Area',ax_a_area,'Rate',ax_a_rate,'DADT',ax_a_dadt,'Rpt',taExceedRptA);

% ---- Tab 11: Summary text area ----
uilabel(tab6,'Text','Full Summary Report', ...
    'Position',[30 800 300 24],'FontWeight','bold','FontSize',13);
taSummary = uitextarea(tab6,'Position',[30 30 960 760], ...
    'Editable','off','FontName','Courier New','FontSize',12);

% Embedded Help
helpGrid=uigridlayout(tab7,[2 2]);
helpGrid.RowHeight={42,'1x'}; helpGrid.ColumnWidth={218,'1x'};
helpGrid.Padding=[14 12 14 8];
helpTitle=uilabel(helpGrid,'Text','GLOFITOS 7.5.3  ·  User guide', ...
    'FontWeight','bold','FontSize',16,'FontColor',[.08 .26 .42]);
helpTitle.Layout.Row=1; helpTitle.Layout.Column=[1 2];
helpSections = { ...
    'Overview & Quick Start'; ...
    'Input Parameters'; ...
    'Tab 1 – Data Overview'; ...
    'Tab 2 – MRL & Stability'; ...
    'Tab 3 – IC & GOF'; ...
    'Tab 4 – QQ & Survival'; ...
    'Tab 5 – Tail Histogram'; ...
    'Tab 6 – Body PDF & CDF'; ...
    'Tab 7 – Body Q-Q Plots'; ...
    'Tab 8 – Final & Probability'; ...
    'Tab 9 – River detection'; ...
    'Tab 10 – Area detection'; ...
    'Tab 11 – Summary Report'; ...
    'Key Concepts (Glossary)'; ...
    'MAD Threshold Analysis'; ...
    'References'};

nav=uigridlayout(helpGrid,[numel(helpSections) 1]);
nav.Layout.Row=2; nav.Layout.Column=1;
nav.Padding=[0 0 0 0]; nav.RowSpacing=4;
nav.RowHeight=repmat({'1x'},1,numel(helpSections));
helpBtns=gobjects(numel(helpSections),1);
for bi=1:numel(helpSections)
    helpBtns(bi)=uibutton(nav,'Text',helpSections{bi},'FontSize',11, ...
        'ButtonPushedFcn',@(~,~)jumpHelpSection(bi));
end
taHelp=uitextarea(helpGrid,'Editable','off','FontSize',13, ...
    'WordWrap','on','Value',buildHelpText(1));
taHelp.Layout.Row=2; taHelp.Layout.Column=2;
ddOptField.ValueChangedFcn = @onCoreColumnChanged;
ddDT.ValueChangedFcn = @onCoreColumnChanged;
edGap.Limits = [0 Inf];
edWaveIdx.Limits = [0 Inf];
edSTSI.Limits = [0 Inf];
edIDtoHours.Limits = [eps Inf];
for ctrl = {ddTail,edUMin,edUMax,edUStep,edMinExc,cbDecl,edGap,cbStrict, ...
        edXiK,edXiTol,edWbic,edWad,edWmrl,edWxi,cbBoot,edBootN,edAlpha}
    ctrl{1}.ValueChangedFcn = @onPotSetting;
end
onDataTypeChange();
if testingGUI, guiRegression(); return; end

    function guiRegression()
        cleanupFig=onCleanup(@()delete(fig));
        cbBoot.Value=false; edGap.Value=1; cbDecl.Value=false;
        edUMin.Value=.05; edUMax.Value=.30; edUStep.Value=.025;
        ddDataType.Value='River Level (dL/dT)'; onDataTypeChange();
        loadWorkbook(fullfile(appRoot,'examples','river.xlsx'));
        ddRawLevel.Value='(none)'; onRun();
        assert(~isempty(S.results),'River POT failed.');
        checkDetectionTabs('river');
        assert(~isempty(S.AX.TSRate.Children),'River rate preview missing.');
        checkDiagnosticLayout();
        onCheckboxThreshA(); onXAxisModeChangedA(); onGLOFParamChangedA();
        checkDetectionTabs('river');
        edThPos.Value=1; onAddPosThresh(); onApplyThresh('pos');
        edThNeg.Value=-1; onAddNegThresh(); onApplyThresh('neg');
        onRunGLOF(); assert(numel(S.gloFResults)==2);
        ddXAxis.Value='Datetime'; onXAxisModeChanged();
        assert(numel(S.gloFResults)==2 && strcmp(btnExportGLOF.Enable,'on'));
        ddRawLevel.Value='RawLevel'; onRawLevelChanged();
        checkDetectionTabs('river');
        assert(isempty(S.gloFResults) && strcmp(btnExportGLOF.Enable,'off'));
        onRunGLOF(); A=riverTable(S.gloFResults,S.colData);
        assert(isequal(A.Interval_Start,[1100;1300]) && isequal(A.Interval_End,[1126;1304]));
        assert(A.Max_Level_ID(1)==1110 && A.Max_Raw_Level_ID(1)==1111 && isnan(A.Max_Raw_Level(2)));
        ddXAxis.Value='IDs'; onXAxisModeChanged();
        ddEventBasis.Value='Datetime'; onEventBasisChanged();
        assert(isempty(S.gloFResults)); onRunGLOF(); assert(numel(S.gloFResults)==1);
        edThNeg.Value=-10; onAddNegThresh(); onApplyThresh('neg');
        assert(isempty(S.gloFPairs) && strcmp(btnExportGLOF.Enable,'off'));
        ddDataType.Value='Area Change (dA/dT)'; onDataTypeChange();
        checkDetectionTabs('area');
        loadWorkbook(fullfile(appRoot,'examples','area.xlsx'));
        assert(strcmp(ddLevel.Value,'Area') && strcmp(ddDLDT.Value,'dAdT'));
        assert(strcmp(ddOptField.Value,'dA') && strcmp(ddDT.Value,'dT'));
        assert(strcmp(ddDAErr.Value,'dA_Error') && strcmp(ddDErr.Value,'dAdT_Error'));
        edGap.Value=1; onRun(); assert(~isempty(S.results),'Area POT failed.');
        assert(strcmp(edGapTimeA.Enable,'off') && edGapTimeA.Value==1);
        assert(taExceedRptA.Layout.Row < areaHeading.Layout.Row && areaHeading.Layout.Row < ddDAErr.Layout.Row);
        checkDetectionTabs('area');
        assert(~isempty(S.AX2.Rate.Children),'Area rate preview missing.');
        onCheckboxThresh(); onXAxisModeChanged(); onEventBasisChanged();
        checkDetectionTabs('area');
        ddDAErr.Value='dA_Error'; ddDErr.Value='dAdT_Error';
        cbUseDErrThresh.Value=true; edSTSI.Value=5; onCoreColumnChanged();
        edThNegA.Value=-1; onAddNegThreshA(); onApplyThreshA(); onRunGLOFA();
        D=areaTable(S.gloFResultsA,true);
        assert(isequal(D.ID,[2100;2200;2300;2400]) && isequal(D.GLOF,[1;0;0;0]));
        assert(isequal(D.Potential,[0;1;0;0]));
        ddXAxisA.Value='Datetime'; onXAxisModeChangedA();
        assert(numel(S.gloFResultsA)==4 && strcmp(btnExportGLOFA.Enable,'on'));
        checkDetectionTabs('area');
        tg.SelectedTab=tab_ts2; drawnow;
        ddGapModeA.Value='days'; onGLOFParamChangedA(ddGapModeA,[]);
        assert(isempty(S.gloFResultsA) && strcmp(btnExportGLOFA.Enable,'off'));
        edGapTimeA.Value=200; onGLOFParamChangedA(edGapTimeA,[]);
        assert(contains(taExceedRptA.Value{1},'2 C0'));
        onRunGLOFA(); assert(isequal([S.gloFResultsA.idVal],[2100 2400]));
        ddXAxisA.Value='IDs'; onXAxisModeChangedA();
        assert(numel(S.gloFResultsA)==2 && strcmp(btnExportGLOFA.Enable,'on'));
        ddGapModeA.Value='hours'; onGLOFParamChangedA(ddGapModeA,[]);
        edGapTimeA.Value=4800; onGLOFParamChangedA(edGapTimeA,[]);
        onRunGLOFA(); assert(isequal([S.gloFResultsA.idVal],[2100 2400]));
        ddGapModeA.Value='rows'; onGLOFParamChangedA(ddGapModeA,[]);
        assert(edGapTimeA.Value==1 && strcmp(edGapTimeA.Enable,'off'));
        onRunGLOFA(); assert(numel(S.gloFResultsA)==4);
        edSTSI.Value=4; onGLOFParamChangedA();
        assert(isempty(S.gloFResultsA) && strcmp(btnExportGLOFA.Enable,'off'));
        edGap.Value=3; onPotSetting();
        assert(isempty(S.results) && strcmp(btnExportReport.Enable,'off'));
        ddDataType.Value='River Level (dL/dT)'; onDataTypeChange();
        checkDetectionTabs('river');
        fprintf('PASS  GLOFITOS 7.5.3 GUI callback smoke test.\n');
    end

    function checkDetectionTabs(expectedMode)
        assert(strcmp(S.datasetMode,expectedMode));
        if strcmp(expectedMode,'river')
            inactive = [S.AX2.Area S.AX2.Rate S.AX2.DADT];
            active = S.AX.TSRate;
            assert(strcmp(btnExportFigA.Enable,'off') && strcmp(btnExportGLOFA.Enable,'off'));
        else
            inactive = [S.AX.TSLevel S.AX.TSRate S.AX.TSXCorr];
            active = S.AX2.Rate;
            assert(strcmp(btnExportFig.Enable,'off') && strcmp(btnExportGLOF.Enable,'off'));
        end
        assert(strcmp(active.Visible,'on'),'Active detection axes are hidden.');
        for k = 1:numel(inactive)
            assert(strcmp(inactive(k).Visible,'off') && isempty(inactive(k).Children), ...
                'The inactive detection tab must have empty, hidden axes.');
        end
    end

    function checkDiagnosticLayout()
        pages={tab1,tab2,tab3,tab4};
        grids={diag1,diag2,diag3,diag4};
        tg.SelectedTab=tab0; drawnow;
        referenceSize=taDesc.Position(3:4);
        for page=1:4
            tg.SelectedTab=pages{page}; drawnow;
            box=guideBoxes(page);
            assert(all(abs(box.Position(3:4)-referenceSize)<=2));
            assert(strcmp(box.Editable,'off') && any(contains(string(box.Value),'https://doi.org/')));
            assert(numel(grids{page}.RowHeight)==1+(page<4));
            jumpHelpSection(page+3); drawnow;
            assert(isequal(string(taHelp.Value(:)),string(box.Value(:))));
        end
        assert(strcmp(ax32.YScale,'log'));
        assert(ax11.Layout.Row==1 && ax12.Layout.Row==2);
        tg.SelectedTab = tab_bqq; drawnow;
        assert(~isempty(S.bodyFits),'No body fit for the river example.');
        nFits = nnz(isfinite(S.bodyFits.logL(:)) & ~cellfun(@isempty,S.bodyFits.quantFuncs(:)));
        panels = pnlBodyQQ.Children;
        assert(nFits > 0 && numel(panels) == nFits,'Missing Q-Q panels.');
        if nFits == 6
            cellsUsed = false(3,2);
            for k = 1:numel(panels)
                cellsUsed(panels(k).Layout.Row,panels(k).Layout.Column) = true;
            end
            assert(all(cellsUsed(:)),'The Q-Q panels do not fill the grid.');
        end
        tg.SelectedTab = tab5;
        edProbV.Value = S.best.u; onProb(); drawnow;
        assert(~isempty(lblProbOut.Text) && lblPotReport.Layout.Row == lblProbOut.Layout.Row+1);
        assert(taReport.Layout.Row == lblPotReport.Layout.Row+1);
        assert(ax51.Layout.Row == 2 && isequal(finalGrid.RowHeight{1},finalGrid.RowHeight{3}));
        tg.SelectedTab = tab_ts;
    end

    function onPotSetting(~,~)
        if ~isempty(S.results) && ~strcmpi(ddTail.Value,S.results.opts.tailMode)
            S.runHistory={};
        elseif ~isempty(S.results)
            S.runHistory = [{buildHistoryEntry(S.results)}, S.runHistory];
            S.runHistory = S.runHistory(1:min(5,numel(S.runHistory)));
        end
        invalidatePot();
    end

    function invalidatePot()
        S.results=[]; S.x=[]; S.bodyFits=[]; S.dataChanged=true;
        S.reportText=''; S.summaryText=''; S.madResults=[];
        S.split=struct('body',[],'tail',[]);
        S.gloFResults=[]; S.gloFPairs=[]; S.gloFResultsA=[];
        S.activeThreshPos=NaN; S.activeThreshNeg=NaN; S.activeThreshNegA=NaN;
        btnExportGLOF.Enable='off'; btnExportExceed.Enable='off';
        btnExportGLOFA.Enable='off'; btnExportSplit.Enable='off'; btnExportReport.Enable='off';
        ddPosThresh.Items={'(none)'}; ddNegThresh.Items={'(none)'}; ddNegThreshA.Items={'(none)'};
        cbThP1.Value=false; cbThP99.Value=false; cbThUStar.Value=false;
        cbThP1a.Value=false; cbThUStara.Value=false;
        lblProbOut.Text=''; lblPctResult.Text='';
        for box={taReport,taSummary,taBodyRpt,taBodyRptTab6,taDesc,taExceedRpt, ...
                taExceedRptA,taGLOFRpt,taGLOFRptA,taMAD}
            box{1}.Value={'No results for the current settings.'};
        end
        for axGroup={S.AX,S.AX2}
            parts=struct2cell(axGroup{1});
            for j=1:numel(parts)
                if isa(parts{j},'matlab.ui.control.UIAxes') && isscalar(parts{j})
                    cla(parts{j},'reset'); legend(parts{j},'off');
                end
            end
        end
        delete(S.AX.BodyQQPane.Children);
        syncDetectionTabs();
        if ~isempty(S.T), setStatus('The current settings require a new POT fit.','b'); end
    end

    function logRun(stage,count)
        if testingGUI, return; end
        try
            folder=fullfile(appRoot,'logs');
            if ~isfolder(folder), mkdir(folder); end
            rec=struct('version','7.5.3','timestampUTC',char(datetime('now','TimeZone','UTC', ...
                'Format','yyyy-MM-dd HH:mm:ss.SSS')),'stage',stage,'count',count, ...
                'file',S.file,'rows',height(S.T),'pot',S.results.opts,'u',S.results.uBest, ...
                'settings',gatherOpts(),'positive',S.activeThreshPos,'negative',S.activeThreshNeg, ...
                'areaThreshold',S.activeThreshNegA,'lambdaHours',edWaveIdx.Value, ...
                'rho',edXCorrThresh.Value,'STSI',edSTSI.Value);
            if strcmp(stage,'POT') && S.results.opts.doADBootstrap
                rec.randomStream=S.rngBeforeFit;
            end
            rec.columns=struct('ID',ddIDTime.Value,'datetime',ddDateTime.Value, ...
                'rate',ddDLDT.Value,'reference',ddLevel.Value,'raw',ddRawLevel.Value, ...
                'correlation',ddXCorr.Value,'delta',ddOptField.Value,'step',ddDT.Value, ...
                'rateError',ddDErr.Value,'areaError',ddDAErr.Value);
            fid=fopen(fullfile(folder,'runs.jsonl'),'a','n','UTF-8');
            if fid<0, error('Cannot append runs.jsonl'); end
            cleanup=onCleanup(@()fclose(fid));
            fprintf(fid,'%s\n',jsonencode(rec));
        catch ME
            warning('GLOFITOS:log','Run log unavailable. %s',ME.message);
        end
    end

    function base=newOutputBase()
        base=strtrim(edBase.Value);
        if isempty(base), base='POT_output'; end
        [~,stem,ext]=fileparts(base);
        base=fullfile(exportRoot,[stem ext]);
    end

    function jumpHelpSection(sectionIdx)
        taHelp.Value = buildHelpText(sectionIdx);
        tg.SelectedTab = tab7;
        scroll(taHelp,'top');
    end

%% -------- Callbacks --------

    function onLoadFile(~,~)
        [fn,fp] = uigetfile({'*.xlsx;*.xls','Excel files'},'Select Excel file');
        if isequal(fn,0), return; end
        loadWorkbook(fullfile(fp,fn));
    end

    function loadWorkbook(fileToRead)
        [~,stem,ext]=fileparts(fileToRead);
        fn=[stem ext];
        candidateFile=string(fileToRead);
        setStatus('Reading table…','b');
        drawnow nocallbacks;

        try
            [T,excludedFooter] = readObservationTable(candidateFile);
        catch ME
            uialert(fig,ME.message,'Read Error'); setStatus('Error reading file','r'); return;
        end
        S.T = T;
        S.file=candidateFile; lblFile.Text = "File: " + fn;

        % --- Clear all previous-session state and displays ---
        clearAllForNewFile();
        syncDetectionTabs();
        lblProbOut.Text=''; S.madResults=[];

        vars    = string(T.Properties.VariableNames);
        optList = [{'(none)'} cellstr(vars)];

        % Column menus for the imported table
        ddIDTime.Items   = optList;
        ddDateTime.Items = optList;
        ddXCorr.Items    = optList;
        ddLevel.Items    = cellstr(vars);
        ddRawLevel.Items = optList;
        ddDLDT.Items     = cellstr(vars);
        ddOptField.Items = optList;
        ddDT.Items       = optList;
        ddDErr.Items     = optList;   % dA/dT_Error (rate error) for C0b/C0c
        ddDAErr.Items    = optList;   % dA_Error (area error) for criterion 1

        isArea = contains(ddDataType.Value, 'Area');
        if isArea
            ddIDTime.Value   = pickVarWithNone(vars, ["ID","id","polygon","Polygon","fid","FID"]);
            ddDateTime.Value = pickVarWithNone(vars, ["datetime","DateTime","Datetime","date_time","timestamp","Timestamp","date","Date","time","Time","fecha","Fecha"]);
            ddXCorr.Value    = pickVarWithNone(vars, ["corr","xcorr","xCorr","correlation","CrossCorr","cross_corr"]);
            assignAreaColumns(vars);
        else
            ddIDTime.Value   = pickVarWithNone(vars, ["ID","id"]);
            ddDateTime.Value = pickVarWithNone(vars, ["datetime","DateTime","Datetime","date_time","Timestamp","timestamp","date","Date","time","Time","fecha","Fecha"]);
            ddXCorr.Value    = pickVarWithNone(vars, ["corr","xcorr","xCorr","correlation","CrossCorr","cross_corr"]);
            choices=vars(~contains(lower(vars),"raw"));
            if isempty(choices), choices=vars; end
            ddLevel.Value = pickVar(choices, ["Level","Nivel","stage","waterlevel"]);
            ddRawLevel.Value = pickVarWithNone(vars, ["RawLevel","Raw_Level","Raw Level","Level_Raw","Level Raw","Nivel_Raw"]);
            ddOptField.Value = pickVarWithNone(vars(~contains(lower(vars),["dt","error"])), ["dL","dLevel","deltaL","deltaLevel"]);
            ddDLDT.Value     = pickVar(vars,    ["dLdt","dLdT","dL/dt","dl_dt","deriv","rate"]);
            ddDT.Value       = pickVarWithNone(vars(~contains(lower(vars),["dadt","dldt","/dt","_dt","error"])), ["dt","dT","deltaT","timediff"]);
        end

        btnRun.Enable  = 'on';
        btnMAD.Enable  = 'on';
        S.runHistory   = {};      % History belongs to the current series.
        S.dataChanged  = true;    % force Data Overview refresh on next Run
        onDateTimeColChanged();   % detect/parse datetime column, update label
        note = '';
        if excludedFooter, note = ' Trailing subtotal excluded.'; end
        setStatus(sprintf('Loaded: %d rows, %d columns.%s',height(T),width(T),note),'g');
    end

    function assignAreaColumns(vars)
        h = areaColumns(vars);
        choices = [{'(none)'} cellstr(vars)];
        ddLevel.Items = choices; ddDLDT.Items = choices;
        ddLevel.Value = h.area; ddDLDT.Value = h.rate;
        ddOptField.Value = h.change; ddDT.Value = h.step;
        ddRawLevel.Value = '(none)';
        ddDAErr.Value = h.areaError; ddDErr.Value = h.rateError;
    end

    function onRun(~,~)
        if isempty(S.T)
            uialert(fig,'An Excel workbook is required.','No data'); return;
        end

        onPotSetting();
        opts = gatherOpts();

        % ddDLDT identifies the rate series for either dataset type.
        dCol = string(ddDLDT.Value);
        if ~ismember(dCol, string(S.T.Properties.VariableNames))
            uialert(fig,'A valid dL/dT or dA/dT column is required.','Column error'); return;
        end
        x = toNumeric(S.T.(dCol));
        x = x(isfinite(x));
        if numel(x) < 100
            uialert(fig,'POT requires at least 100 finite rates.','Data error'); return;
        end
        S.x = x;
        S.datasetMode = opts.datasetMode;

        % Shared series for display and export
        S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
            ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);

        % Overview of the newly imported series
        if S.dataChanged
            plotDataOverview(x, opts.rateLabel, S.AX.Overview, S.AX.DescStats, ...
                edBinWidth.Value);
            S.dataChanged = false;
            drawnow nocallbacks;
        end

        try
            opts = autoRange(opts, x);
        catch ME
            uialert(fig,ME.message,'POT settings'); return;
        end

        setStatus('Running POT scan…','b'); drawnow nocallbacks;
        try
            S.rngBeforeFit=rng;
            R = pot_compute(S.colData.rate, opts);
        catch ME
            uialert(fig, ME.message,'POT error');
            setStatus('POT failed','r'); return;
        end
        % Current fit


        S.results = R;

        S.best.u        = R.uBest;
        S.best.xi       = R.bestFit.xi;
        S.best.beta     = R.bestFit.beta;
        S.best.tailMode = opts.tailMode;

        setStatus('Fitting body distributions…','b'); drawnow nocallbacks;
        try
            S.bodyFits = fit_body_distributions(x, opts.tailMode, R.uBest);
        catch ME
            warning('Body fit failed: %s', ME.message);
            S.bodyFits = [];
        end

        % PDF-u*: threshold where the best body PDF starts to diverge from data
        S.best.pdfUStar = NaN;
        if ~isempty(S.bodyFits)
            try
                S.best.pdfUStar = compute_pdf_ustar(x, opts.tailMode, ...
                                                    R.uBest, S.bodyFits);
                S.bodyFits.pdfUStar = S.best.pdfUStar;
            catch ME
                warning('PDF-u* computation failed: %s', ME.message);
            end
        end

        % Body-fit diagnostics in Tabs 6 and 7
        if ~isempty(S.bodyFits)
            setStatus('Plotting body fits…','b'); drawnow nocallbacks;
            try
                plotBodyFits(S.bodyFits, S.AX);
            catch ME
                warning('Body plot failed: %s', ME.message);
            end
        end

        [Tbody,Ttail]    = splitTable(S.T, ddDLDT.Value, opts.tailMode, R.uBest);
        S.split.body     = Tbody;
        S.split.tail     = Ttail;

        refColName    = string(ddLevel.Value);
        S.reportText  = buildReportText(R, S.bodyFits, opts, refColName, dCol, ddDT.Value);
        S.summaryText = buildSummaryText(R, x, S.bodyFits, opts, refColName, dCol, S.file);
        S.paramsAtFit=buildParamsTxt(opts,ddLevel.Value,ddDLDT.Value,ddDT.Value,S.file);

        taReport.Value  = splitlines(S.reportText);
        taSummary.Value = splitlines(S.summaryText);

        plotAll(R, x, S.bodyFits, opts, S.AX, S.runHistory);

        % Threshold menus include P1, P99 and u*.
        p1val  = prctile(x, 1);
        p99val = prctile(x, 99);
        uBestV = R.uBest;
        if strcmp(S.datasetMode,'river')
            ddPosThresh.Items = {'(none)', ...
                sprintf('P99 = %.4g',p99val),sprintf('u* = %.8g',uBestV)};
            ddNegThresh.Items = {'(none)', ...
                sprintf('P1 = %.4g',p1val),sprintf('-u* = %.8g',-uBestV)};
            plotTimeSeries(S,S.AX,NaN,NaN,buildRefLines(),opts);
        else
            ddNegThreshA.Items = {'(none)', ...
                sprintf('P1 = %.4g',p1val),sprintf('-u* = %.4g',-uBestV)};
            plotAreaTS(S,S.AX2,NaN,buildRefLinesA(),opts);
        end

        btnExportSplit.Enable  = 'on';
        btnExportReport.Enable = 'on';
        logRun('POT',numel(S.x));
        if strlength(R.fitNotice(R.iBest))>0
            setStatus(sprintf('gpfit warning at selected u* = %.5g. See Tab 8.',R.uBest),'r');
        elseif any(strlength(R.fitNotice)>0)
            setStatus(sprintf('u* = %.5g. Other fits raised warnings. See Tab 8.',R.uBest),'b');
        else
            setStatus(sprintf('POT fit    uBest = %.5g  |  xi = %.4g  |  beta = %.4g', ...
                R.uBest, R.bestFit.xi, R.bestFit.beta),'g');
        end
    end

    function onExportSplit(~,~)
        if isempty(S.results) || isempty(S.T)
            uialert(fig,'A POT fit is required.','No results'); return;
        end
        base = newOutputBase();
        try
            names={[base '_body_le_u.xlsx'],[base '_tail_gt_u.xlsx']};
            if any(cellfun(@isfile,names)), error('Split files already exist. A different output base is required.'); end
            saveResults(S.split.body,names{1});
            saveResults(S.split.tail,names{2});
        catch ME
            uialert(fig,ME.message,'Export error'); return;
        end
        setStatus('Exported split tables.','g');
    end

    function onExportReport(~,~)
        if isempty(S.results)
            uialert(fig,'A POT fit is required.','No results'); return;
        end
        base = newOutputBase();
        try
            if any(isfile(string(base)+["_params.txt","_report.txt","_summary.txt"]))
                error('Report files already exist. A different output base is required.');
            end
            paramsTxt=S.paramsAtFit;
            writeTextFile([base '_params.txt'],  paramsTxt);
            writeTextFile([base '_report.txt'],  S.reportText);
            writeTextFile([base '_summary.txt'], S.summaryText);
        catch ME
            uialert(fig,ME.message,'Export error'); return;
        end
        setStatus('Exported report + params.','g');
    end

    function onProb(~,~)
        if isempty(S.results)
            uialert(fig,'A POT fit is required.','No results'); return;
        end
        v = edProbV.Value;
        if ~isfinite(v) || v < 0
            uialert(fig,'The magnitude v must be finite and nonnegative.','Input error'); return;
        end
        u    = S.best.u;
        xi   = S.best.xi;
        beta = S.best.beta;
        if v < u
            lblProbOut.Text = sprintf('v < uBest=%.4g. Tail model valid only for v ≥ u.', u);
            return;
        end
        y        = v - u;
        p_cond=gpSurvival(y,xi,beta);
        p_uncond = S.results.pExceed_uBest * p_cond;
        lblProbOut.Text = sprintf('%s tail (%s), v=%g, P≈%.4g, 1/P≈%.4g samples', ...
            S.results.opts.rateLabel,char(S.best.tailMode),v,p_uncond,1/p_uncond);
    end

    function onComputeMAD(~,~)
        if isempty(S.T)
            uialert(fig,'An Excel workbook is required.','No data'); return;
        end
        dCol = string(ddDLDT.Value);
        if ~ismember(dCol, string(S.T.Properties.VariableNames))
            uialert(fig,'A valid rate column is required.','Column error'); return;
        end
        x = toNumeric(S.T.(dCol));
        x = x(isfinite(x));
        if numel(x) < 20
            uialert(fig,'MAD requires at least 20 finite rates.','Data error'); return;
        end
        k_val = edK.Value;
        b_val = edB.Value;
        if ~isfinite(k_val) || k_val <= 0
            uialert(fig,'k must be a positive number.','Input error'); return;
        end
        if ~isfinite(b_val) || b_val <= 0
            uialert(fig,'b must be a positive number.','Input error'); return;
        end
        gap = edGap.Value;
        doDecl = logical(cbDecl.Value);

        M = compute_mad(toNumeric(S.T.(dCol)), k_val, b_val, doDecl, gap);
        S.madResults = M;

        % MAD results
        L = {};
        if strcmp(S.datasetMode,'area'), L{end+1}=['Rate units  ' S.areaUnits.rate]; end
        L{end+1} = sprintf('Median(X)          = %+.6g', M.med);
        L{end+1} = sprintf('MAD                = %.6g', M.mad);
        L{end+1} = sprintf('Scaled MAD (b·MAD) = %.6g  [b=%.4g]', M.scaledMAD, b_val);
        L{end+1} = '─────────────────────────────────────';
        L{end+1} = sprintf('Upper threshold    = %+.6g  (+k·b·MAD)', M.upperThresh);
        L{end+1} = sprintf('Lower threshold    = %+.6g  (−k·b·MAD)', M.lowerThresh);
        L{end+1} = '─────────────────────────────────────';
        L{end+1} = sprintf('Upper exceedances:');
        L{end+1} = sprintf('  P(X > upper)     = %.5g', M.pUpper);
        L{end+1} = sprintf('  n raw            = %d', M.nUpperRaw);
        L{end+1} = sprintf('  n declustered    = %d', M.nUpperDecl);
        L{end+1} = sprintf('  Return period    = %.1f samples', 1/max(M.pUpper,1e-15));
        L{end+1} = '─────────────────────────────────────';
        L{end+1} = sprintf('Lower exceedances:');
        L{end+1} = sprintf('  P(X < lower)     = %.5g', M.pLower);
        L{end+1} = sprintf('  n raw            = %d', M.nLowerRaw);
        L{end+1} = sprintf('  n declustered    = %d', M.nLowerDecl);
        L{end+1} = sprintf('  Return period    = %.1f samples', 1/max(M.pLower,1e-15));
        L{end+1} = '─────────────────────────────────────';
        L{end+1} = sprintf('  k = %.4g   b = %.4g   N = %d', k_val, b_val, M.n);
        taMAD.Value = L;
        setStatus(sprintf('MAD bounds    Upper %.4g    Lower %.4g', M.upperThresh, M.lowerThresh),'g');
    end


    function onUpdateBins(~,~)
        % Histogram width defaults to automatic spacing at zero.
        if isempty(S.x), return; end
        opts = gatherOpts();
        plotDataOverview(S.x, opts.rateLabel, S.AX.Overview, S.AX.DescStats, ...
            edBinWidth.Value);
    end

    function onComputePct(~,~)
        % Percentile and counts on either side
        if isempty(S.x)
            lblPctResult.Text = 'The percentile summary requires a POT fit.';
            return;
        end
        pv = edPctQuery.Value;
        if ~isfinite(pv) || pv < 0 || pv > 100
            lblPctResult.Text = 'The percentile must be between 0 and 100.';
            return;
        end
        xv     = S.x(isfinite(S.x));
        n      = numel(xv);
        pctVal = prctile(xv, pv);
        nBelow = sum(xv <= pctVal);
        nAbove = sum(xv >  pctVal);
        lblPctResult.Text = sprintf( ...
            'P%.4g  =  %.6g\nBelow (≤): %d pts  (%.2f%%)    Above (>): %d pts  (%.2f%%)', ...
            pv, pctVal, nBelow, 100*nBelow/n, nAbove, 100*nAbove/n);
    end

    function onCheckboxThresh(~,~)
        if ~strcmp(S.datasetMode,'river'), return; end
        % Reference lines affect the display only.
        if isempty(S.results) || isempty(S.x)
            cbThP1.Value = false; cbThP99.Value = false; cbThUStar.Value = false;
            setStatus('Statistical thresholds require a POT fit.','r');
            return;
        end
        opts = gatherOpts();
        plotTimeSeries(S, S.AX, S.activeThreshPos, S.activeThreshNeg, ...
                       buildRefLines(), opts);
        drawRiverMarkers();
    end

    function rl = buildRefLines()
        % Collect which statistical reference lines to show from checkboxes.
        xv = S.x;
        rl.p1    = ternary(cbThP1.Value   && ~isempty(xv), prctile(xv,1),  NaN);
        rl.p99   = ternary(cbThP99.Value  && ~isempty(xv), prctile(xv,99), NaN);
        rl.uStar=NaN; if cbThUStar.Value && ~isempty(S.results), rl.uStar=S.results.uBest; end
    end

    function onAddPosThresh(~,~)
        % Custom positive threshold
        v = edThPos.Value;
        if ~isfinite(v) || v <= 0
            setStatus('Positive threshold must be > 0','r'); return;
        end
        lbl = sprintf('Arbitrary + = %.17g', v);
        if ~any(strcmp(lbl,ddPosThresh.Items))
            ddPosThresh.Items = [ddPosThresh.Items, {lbl}];
        end
        ddPosThresh.Value = lbl;
        setStatus(sprintf('Added positive threshold %.4g', v),'g');
    end

    function onAddNegThresh(~,~)
        % Custom negative threshold
        v = edThNeg.Value;
        if ~isfinite(v) || v >= 0
            setStatus('Negative threshold must be < 0','r'); return;
        end
        lbl = sprintf('Arbitrary – = %.17g', v);
        if ~any(strcmp(lbl,ddNegThresh.Items))
            ddNegThresh.Items = [ddNegThresh.Items, {lbl}];
        end
        ddNegThresh.Value = lbl;
        setStatus(sprintf('Added negative threshold %.4g', v),'g');
    end

    function onApplyThresh(side)
        if ~strcmp(S.datasetMode,'river'), return; end
        if isempty(S.results) || isempty(S.x)
            setStatus('A POT fit is required.','r'); return;
        end
        opts   = gatherOpts();
        p1val  = prctile(S.x, 1);
        p99val = prctile(S.x, 99);
        uBestV = S.results.uBest;

        if strcmp(side,'pos')
            s = ddPosThresh.Value;
            if     contains(s,'P99'),              S.activeThreshPos =  p99val;
            elseif contains(s,'u*'),               S.activeThreshPos =  uBestV;
            elseif contains(s,'Arbitrary') || contains(s,'=')
                                                   S.activeThreshPos =  str2double(extractAfter(string(s),'='));
            else,                                  S.activeThreshPos =  NaN;
            end
        else
            s = ddNegThresh.Value;
            if     contains(s,'P1') && ~contains(s,'P99'), S.activeThreshNeg = p1val;
            elseif contains(s,'-u*') || (contains(s,'u*') && contains(s,'-'))
                                                           S.activeThreshNeg = -uBestV;
            elseif contains(s,'Arbitrary') || contains(s,'=')
                                                           S.activeThreshNeg = str2double(extractAfter(string(s),'='));
            else,                                          S.activeThreshNeg = NaN;
            end
        end
        if S.activeThreshPos<=0 || S.activeThreshNeg>=0
            if S.activeThreshPos<=0, S.activeThreshPos=NaN; ddPosThresh.Value='(none)'; end
            if S.activeThreshNeg>=0, S.activeThreshNeg=NaN; ddNegThresh.Value='(none)'; end
            setStatus('River thresholds must have the indicated sign.','r');
        end
        % Applying a threshold clears the stored classification until the next run.
        S.gloFResults = [];
        S.gloFPairs   = [];
        btnExportGLOF.Enable = 'off';
        taGLOFRpt.Value = {'The threshold changed. A new river classification is required.'};
        btnExportExceed.Enable = ternary(isfinite(S.activeThreshPos) || isfinite(S.activeThreshNeg), 'on', 'off');
        plotTimeSeries(S, S.AX, S.activeThreshPos, S.activeThreshNeg, ...
                       buildRefLines(), opts);
    end

    function onClearThresholds(~,~)
        if ~strcmp(S.datasetMode,'river'), return; end
        ddPosThresh.Value='(none)'; ddNegThresh.Value='(none)';
        S.activeThreshPos = NaN;
        S.activeThreshNeg = NaN;
        S.gloFResults = [];
        S.gloFPairs   = [];
        btnExportGLOF.Enable = 'off';
        btnExportExceed.Enable = 'off';
        taGLOFRpt.Value = {'No river classification available.'};
        cbThP1.Value = false; cbThP99.Value = false; cbThUStar.Value = false;
        if ~isempty(S.results)
            opts = gatherOpts();
            rl = struct('p1',NaN,'p99',NaN,'uStar',NaN);
            plotTimeSeries(S, S.AX, NaN, NaN, rl, opts);
        end
        setStatus('Threshold lines cleared.','g');
    end

    function onEventBasisChanged(~,~)
        if ~strcmp(S.datasetMode,'river'), return; end
        % Event basis affects Tab-9 declustering and lambda only; plot x-axis
        % remains controlled independently by ddXAxis.
        if ~isempty(S.T)
            S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
                ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ...
                ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);
        end

        S.gloFResults = [];
        S.gloFPairs   = [];
        btnExportGLOF.Enable = 'off';
        taGLOFRpt.Value = {'Settings changed. A new run is required for classification.'};
        if ~isempty(S.results) && ~isempty(S.x)
            opts = gatherOpts();
            plotTimeSeries(S, S.AX, S.activeThreshPos, S.activeThreshNeg, buildRefLines(), opts);
        end
    end

    function onExportExceedTab9(~,~)
        if ~strcmp(S.datasetMode,'river') || isempty(S.results) || isempty(S.colData.rate)
            uialert(fig,'Export requires a POT fit and an active Tab 9 threshold.','No exceedances'); return;
        end
        if ~isfinite(S.activeThreshPos) && ~isfinite(S.activeThreshNeg)
            uialert(fig,'At least one active threshold is required.','No threshold'); return;
        end
        if ~isempty(S.T)
            S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
                ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ...
                ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);
        end
        opts = gatherOpts();
        rate = S.colData.rate;
        [excPos, excNeg] = tab9DeclusteredIndices(rate, S.activeThreshPos, S.activeThreshNeg, S.colData, opts);
        allExc = sort(union(excPos(:), excNeg(:)));
        if isempty(allExc)
            uialert(fig,'No declustered exceedances for the current thresholds.','No exceedances'); return;
        end
        [idVec, dtVec] = idDateVectors(S.colData);
        nE = numel(allExc);
        Type = strings(nE,1);
        for k=1:nE
            if any(excPos==allExc(k)), Type(k) = "positive"; else, Type(k) = "negative"; end
        end
        ID = idVec(allExc);
        Datetime = dtVec(allExc);
        XCorr = nan(nE,1); Level = nan(nE,1); RawLevel = nan(nE,1);
        dLdT = rate(allExc); dL = nan(nE,1); dT = nan(nE,1);
        if ~isempty(S.colData.xCorr) && numel(S.colData.xCorr)==S.colData.n, XCorr = S.colData.xCorr(allExc); end
        if ~isempty(S.colData.areaLevel) && numel(S.colData.areaLevel)==S.colData.n, Level = S.colData.areaLevel(allExc); end
        if ~isempty(S.colData.rawLevel) && numel(S.colData.rawLevel)==S.colData.n, RawLevel = S.colData.rawLevel(allExc); end
        if ~isempty(S.colData.deltaVal) && numel(S.colData.deltaVal)==S.colData.n, dL = S.colData.deltaVal(allExc); end
        if ~isempty(S.colData.deltaT) && numel(S.colData.deltaT)==S.colData.n, dT = S.colData.deltaT(allExc); end
        if ~isempty(S.colData.rawLevel) && numel(S.colData.rawLevel)==S.colData.n
            Tout = table(Type,ID,Datetime,XCorr,Level,RawLevel,dLdT,dL,dT);
        else
            Tout = table(Type,ID,Datetime,XCorr,Level,dLdT,dL,dT);
        end
        Tout.Source_Row=allExc(:);
        base = newOutputBase();
        [fname,fpath] = uiputfile({'*.xlsx','Excel workbook (*.xlsx)'}, ...
            'Save declustered exceedances', [base '_Declustered_Exceedances.xlsx']);
        if isequal(fname,0), return; end
        try
            saveResults(Tout, fullfile(fpath,fname),S.file);
            setStatus(sprintf('Exported %d declustered exceedances.',nE),'g');
        catch ME
            uialert(fig,sprintf('Write failed:\n%s',ME.message),'Export error');
        end
    end

    function onGLOFParamChanged(~,~)
        onEventBasisChanged();
    end

    function onRunGLOF(~,~)
        % GLOF detection – River Level only.
        % ddEventBasis determines declustering and pairing independently of the plot axis.
        if ~strcmpi(S.datasetMode,'river')
            setStatus('GLOF detection requires River Level dataset type.','r'); return;
        end
        if isempty(S.results) || isempty(S.x)
            setStatus('A POT fit is required.','r'); return;
        end
        if ~isfinite(S.activeThreshPos) || ~isfinite(S.activeThreshNeg)
            setStatus('Both a positive and a negative threshold are required.','r'); return;
        end

        % Detection uses the current column assignments.
        if ~isempty(S.T)
            S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
                ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ...
                ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);
        end

        opts       = gatherOpts();
        onEventBasisChanged();
        waveHours=edWaveIdx.Value; xcorrThr=edXCorrThresh.Value;
        idToHours=opts.idToHours; waveIdx=waveHours/idToHours;
        threshPos=S.activeThreshPos; threshNeg=S.activeThreshNeg;
        try
            [G,P,basisUsed]=detectRiver(S.colData,opts,threshPos,threshNeg,waveHours,xcorrThr);
        catch ME
            taGLOFRpt.Value={ME.message}; setStatus(ME.message,'r'); return;
        end
        S.gloFResults = G;
        S.gloFPairs   = P;
        nG = numel(G);

        % Intervals and peaks for the current classification
        rl0 = buildRefLines();
        plotTimeSeries(S, S.AX, threshPos, threshNeg, rl0, opts);

        drawRiverMarkers();
        logRun('river',nG);
        report=buildGLOFReport(G,P,S,waveIdx,xcorrThr,waveHours,idToHours,basisUsed);
        taGLOFRpt.Value=report(:);
        [metric,~,~]=tab9EventMetric(S.colData,opts);
        nBreaks=nnz(diff(metricSegments(metric)));
        if nBreaks>0
            taGLOFRpt.Value=[{sprintf('Timing discontinuities (%d). No pairing across breaks.',nBreaks)};report(:)];
        end
        btnExportGLOF.Enable = ternary(nG > 0,'on','off');

        setStatus(sprintf('GLOF detection: %d event(s) found [lambda=%gh, rho=%.2f, basis=%s]', ...
            nG,waveHours,xcorrThr,basisUsed),'g');
    end

    function drawRiverMarkers()
        if ~strcmp(S.datasetMode,'river'), return; end
        G=S.gloFResults; P=S.gloFPairs; nG=numel(G);
        if isempty(P), return; end
        xcorrThr=edXCorrThresh.Value;
        [xIdx,~]=buildXAxis(S.colData,ddXAxis.Value);
        starC  = [0.85 0.65 0.00];
        starFC = [1.00 0.88 0.00];
        stripeC    = [1.00 0.70 0.70];
        stripeGray = [0.65 0.65 0.65];

        hold(S.AX.TSLevel,'on');
        hold(S.AX.TSRate,'on');
        if ~isempty(S.colData.xCorr), hold(S.AX.TSXCorr,'on'); end

        for pidx = 1:numel(P)
            if P(pidx).isGLOF, continue; end
            xsg = xIdx(P(pidx).intervalStart);
            xeg = xIdx(P(pidx).intervalEnd);
            for axH = [S.AX.TSLevel, S.AX.TSRate, S.AX.TSXCorr]
                yl = ylim(axH);
                shadeInterval(axH,[xsg xeg xeg xsg],[yl(1) yl(1) yl(2) yl(2)], ...
                    stripeGray,'FaceAlpha',0.18,'EdgeColor','none','HandleVisibility','off');
            end
        end

        for gi = 1:nG
            xs = xIdx(G(gi).intervalStart);
            xe = xIdx(G(gi).intervalEnd);
            for axH = [S.AX.TSLevel, S.AX.TSRate, S.AX.TSXCorr]
                yl = ylim(axH);
                shadeInterval(axH,[xs xe xe xs],[yl(1) yl(1) yl(2) yl(2)], ...
                    stripeC,'FaceAlpha',0.20,'EdgeColor','none','HandleVisibility','off');
            end
            if isfinite(G(gi).maxLevelI)
                plot(S.AX.TSLevel,xIdx(G(gi).maxLevelI), ...
                    S.colData.areaLevel(G(gi).maxLevelI),'p', ...
                    'Color',starC,'MarkerFaceColor',starFC,'MarkerSize',10, ...
                    'LineWidth',1.0,'DisplayName',sprintf('GLOF %d',gi));
            end
            if ~isempty(S.colData.xCorr) && isfinite(G(gi).maxXCorrI)
                plot(S.AX.TSXCorr,xIdx(G(gi).maxXCorrI), ...
                    S.colData.xCorr(G(gi).maxXCorrI),'p', ...
                    'Color',starC,'MarkerFaceColor',starFC,'MarkerSize',10, ...
                    'LineWidth',1.0,'HandleVisibility','off');
            end
        end
        if nG > 0, legend(S.AX.TSLevel,'Location','best','FontSize',8); end
        hold(S.AX.TSLevel,'off');
        hold(S.AX.TSRate,'off');

        if ~isempty(S.colData.xCorr)
            yline(S.AX.TSXCorr,xcorrThr,'--','Color',[0.85 0.33 0.10], ...
                'LineWidth',1.5,'Label',sprintf('rho threshold = %.3f',xcorrThr), ...
                'LabelHorizontalAlignment','left','LabelVerticalAlignment','top', ...
                'HandleVisibility','off');
            hold(S.AX.TSXCorr,'off');
        end
    end

    function onExportGLOF(~,~)
        if isempty(S.gloFResults)
            uialert(fig,'No river events are available for export.', ...
                'No results'); return;
        end
        G  = S.gloFResults;
        nG = numel(G);
        try
            Tout=riverTable(G,S.colData);
        catch ME
            uialert(fig,sprintf('Could not assemble GLOF table:\n%s',ME.message), ...
                'Export error'); return;
        end

        base = newOutputBase();
        [fname,fpath] = uiputfile( ...
            {'*.xlsx','Excel workbook (*.xlsx)';'*.csv','CSV file (*.csv)'}, ...
            'Save GLOF table as',[base '_GLOFs.xlsx']);
        if isequal(fname,0), setStatus('GLOF export cancelled.','b'); return; end
        fullName = fullfile(fpath,fname);
        try
            saveResults(Tout,fullName,S.file);
            setStatus(sprintf('Exported %d GLOFs → %s',nG,fullName),'g');
        catch ME
            uialert(fig,sprintf('Write failed:\n%s',ME.message),'Export error');
            setStatus('GLOF export failed.','r');
        end
    end

    function onExportTSFig(~,~)
        if ~strcmp(S.datasetMode,'river'), return; end
        % Export a Tab-9 plot (or all three) to a MATLAB .fig file by copying
        % the chosen axes into a fresh invisible figure and saving it.
        sel = ddFigSel.Value;
        switch sel
            case 'Top: Level',     axSrc = S.AX.TSLevel;  tag = 'Level';
            case 'Middle: Rate',        axSrc = S.AX.TSRate;   tag = 'Rate';
            case 'Bottom: Cross-corr',  axSrc = S.AX.TSXCorr;  tag = 'XCorr';
            otherwise,                  axSrc = [];            tag = 'AllThree';
        end

        % Nothing to export if the chosen axes have no plotted content
        if ~isempty(axSrc) && isempty(allchild(axSrc))
            uialert(fig,'The selected plot contains no results.','Nothing to export');
            return;
        end

        base = newOutputBase();
        if isempty(base), base = 'POT_output'; end
        defName = sprintf('%s_TS_%s.fig', base, tag);
        [fname, fpath] = uiputfile({'*.fig','MATLAB figure (*.fig)'}, ...
            'Save plot as .fig', defName);
        if isequal(fname,0)
            setStatus('Figure export cancelled.','b'); return;
        end
        fullName = fullfile(fpath, fname);

        try
            fNew = figure('Visible','off','Color','w');
            if isempty(axSrc)
                % Combined: copy all three axes stacked in one figure
                axList = [S.AX.TSLevel, S.AX.TSRate, S.AX.TSXCorr];
                for kAx = 1:3
                    cp = copyobj(axList(kAx), fNew);
                    set(cp,'Units','normalized', ...
                        'Position',[0.13, 0.71 - 0.32*(kAx-1), 0.78, 0.24]);
                end
            else
                cp = copyobj(axSrc, fNew);
                set(cp,'Units','normalized','Position',[0.13 0.11 0.78 0.80]);
            end
            savefig(fNew, fullName);
            close(fNew);
            setStatus(sprintf('Saved figure → %s', fullName),'g');
        catch ME
            if exist('fNew','var') && isgraphics(fNew), close(fNew); end
            uialert(fig,sprintf('Figure export failed:\n%s',ME.message),'Export error');
            setStatus('Figure export failed.','r');
        end
    end

    % =================================================================
    % ----  Tab 10 (dA/dT) callbacks  ---------------------------------
    % =================================================================
    function rl = buildRefLinesA()
        % Reference lines for the dA/dT rate plot from checkboxes (neg side).
        xv = S.x;
        rl.p1    = ternary(cbThP1a.Value    && ~isempty(xv),       prctile(xv,1),      NaN);
        rl.negUStar=NaN; if cbThUStara.Value && ~isempty(S.results), rl.negUStar=-S.results.uBest; end
    end

    function onCheckboxThreshA(~,~)
        if ~strcmp(S.datasetMode,'area'), return; end
        if isempty(S.results) || isempty(S.x)
            cbThP1a.Value = false; cbThUStara.Value = false;
            setStatus('Statistical thresholds require a POT fit.','r'); return;
        end
        opts = gatherOpts();
        plotAreaTS(S, S.AX2, S.activeThreshNegA, buildRefLinesA(), opts);
        drawAreaMarkers();
    end

    function onAddNegThreshA(~,~)
        v = edThNegA.Value;
        if ~isfinite(v) || v >= 0
            setStatus('The dA/dT threshold must be negative.','r'); return;
        end
        lbl = sprintf('Arb %.15g',v);
        if sscanf(lbl,'Arb %f')~=v, lbl=sprintf('Arb %.17g',v); end
        items = ddNegThreshA.Items;
        if ~any(strcmp(items, lbl))
            ddNegThreshA.Items = [items, {lbl}];
        end
        ddNegThreshA.Value = lbl;
        setStatus(sprintf('Added arbitrary negative threshold %.4g', v),'g');
    end

    function onApplyThreshA(~,~)
        if ~strcmp(S.datasetMode,'area'), return; end
        if isempty(S.results) || isempty(S.x)
            setStatus('A POT fit is required.','r'); return;
        end
        s = ddNegThreshA.Value;
        if     strcmp(s,'(none)'),       S.activeThreshNegA = NaN;
        elseif startsWith(s,'Arb'),      S.activeThreshNegA = sscanf(s,'Arb %f');
        elseif contains(s,'-u*'),        S.activeThreshNegA = -S.results.uBest;
        elseif contains(s,'P1'),         S.activeThreshNegA = prctile(S.x,1);
        else,                            S.activeThreshNegA = NaN;
        end
        if S.activeThreshNegA>=0, S.activeThreshNegA=NaN; ddNegThreshA.Value='(none)'; setStatus('A negative threshold is required.','r'); end
        % Threshold changes invalidate previous Tab-10 classifications/export.
        S.gloFResultsA = [];
        btnExportGLOFA.Enable = 'off';
        taGLOFRptA.Value = {'The threshold changed. A new area classification is required.'};
        opts = gatherOpts();
        plotAreaTS(S, S.AX2, S.activeThreshNegA, buildRefLinesA(), opts);
    end

    function onClearThreshA(~,~)
        if ~strcmp(S.datasetMode,'area'), return; end
        ddNegThreshA.Value='(none)';
        S.activeThreshNegA = NaN;
        cbThP1a.Value = false; cbThUStara.Value = false;
        S.gloFResultsA = [];
        btnExportGLOFA.Enable = 'off';
        taGLOFRptA.Value = {'No area classification available.'};
        if ~isempty(S.results)
            opts = gatherOpts();
            plotAreaTS(S, S.AX2, NaN, buildRefLinesA(), opts);
        end
        setStatus('Cleared dA/dT threshold lines.','g');
    end

    function syncAreaGap()
        if strcmp(ddGapModeA.Value,'rows')
            edGapTimeA.Value = edGap.Value;
            edGapTimeA.Enable = 'off';
            edGapTimeA.Tooltip = 'Source-row distance from gapSamples in the left panel.';
        else
            edGapTimeA.Enable = ternary(strcmp(S.datasetMode,'area'),'on','off');
            edGapTimeA.Value = edGapTimeA.UserData;
            edGapTimeA.Tooltip = ['Maximum separation in ' char(ddGapModeA.Value) '. Equality groups the observations.'];
        end
    end

    function onGLOFParamChangedA(src,~)
        if ~strcmp(S.datasetMode,'area'), return; end
        if nargin>0 && isequal(src,edGapTimeA) && ~strcmp(ddGapModeA.Value,'rows')
            edGapTimeA.UserData = edGapTimeA.Value;
        end
        syncAreaGap();
        S.gloFResultsA=[]; btnExportGLOFA.Enable='off';
        taGLOFRptA.Value={'The settings changed. A new classification is required.'};
        if ~isempty(S.results)
            plotAreaTS(S,S.AX2,S.activeThreshNegA,buildRefLinesA(),gatherOpts());
        end
    end

    function onRunGLOFA(~,~)
        % GLOF detection – Area Change (dA/dT) only.
        if ~strcmpi(S.datasetMode,'area')
            setStatus('dA/dT GLOF detection requires Area Change dataset type.','r'); return;
        end
        if isempty(S.results) || isempty(S.x)
            setStatus('A POT fit is required.','r'); return;
        end
        if ~isfinite(S.activeThreshNegA)
            setStatus('A negative dA/dT threshold is required.','r'); return;
        end

        opts   = gatherOpts();

        % A column assignment can change independently of the POT fit.
        if ~isempty(S.T)
            S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
                ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);
        end

        onGLOFParamChangedA();
        threshNeg=S.activeThreshNegA; stsi=edSTSI.Value;
        useDEthresh=opts.useDEthreshA;
        try
            G=detectArea(S.colData,opts,threshNeg,stsi);
        catch ME
            taGLOFRptA.Value={ME.message}; setStatus(ME.message,'r'); return;
        end
        if isempty(G), taGLOFRptA.Value={'No negative exceedances.'}; logRun('area candidates',0); return; end
        S.gloFResultsA = G;
        nGLOF = sum([G.isGLOF]);
        nPot  = sum([G.isPotential]);

        % ── Redraw plots, then mark GLOFs ──
        plotAreaTS(S, S.AX2, threshNeg, buildRefLinesA(), opts);

        drawAreaMarkers();
        logRun('area candidates',numel(G));
        taGLOFRptA.Value = buildGLOFReportA(G, threshNeg, stsi, ddDAErr.Value, ddDErr.Value, useDEthresh, opts);
        btnExportGLOFA.Enable = ternary(numel(G) > 0, 'on', 'off');
        setStatus(sprintf('dA/dT GLOF: %d high-conf + %d potential  [dA_Err=%s, dA/dT_Err=%s, STSI=%.4g %s]', ...
            nGLOF, nPot, ddDAErr.Value, ddDErr.Value, stsi, opts.areaUnits.time), 'g');
    end

    function drawAreaMarkers()
        if ~strcmp(S.datasetMode,'area'), return; end
        G=S.gloFResultsA;
        if isempty(G), return; end
        [xIdx,~]=buildXAxis(S.colData,ddXAxisA.Value);
        starC   = [0.85 0.65 0.00];   % gold edge  — high-confidence GLOF
        starFC  = [1.00 0.88 0.00];   % gold fill
        pStarC  = [0.20 0.20 0.20];   % dark edge  — potential GLOF
        pStarFC = [1.00 1.00 1.00];   % white fill

        hold(S.AX2.Area,'on'); hold(S.AX2.Rate,'on'); hold(S.AX2.DADT,'on');
        for g = 1:numel(G)
            if G(g).isGLOF
                ec = starC; fc = starFC;
            elseif G(g).isPotential
                ec = pStarC; fc = pStarFC;
            else
                continue;
            end
            % Area plot star
            if isfinite(G(g).area)
                plot(S.AX2.Area, xIdx(G(g).idx), G(g).area, 'p', ...
                    'Color',ec,'MarkerFaceColor',fc,'MarkerSize',10, ...
                    'LineWidth',1.0,'HandleVisibility','off');
            end
            % Rate plot star
            plot(S.AX2.Rate, xIdx(G(g).idx), G(g).rate, 'p', ...
                'Color',ec,'MarkerFaceColor',fc,'MarkerSize',10, ...
                'LineWidth',1.0,'HandleVisibility','off');
            % dA-vs-dT plot star (dT must be > 0 for the log x-axis)
            if isfinite(G(g).dT) && isfinite(G(g).dA) && G(g).dT > 0
                plot(S.AX2.DADT, G(g).dT, G(g).dA, 'p', ...
                    'Color',ec,'MarkerFaceColor',fc,'MarkerSize',10, ...
                    'LineWidth',1.0,'HandleVisibility','off');
            end
        end
        hold(S.AX2.Area,'off'); hold(S.AX2.Rate,'off'); hold(S.AX2.DADT,'off');
    end

    function onExportGLOFA(~,~)
        if isempty(S.gloFResultsA)
            uialert(fig,'No area candidates are available for export.', ...
                'No results'); return;
        end
        G  = S.gloFResultsA;          % export ALL declustered minima (the full
        nG = numel(G);                % candidate table shown in the textbox)
        if nG == 0
            uialert(fig,'No declustered minima to export.','No data'); return;
        end
        try
            Tout=areaTable(G,cbUseDErrThresh.Value);
            GLOF=Tout.GLOF;
        catch ME
            uialert(fig,sprintf('Could not assemble table:\n%s',ME.message), ...
                'Export error'); return;
        end
        base = newOutputBase();
        if isempty(base), base = 'POT_output'; end
        defName = [base '_dAdT_GLOFs.xlsx'];
        [fname, fpath] = uiputfile( ...
            {'*.xlsx','Excel workbook (*.xlsx)';'*.csv','CSV file (*.csv)'}, ...
            'Save dA/dT results table as', defName);
        if isequal(fname,0), setStatus('Export cancelled.','b'); return; end
        fullName = fullfile(fpath, fname);
        try
            saveResults(Tout,fullName,S.file);
            nGLOF = sum(GLOF);
            setStatus(sprintf('Exported %d declustered minima (%d GLOFs) → %s', ...
                nG, nGLOF, fullName),'g');
        catch ME
            uialert(fig,sprintf('Write failed:\n%s',ME.message),'Export error');
            setStatus('dA/dT export failed.','r');
        end
    end

    function onExportAFig(~,~)
        if ~strcmp(S.datasetMode,'area'), return; end
        sel = ddFigSelA.Value;
        switch sel
            case 'Top: Area',        axSrc = S.AX2.Area;  tag = 'Area';
            case 'Middle: dA/dT',    axSrc = S.AX2.Rate;  tag = 'dAdT';
            case 'Bottom: dA vs dT', axSrc = S.AX2.DADT;  tag = 'dAvsdT';
            otherwise,               axSrc = [];          tag = 'AllThree';
        end
        if ~isempty(axSrc) && isempty(allchild(axSrc))
            uialert(fig,'The selected plot contains no results.', ...
                'Nothing to export'); return;
        end
        base = newOutputBase();
        if isempty(base), base = 'POT_output'; end
        defName = sprintf('%s_dAdT_%s.fig', base, tag);
        [fname, fpath] = uiputfile({'*.fig','MATLAB figure (*.fig)'}, ...
            'Save plot as .fig', defName);
        if isequal(fname,0), setStatus('Figure export cancelled.','b'); return; end
        fullName = fullfile(fpath, fname);
        try
            fNew = figure('Visible','off','Color','w');
            if isempty(axSrc)
                axList = [S.AX2.Area, S.AX2.Rate, S.AX2.DADT];
                for kAx = 1:3
                    cp = copyobj(axList(kAx), fNew);
                    set(cp,'Units','normalized', ...
                        'Position',[0.13, 0.71 - 0.32*(kAx-1), 0.78, 0.24]);
                end
            else
                cp = copyobj(axSrc, fNew);
                set(cp,'Units','normalized','Position',[0.13 0.11 0.78 0.80]);
            end
            savefig(fNew, fullName);
            close(fNew);
            setStatus(sprintf('Saved figure → %s', fullName),'g');
        catch ME
            if exist('fNew','var') && isgraphics(fNew), close(fNew); end
            uialert(fig,sprintf('Figure export failed:\n%s',ME.message),'Export error');
            setStatus('Figure export failed.','r');
        end
    end


    function onClearHistory(~,~)
        S.runHistory = {};
        % Re-draw current run without ghosts (if a result exists)
        if ~isempty(S.results)
            opts = gatherOpts();
            plotAll(S.results, S.x, S.bodyFits, opts, S.AX, {});
        end
        setStatus('Run history cleared.','g');
    end

    function clearAllForNewFile()
        % A new workbook invalidates prior results and displays.
        % Called whenever a new Excel file is loaded.

        % --- State ---
        S.results     = [];
        S.bodyFits    = [];
        S.x           = [];
        S.runHistory  = {};
        S.dataChanged = true;
        S.split       = struct('body',[],'tail',[]);
        S.reportText  = '';
        S.summaryText = '';

        % --- Axes ---
        axList = {S.AX.Overview, S.AX.MRL, S.AX.Stab, ...
                  S.AX.IC, S.AX.GOF, S.AX.QQ, ...
                  S.AX.Surv, S.AX.TailHist, S.AX.Final, ...
                  S.AX.BodyPDF, S.AX.BodyCDF, S.AX.BodyPP, ...
                  S.AX.BodyAIC, S.AX.BodySurv, S.AX.BodySurvLeft, ...
                  S.AX.TSLevel, S.AX.TSRate, S.AX.TSXCorr, ...
                  S.AX2.Area, S.AX2.Rate, S.AX2.DADT};
        for ai = 1:numel(axList)
            try; cla(axList{ai},'reset'); catch; end
        end
        % Dynamic Q-Q axes
        try
            kids = S.AX.BodyQQPane.Children;
            for ki = 1:numel(kids)
                try; delete(kids(ki)); catch; end
            end
        catch; end

        % --- Text areas ---
        taDesc.Value         = {'No input series analysed.'};
        taReport.Value       = {'No POT fit available.'};
        taSummary.Value      = {'No POT fit available.'};
        taBodyRpt.Value      = {'No POT fit available.'};
        taBodyRptTab6.Value  = {'No POT fit available.'};
        taExceedRpt.Value    = {'A POT fit and an active threshold are required.'};

        % --- Labels and result displays ---
        lblPctResult.Text = 'Percentile results appear here.';
        taMAD.Value       = {'No MAD estimates available.'};

        % --- Threshold dropdowns reset ---
        ddPosThresh.Items = {'(none)','P99','u*','— arbitrary —'};
        ddNegThresh.Items = {'(none)','P1','-u*','— arbitrary —'};
        ddIDTime.Items    = {'(none)'};
        ddDateTime.Items  = {'(none)'};
        ddXCorr.Items     = {'(none)'};
        ddRawLevel.Items  = {'(none)'};
        ddRawLevel.Value  = '(none)';

        % --- State ---
        S.colData         = struct('idTime',[],'dtCol',[],'xCorr',[],'areaLevel',[],'rawLevel',[], ...
                                   'rate',[],'deltaVal',[],'deltaT',[],'dErr',[],'dAErr',[],'n',0);
        S.activeThreshPos = NaN;
        S.activeThreshNeg = NaN;
        S.gloFResults     = [];
        S.gloFPairs       = [];

        taGLOFRpt.Value   = {'No river classification available.'};
        btnExportGLOF.Enable = 'off';

        % --- Tab 10 (dA/dT) reset ---
        S.activeThreshNegA = NaN;
        S.gloFResultsA     = [];
        ddNegThreshA.Items = {'(none)','P1','-u*'};
        ddDErr.Items       = {'(none)'};
        ddDErr.Value       = '(none)';
        ddDAErr.Items      = {'(none)'};
        ddDAErr.Value      = '(none)';
        cbUseDErrThresh.Value = false;
        cbShowDELines.Value   = true;
        ddGapModeA.Value = 'rows';
        edGapTimeA.UserData = 24; cbMergeRunsA.Value = true;
        taExceedRptA.Value = {'Minima appear after a negative threshold is applied.'};
        taGLOFRptA.Value   = {'No area classification available.'};
        btnExportGLOFA.Enable = 'off';

        % --- Datetime / x-axis reset ---
        S.idTimeIsDatetime = false;
        ddXAxis.Value      = 'IDs';
        ddEventBasis.Value = 'IDs';
        btnExportExceed.Enable = 'off';
        ddXAxisA.Value     = 'IDs';
        edIDtoHours.Value  = 1;

        % --- Buttons ---
        btnRun.Enable          = 'off';
        btnMAD.Enable          = 'off';
        btnExportSplit.Enable  = 'off';
        btnExportReport.Enable = 'off';
    end

    function refreshAreaUnits()
        if ~strcmp(S.datasetMode,'area')
            S.areaUnits=[];
            lblProbV.Text='Magnitude v in rate units';
            areaLabel1.Text='Statistical thresholds:';
            areaLabel1.FontColor=[0 0 0]; areaLabel1.Tooltip='';
            areaLabel18.Text='STSI (dT limit)';
            areaLabel14.Text='dA_Error col (C1):';
            areaLabel15.Text='dA/dT_Error col:';
            areaLabel3.Text='Arbitrary negative threshold:';
            lbl5.Tooltip=''; lbl6.Tooltip='Rate column for river level';
            lbl7.Tooltip=''; lbl8.Tooltip='';
            return
        end
        step=[]; dates=[];
        if ~isempty(S.T)
            names=string(S.T.Properties.VariableNames);
            if any(names==string(ddDT.Value)), step=S.T.(ddDT.Value); end
            if any(names==string(ddDateTime.Value)), dates=S.T.(ddDateTime.Value); end
        end
        headers=string({ddLevel.Value,ddOptField.Value,ddDLDT.Value,ddDT.Value});
        U=areaDisplayUnits(headers,step,dates);
        S.areaUnits=U;
        lbl5.Text=['Area col (' U.area '):'];
        if strcmp(U.area,'?'), lbl5.Text='Area col (m² or km²?):'; end
        lbl6.Text=['Rate dA/dT (' U.rate '):'];
        lbl7.Text=['dA col (' U.change '):'];
        lbl8.Text=['dT step (' U.time '):'];
        lblProbV.Text=['Magnitude v (' U.rate ')'];
        areaLabel3.Text=['Arbitrary negative threshold (' U.rate ')'];
        areaLabel18.Text=['STSI limit (' U.time ')'];
        areaLabel14.Text=['dA error (' U.change ')'];
        areaLabel15.Text=['Rate error (' U.rate ')'];
        areaLabel1.Text='Statistical thresholds';
        areaLabel1.FontColor=[0 0 0];
        if U.conflict
            areaLabel1.Text='Check units and timestamps before use';
            areaLabel1.FontColor=[.72 .17 .03];
        elseif contains(U.note,'?')
            areaLabel1.Text='Statistical thresholds   |   ? = unknown unit';
        end
        for item={lbl5,lbl6,lbl7,lbl8,areaLabel1,areaLabel3,areaLabel18}
            item{1}.Tooltip=U.note;
        end
    end

    function onRateColumnChanged(~,~)
        refreshAreaUnits();
        % A rate-column change makes all prior POT/GLOF classifications stale.
        S.runHistory={}; invalidatePot();
    end

    function onCoreColumnChanged(~,~)
        refreshAreaUnits();
        if isempty(S.T) || isempty(S.results), return; end
        if strcmp(S.datasetMode,'area') && ~isequal(S.areaUnits,S.results.opts.areaUnits)
            % Prevent a label inferred from an old mapping appearing on a new fit.
            S.runHistory={}; invalidatePot();
            setStatus('Unit labels changed. Run POT again and check the numerical limits.','b');
            return
        end
        if strcmp(S.datasetMode,'river')
            onEventBasisChanged();
        else
            % A new mapping must be available before the area preview is redrawn.
            S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
                ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ...
                ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);
            onGLOFParamChangedA();
        end
    end

    function onIDColumnChanged(~,~)
        onCoreColumnChanged();
    end

    function onRawLevelChanged(~,~)
        onCoreColumnChanged();
    end

    function onDateTimeColChanged(~,~)
        % Detect whether the chosen Datetime column parses as dates, and show
        % the result in the Datetime field label.
        S.idTimeIsDatetime = false;
        detected = 'none';
        if ~isempty(S.T) && ~strcmp(ddDateTime.Value,'(none)')
            vn = string(ddDateTime.Value);
            if ismember(vn, string(S.T.Properties.VariableNames))
                col = S.T.(vn);
                if isDatetimeCol(col)
                    S.idTimeIsDatetime = true;
                    detected = 'datetime ✓';
                else
                    detected = 'not parseable';
                end
            end
        end
        lbl3b.Text = sprintf('Datetime col [%s]:', detected);
        S.dataChanged = true;
        onCoreColumnChanged();
    end

    function onXAxisModeChanged(~,~)
        if ~strcmp(S.datasetMode,'river'), return; end
        % Tab 9 display axis
        if isempty(S.results) || isempty(S.x), return; end
        % The plot uses the current column assignments.
        if ~isempty(S.T)
            S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
                ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);
        end
        if strcmpi(ddXAxis.Value,'Datetime')
            dt = parseDatetimeCol(S.colData.dtCol);
            if isempty(dt) || numel(dt) ~= S.colData.n || all(isnat(dt))
                setStatus(['The selected Datetime column ("' char(string(ddDateTime.Value)) ...
                    '") contains no usable timestamps. ' ...
                    'The plot uses IDs.'],'b');
                ddXAxis.Value = 'IDs';
            end
        end
        opts = gatherOpts();
        plotTimeSeries(S, S.AX, S.activeThreshPos, S.activeThreshNeg, ...
                       buildRefLines(), opts);
        % Re-overlay GLOF markers if a detection already exists
        drawRiverMarkers();
    end

    function onXAxisModeChangedA(~,~)
        if ~strcmp(S.datasetMode,'area'), return; end
        % Tab 10 x-axis toggle.
        if isempty(S.results) || isempty(S.x), return; end
        % The plot uses the current column assignments.
        if ~isempty(S.T)
            S.colData = extractColData(S.T, ddIDTime.Value, ddXCorr.Value, ...
                ddLevel.Value, ddDLDT.Value, ddOptField.Value, ddDT.Value, ddDErr.Value, ddDateTime.Value, ddDAErr.Value, ddRawLevel.Value);
        end
        if strcmpi(ddXAxisA.Value,'Datetime')
            dt = parseDatetimeCol(S.colData.dtCol);
            if isempty(dt) || numel(dt) ~= S.colData.n || all(isnat(dt))
                setStatus(['The selected Datetime column ("' char(string(ddDateTime.Value)) ...
                    '") contains no usable timestamps. ' ...
                    'The plot uses IDs.'],'b');
                ddXAxisA.Value = 'IDs';
            end
        end
        opts = gatherOpts();
        plotAreaTS(S, S.AX2, S.activeThreshNegA, buildRefLinesA(), opts);
        drawAreaMarkers();
    end

    function onDataTypeChange(~,~)
        isArea = contains(ddDataType.Value, 'Area');
        S.datasetMode=ternary(isArea,'area','river');
        invalidatePot();
        if isArea
            lbl3.Text = 'ID column (opt):';
            lbl4.Text = 'Cross-corr col (opt):';
            lbl5.Text = 'Area col (m² or km²):';
            lbl5b.Text = 'Raw Level col (N/A):';
            lbl6.Text = 'Rate col (dA/dT):';
            lbl7.Text = 'dA col (opt):';
            lbl8.Text = 'dT step col (opt):';
        else
            lbl3.Text = 'ID column (opt):';
            lbl4.Text = 'Cross-corr col (opt):';
            lbl5.Text = 'Level col (m or unit):';
            lbl5b.Text = 'Raw Level col (opt):';
            lbl6.Text = 'Rate col (dL/dT):';
            lbl7.Text = 'dL col (opt):';
            lbl8.Text = 'dT step col (opt):';
        end
        % A workbook can be opened before the dataset type is selected.
        if isArea && ~isempty(S.T)
            assignAreaColumns(string(S.T.Properties.VariableNames));
        end
        % Refresh the datetime detection readout
        onDateTimeColChanged();
        S.dataChanged = true;
        S.runHistory  = {};
    end

    function syncDetectionTabs()
        % A reset can restore axes visibility. Only the selected dataset has plots.
        isArea = strcmp(S.datasetMode,'area');
        riverEnable = ternary(isArea,'off','on');
        areaEnable = ternary(isArea,'on','off');
        set([S.AX.TSLevel S.AX.TSRate S.AX.TSXCorr],'Visible',riverEnable);
        set([S.AX2.Area S.AX2.Rate S.AX2.DADT],'Visible',areaEnable);
        for item = {ddRawLevel,cbThP1,cbThP99,cbThUStar,edThPos,btnAddPos, ...
                edThNeg,btnAddNeg,ddPosThresh,btnApplyPos,ddNegThresh,btnApplyNeg, ...
                btnClearThresh,ddXAxis,edIDtoHours,ddEventBasis,edWaveIdx, ...
                edXCorrThresh,btnRunGLOF,ddFigSel,btnExportFig}
            item{1}.Enable = riverEnable;
        end
        for item = {cbThP1a,cbThUStara,edThNegA,btnAddNegA,ddNegThreshA, ...
                btnApplyNegA,btnClearThreshA,ddXAxisA,ddGapModeA,cbMergeRunsA, ...
                ddDAErr,ddDErr,cbUseDErrThresh,cbShowDELines,edSTSI, ...
                btnRunGLOFA,ddFigSelA,btnExportFigA}
            item{1}.Enable = areaEnable;
        end
        syncAreaGap();
        % Table export remains conditional on results from the active tab.
        if isArea
            btnExportGLOF.Enable = 'off'; btnExportExceed.Enable = 'off';
            taExceedRpt.Value = {'Tab 9 is available for River Level data.'};
            taGLOFRpt.Value = {'Area Change results appear in Tab 10.'};
        else
            btnExportGLOFA.Enable = 'off';
            taExceedRptA.Value = {'Tab 10 is available for Area Change data.'};
            taGLOFRptA.Value = {'River Level results appear in Tab 9.'};
        end
    end

    function opts = gatherOpts()
        opts = struct();
        opts.tailMode   = string(ddTail.Value);
        opts.uMin       = edUMin.Value;
        opts.uMax       = edUMax.Value;
        opts.uStep      = edUStep.Value;
        opts.minExceed  = edMinExc.Value;
        opts.doDecluster = logical(cbDecl.Value);
        opts.gapSamples  = edGap.Value;
        opts.strictEVT   = logical(cbStrict.Value);
        opts.xiStabilityWindowK = edXiK.Value;
        opts.xiStabilityTolAbs  = edXiTol.Value;
        opts.wBIC  = edWbic.Value;
        opts.wAD   = edWad.Value;
        opts.wMRL  = edWmrl.Value;
        opts.wXi   = edWxi.Value;
        opts.doADBootstrap = logical(cbBoot.Value);
        opts.bootstrapN    = edBootN.Value;
        opts.alphaGOF      = edAlpha.Value;
        % Dataset type determines the detection tab and reporting units.
        if contains(ddDataType.Value, 'Area')
            opts.datasetMode = 'area';
            opts.areaUnits   = S.areaUnits;
            opts.rateLabel   = ['dA/dT (' S.areaUnits.rate ')'];
            opts.refLabel    = ['Area (' S.areaUnits.area ')'];
        else
            opts.datasetMode = 'river';
            opts.rateLabel   = 'dL/dT';
            opts.refLabel    = 'Level';
        end
        % X-axis display modes (per tab) and ID→hours conversion
        opts.xAxisMode  = ddXAxis.Value;    % Tab 9 display only
        opts.eventBasis = ddEventBasis.Value; % Tab 9 declustering + lambda
        opts.xAxisModeA = ddXAxisA.Value;   % Tab 10
        opts.idToHours  = edIDtoHours.Value;
        opts.useDEthreshA = logical(cbUseDErrThresh.Value);  % Tab 10 dE-threshold band
        opts.showDELines  = logical(cbShowDELines.Value);    % Tab 10 grey error lines
        opts.gapModeA     = ddGapModeA.Value;                % Tab 10 decluster gap metric
        opts.gapTimeA     = edGapTimeA.Value;                % Current gap in the selected units
        opts.mergeRunsA   = logical(cbMergeRunsA.Value);
    end

    function setStatus(msg, color)
        switch lower(color)
            case 'g'; lblStatus.FontColor = [0 0.5 0.1];
            case 'r'; lblStatus.FontColor = [0.8 0 0];
            otherwise; lblStatus.FontColor = [0 0.35 0.75];
        end
        lblStatus.Text = "Status: " + msg;
        drawnow nocallbacks;
    end

end % pot_gpd_gui_7_5_3

function [plots,side]=diagnosticFrame(parent,heights)
% Nominal right-hand box 345 by 656 at a content height of 840.
frame=uigridlayout(parent,[1 2]);
frame.RowHeight={'1x'}; frame.ColumnWidth={'1x',345};
frame.Padding=[20 0 10 8]; frame.ColumnSpacing=15;
plots=uigridlayout(frame,[numel(heights) 1]);
plots.Layout.Row=1; plots.Layout.Column=1;
plots.RowHeight=heights; plots.RowSpacing=8; plots.Padding=[0 0 0 0];
side=uigridlayout(frame,[3 1]);
side.Layout.Row=1; side.Layout.Column=2;
side.RowHeight={66,'1x',118}; side.RowSpacing=0; side.Padding=[0 0 0 0];
end

function box=makeReadingPanel(side,question,tip,topic,callback)
heading=uilabel(side,'Text',question,'WordWrap','on','FontSize',14, ...
    'FontWeight','bold','FontColor',[.06 .26 .40]);
heading.Layout.Row=1; heading.Layout.Column=1;
box=uitextarea(side,'Editable','off','WordWrap','on','FontSize',13, ...
    'Value',buildHelpText(topic),'FontColor',[.10 .19 .26]);
box.Layout.Row=2; box.Layout.Column=1;
footer=uigridlayout(side,[2 1]);
footer.Layout.Row=3; footer.Layout.Column=1;
footer.Padding=[0 10 0 4]; footer.RowHeight={'1x',30}; footer.RowSpacing=4;
uilabel(footer,'Text',tip,'WordWrap','on','FontSize',12,'FontColor',[.02 .36 .34]);
uibutton(footer,'Text','Open this topic in Help','ButtonPushedFcn',callback);
end

function [G,P,basisUsed]=detectRiver(CD,opts,threshPos,threshNeg,waveHours,xcorrThr)
% Event locations refer to source rows. Missing peaks have no row index.
rate=CD.rate;
if numel(rate)~=CD.n || ~(threshPos>0 && threshNeg<0)
    error('River detection requires a rate column and opposite-signed thresholds.');
end
idToHours=opts.idToHours;
if ~isfinite(waveHours) || waveHours<0 || ~isfinite(xcorrThr)
    error('The wavelength or correlation cutoff is invalid.');
end
if isempty(CD.xCorr) || ~any(isfinite(CD.xCorr))
    error('River detection requires finite cross-correlation values.');
end
[eventMetric,gapLimit,basisUsed]=tab9EventMetric(CD,opts);
if isempty(eventMetric), error('The selected timing coordinate is unavailable.'); end
useDatetimeBasis=strcmpi(basisUsed,'Datetime');
if ~useDatetimeBasis && (~isfinite(idToHours) || idToHours<=0)
    error('Hours per ID must be positive.');
end
segments=metricSegments(eventMetric);
rawPos=find(isfinite(rate) & rate>threshPos);
rawNeg=find(isfinite(rate) & rate<threshNeg);
[posValsRaw,posIdx,posClMin,posClMax]=get_cluster_bounds(rate(rawPos),rawPos,gapLimit,eventMetric);
[negValsRaw,negIdx,negClMin,negClMax]=get_cluster_bounds(-rate(rawNeg),rawNeg,gapLimit,eventMetric);
negVals=-negValsRaw;
nPosCl=numel(posIdx); nNegCl=numel(negIdx);
G=struct('intervalStart',{},'intervalEnd',{},'maxLevelVal',{},'maxLevelI',{}, ...
    'maxRawLevelVal',{},'maxRawLevelI',{},'maxRate',{},'maxRateI',{}, ...
    'minRate',{},'minRateI',{},'maxXCorr',{},'maxXCorrI',{},'gapHours',{});
P=struct('intervalStart',{},'intervalEnd',{},'maxXCorr',{},'isGLOF',{});
negUsed = false(nNegCl,1);

for pi = 1:nPosCl
    bestNi  = 0;
    bestGap = inf;
    for ni = 1:nNegCl
        if negUsed(ni), continue; end
        if negClMin(ni) <= posClMax(pi), continue; end
        if segments(posClMax(pi))~=segments(negClMin(ni)), continue; end
        t1=eventMetric(posClMax(pi));
        t2=eventMetric(negClMin(ni));
        gapMetric=t2-t1;
        if ~isfinite(gapMetric) || gapMetric<0, continue; end
        if useDatetimeBasis
            gapHours=gapMetric;               % metric already elapsed hours
        else
            gapHours=gapMetric*idToHours;     % actual ID difference -> hours
        end
        if ~isfinite(gapHours) || gapHours > waveHours + 8*eps(max([1 gapHours waveHours])), continue; end % The pairing limit is inclusive.

        if gapHours < bestGap
            bestGap = gapHours;
            bestNi  = ni;
        end
    end
    if bestNi == 0, continue; end
    ni = bestNi;
    negUsed(ni) = true;

    iStart = posClMin(pi);
    iEnd   = negClMax(ni);
    inInt  = (iStart:iEnd)';
    if isempty(inInt), continue; end
    [maxXCorrVal,maxXCorrI]=finiteMaximum(CD.xCorr,inInt);
    passedXCorr=isfinite(maxXCorrVal) && maxXCorrVal>=xcorrThr;
    P(end+1)=struct('intervalStart',iStart,'intervalEnd',iEnd, ...
        'maxXCorr',maxXCorrVal,'isGLOF',passedXCorr);
    if ~passedXCorr, continue; end
    [maxLvlVal,maxLvlI]=finiteMaximum(CD.areaLevel,inInt);
    [maxRawVal,maxRawI]=finiteMaximum(CD.rawLevel,inInt);
    g = numel(G)+1;
    G(g).gapHours=bestGap;
    G(g).intervalStart = iStart;
    G(g).intervalEnd   = iEnd;
    G(g).maxLevelVal   = maxLvlVal;
    G(g).maxLevelI     = maxLvlI;
    G(g).maxRawLevelVal= maxRawVal;
    G(g).maxRawLevelI  = maxRawI;
    G(g).maxRate       = posValsRaw(pi);
    G(g).maxRateI      = posIdx(pi);
    G(g).minRate       = negVals(ni);
    G(g).minRateI      = negIdx(ni);
    G(g).maxXCorr      = maxXCorrVal;
    G(g).maxXCorrI     = maxXCorrI;
end
end

function [value,row]=finiteMaximum(values,rows)
value=NaN; row=NaN;
if isempty(values), return; end
valid=rows(isfinite(values(rows)));
if isempty(valid), return; end
[value,k]=max(values(valid));
row=valid(k);
end

function segments=metricSegments(metric)
v=metric(:);
segments=cumsum([true; ~isfinite(diff(v)) | diff(v)<=0]);
end

function Tout=riverTable(G,CD)
nG = numel(G);
getCol = @(fld) cellfun(@localScalar, {G.(fld)}).';
[idVec, dtVec] = idDateVectors(CD);
GLOF_ID = (1:nG).';
iStart = getCol('intervalStart'); iEnd = getCol('intervalEnd');
iMaxL  = getCol('maxLevelI');
iMaxR  = getCol('maxRawLevelI');
iMaxDR = getCol('maxRateI');
iMinDR = getCol('minRateI');
iMaxXC = getCol('maxXCorrI');

Interval_Start          = indexNumeric(idVec,iStart);
Interval_Start_Datetime = indexDatetime(dtVec,iStart);
Interval_End            = indexNumeric(idVec,iEnd);
Interval_End_Datetime   = indexDatetime(dtVec,iEnd);

Max_Level          = getCol('maxLevelVal');
Max_Level_ID       = indexNumeric(idVec,iMaxL);
Max_Level_Datetime = indexDatetime(dtVec,iMaxL);

Max_dLdT          = getCol('maxRate');
Max_dLdT_ID       = indexNumeric(idVec,iMaxDR);
Max_dLdT_Datetime = indexDatetime(dtVec,iMaxDR);
Min_dLdT          = getCol('minRate');
Min_dLdT_ID       = indexNumeric(idVec,iMinDR);
Min_dLdT_Datetime = indexDatetime(dtVec,iMinDR);

Max_XCorr          = getCol('maxXCorr');
Max_XCorr_ID       = indexNumeric(idVec,iMaxXC);
Max_XCorr_Datetime = indexDatetime(dtVec,iMaxXC);

haveRaw = ~isempty(CD.rawLevel) && numel(CD.rawLevel)==CD.n;
if haveRaw
    Max_Raw_Level          = getCol('maxRawLevelVal');
    Max_Raw_Level_ID       = indexNumeric(idVec,iMaxR);
    Max_Raw_Level_Datetime = indexDatetime(dtVec,iMaxR);
    Tout = table(GLOF_ID, ...
        Interval_Start,Interval_Start_Datetime,Interval_End,Interval_End_Datetime, ...
        Max_Level,Max_Level_ID,Max_Level_Datetime, ...
        Max_Raw_Level,Max_Raw_Level_ID,Max_Raw_Level_Datetime, ...
        Max_dLdT,Max_dLdT_ID,Max_dLdT_Datetime, ...
        Min_dLdT,Min_dLdT_ID,Min_dLdT_Datetime, ...
        Max_XCorr,Max_XCorr_ID,Max_XCorr_Datetime);
else
    Tout = table(GLOF_ID, ...
        Interval_Start,Interval_Start_Datetime,Interval_End,Interval_End_Datetime, ...
        Max_Level,Max_Level_ID,Max_Level_Datetime, ...
        Max_dLdT,Max_dLdT_ID,Max_dLdT_Datetime, ...
        Min_dLdT,Min_dLdT_ID,Min_dLdT_Datetime, ...
        Max_XCorr,Max_XCorr_ID,Max_XCorr_Datetime);
end
% Append row keys for disambiguation when IDs or timestamps repeat.
Tout.Start_Row=iStart; Tout.End_Row=iEnd; Tout.Pair_Gap_Hours=getCol('gapHours');
Tout.Max_Level_Row=iMaxL;
if haveRaw, Tout.Max_Raw_Level_Row=iMaxR; end
Tout.Max_dLdT_Row=iMaxDR; Tout.Min_dLdT_Row=iMinDR; Tout.Max_XCorr_Row=iMaxXC;
end

function G=detectArea(CD,opts,threshNeg,stsi)
rate=CD.rate; n=CD.n;
if numel(rate)~=n || ~isfinite(threshNeg) || threshNeg>=0
    error('Area detection requires an area rate column and a negative threshold.');
end
if ~isfinite(stsi) || stsi<=0, error('STSI must be positive and expressed in the same units as dT.'); end
dV      = CD.deltaVal;
dT      = CD.deltaT;
dE      = CD.dErr;    % rate error  (dA/dT_Error) — C0b/C0c tiers
dAE     = CD.dAErr;   % area error  (dA_Error)     — criterion 1

haveDA = ~isempty(dV) && numel(dV)==n;
haveDT = ~isempty(dT) && numel(dT)==n;
haveAr = ~isempty(CD.areaLevel) && numel(CD.areaLevel)==n;
haveDE  = ~isempty(dE)  && numel(dE)==n;    % rate error available
haveDAE = ~isempty(dAE) && numel(dAE)==n;   % area error available
useDEthresh=opts.useDEthreshA;
if ~haveDA || ~haveDAE || ~haveDT
    error('Classification requires dA, dA_Error and dT. The exceedance preview remains available.');
end
if useDEthresh && (~haveDE || ~any(isfinite(dE) & dE>=0))
    error('Rate tiers require a valid nonnegative dA/dT_Error column.');
end
[idVec,dtVec]=idDateVectors(CD);
[negIdx,~,problem]=areaCandidates(CD,opts,threshNeg);
if ~isempty(problem), error('%s',problem); end
nC=numel(negIdx);
G = struct('idx',{},'idVal',{},'dtVal',{},'rate',{},'dA',{}, ...
           'dT',{},'dE',{},'dAE',{},'area',{},'passC0b',{},'passC0c',{}, ...
           'passC1',{},'passC2',{},'isGLOF',{},'isPotential',{},'class',{});

for c = 1:nC
    ii = negIdx(c);
    % Explicit guards prevent indexing into missing columns.
    if haveDA,  dAi = dV(ii);  else, dAi = NaN; end
    if haveDT,  dTi = dT(ii);  else, dTi = NaN; end
    if haveDE,  dEi = dE(ii);  else, dEi = NaN; end   % rate error
    if haveDAE, dAEi = dAE(ii); else, dAEi = NaN; end % area error
    if haveAr, arr = CD.areaLevel(ii); else, arr = NaN; end
    ri = rate(ii);
    % C0b / C0c: rate-error-adjusted threshold tiers (only when box on).
    %   C0b: rate < threshNeg − dA/dT_Error                       (GLOF zone)
    %   C0c: threshNeg − err ≤ rate < threshNeg − err/2           (potential)
    if useDEthresh
        passC0b = isfinite(dEi) && dEi>=0 && ri <  (threshNeg - dEi);
        passC0c = isfinite(dEi) && dEi>=0 && ri >= (threshNeg - dEi) ...
                                && ri <  (threshNeg - dEi/2);
    else
        passC0b = true;    % gate disabled → all declustered exceedances qualify
        passC0c = false;   % no potential tier without the rate-error option
    end
    % Criterion 1: |dA| > dA_Error(i)  (area difference vs area error)
    passC1 = haveDA && haveDAE && isfinite(dAi) && isfinite(dAEi) && dAEi>=0 && abs(dAi) > dAEi;
    % Criterion 2: dT < STSI
    passC2 = haveDT && isfinite(dTi) && dTi>0 && dTi < stsi;
    g = numel(G)+1;
    G(g).idx    = ii;

    G(g).idVal  = idVec(ii);
    G(g).dtVal = dtVec(ii);
    G(g).rate   = ri;
    G(g).dA     = dAi;
    G(g).dT     = dTi;
    G(g).dE     = dEi;    % rate error
    G(g).dAE    = dAEi;   % area error
    G(g).area   = arr;
    G(g).passC0b= passC0b;
    G(g).passC0c= passC0c;
    G(g).passC1 = passC1;
    G(g).passC2 = passC2;
    % High-confidence GLOF: C0b & C1 & C2.  Potential GLOF: C0c & C1 & C2.
    G(g).isGLOF      = passC0b && passC1 && passC2;
    G(g).isPotential = passC0c && passC1 && passC2 && ~G(g).isGLOF;
    if     G(g).isGLOF,      G(g).class = 'GLOF';
    elseif G(g).isPotential, G(g).class = 'potential';
    else,                    G(g).class = '';
    end
end
end

function Tout=areaTable(G,useDEthresh)
nG=numel(G);
getC = @(fld) cellfun(@localScalar, {G.(fld)}).';
b01  = @(fld) double(cellfun(@(v) logical(v), {G.(fld)}).');  % logical→1/0
num   = (1:nG).';
idV   = localXColumn({G.idVal});    % ID (numeric or NaN)
dtV   = vertcat(G.dtVal); dtV.Format='yyyy-MM-dd HH:mm:ss';    % Datetime (datetime or NaT)
rt    = getC('rate');
dAv   = getC('dA');
dAEv  = getC('dAE');    % area error (dA_Error) — C1
dEv   = getC('dE');     % rate error (dA/dT_Error) — C0b/C0c
dTv   = getC('dT');
arv   = getC('area');
C0    = ones(nG,1);                 % every listed row is a decl. exceedance
% C0b/C0c only meaningful when the dE-threshold option is on; else NaN
if useDEthresh
    C0b = b01('passC0b');
    C0c = b01('passC0c');
else
    C0b = nan(nG,1);
    C0c = nan(nG,1);
end
C1    = b01('passC1');
C2    = b01('passC2');
GLOF  = b01('isGLOF');
Poten = b01('isPotential');
% Class label per event: GLOF / potential / (blank)
Class = strings(nG,1);
for kk = 1:nG
    if     G(kk).isGLOF,      Class(kk) = "GLOF";
    elseif G(kk).isPotential, Class(kk) = "potential";
    else,                     Class(kk) = "";
    end
end
Tout = table(num,idV,dtV,arv,rt,dAv,dAEv,dEv,dTv,C0,C0b,C0c,C1,C2,GLOF,Poten,Class, ...
    'VariableNames',{'num','ID','Datetime','Area','dAdT','dA','dA_Error','dAdT_Error','dT', ...
    'C0','C0b','C0c','C1','C2','GLOF','Potential','Class'});
Tout.Source_Row=getC('idx');
end

function txt=optionalNumber(v,row,fmt)
txt='–';
if ~isempty(v) && row>=1 && row<=numel(v) && isfinite(v(row))
    txt=sprintf(fmt,v(row));
end
end

function saveResults(T,filename,source)
if nargin>2 && strcmpi(string(filename),string(source))
    error('The input workbook cannot serve as the output file.');
end
[~,~,ext]=fileparts(filename);
if strcmpi(ext,'.xlsx')
    writetable(T,filename,'Sheet',1,'WriteMode','overwritesheet');
elseif strcmpi(ext,'.csv')
    writetable(T,filename,'Encoding','UTF-8');
else
    error('Supported table formats are .xlsx and .csv.');
end
end


function s=gpSurvival(y,xi,beta)
if abs(xi)<eps, s=exp(-y./beta); return; end
s=zeros(size(y)); valid=1+xi.*y./beta>0;
s(valid)=exp(-log1p(xi.*y(valid)./beta)./xi);
end
%% =======================================================================
%% AUTO RANGE
function opts = autoRange(opts, x)
w=[opts.wBIC opts.wAD opts.wMRL opts.wXi];
ints=[opts.minExceed opts.xiStabilityWindowK opts.bootstrapN];
if any(~isfinite([ints w opts.uMin opts.uMax opts.uStep opts.gapSamples opts.alphaGOF opts.xiStabilityTolAbs])) || ...
        any(ints~=fix(ints)) || any(ints<[2 2 1]) || any(w<0) || sum(w)<=0 || ...
        opts.alphaGOF<=0 || opts.alphaGOF>=1 || min([opts.uMin opts.uMax opts.uStep opts.xiStabilityTolAbs])<0
    error('A POT count, weight, grid value, tolerance or significance level is invalid.');
end
% Zero grid settings request automatic values. Negative mode uses magnitudes.
switch lower(opts.tailMode)
    case 'abs';   ax = abs(x);
    case 'negative'; ax = abs(x(x < 0));   % magnitudes of negative values only
    otherwise;    ax = x(x > 0);
end
ax = ax(isfinite(ax) & ax > 0);
if isempty(ax)
    error('The selected rate column has no finite values in this tail.');
end
if opts.uMin  == 0, opts.uMin  = prctile(ax, 72); end
if opts.uMax  == 0, opts.uMax  = prctile(ax, 97); end
if opts.uStep == 0
    opts.uStep = max((opts.uMax - opts.uMin) / 45, 1e-6);
end
if opts.uMin>=opts.uMax || opts.uStep<=0 || (opts.uMax-opts.uMin)/opts.uStep>1e5
    error('The threshold grid must increase and contain at most 100001 points.');
end
end

%% =======================================================================
%% CORE POT COMPUTATION
function R = pot_compute(x, opts)
x  = x(:);
sourceRows=find(isfinite(x));
x  = x(isfinite(x));
n  = numel(x);

uVec = opts.uMin : opts.uStep : opts.uMax;
mU   = numel(uVec);
if mU < 4, error('The grid defined by uMin, uMax and uStep requires at least four thresholds.'); end

% Pre-allocate
xiHat    = NaN(mU,1);
betaHat  = NaN(mU,1);
logL     = NaN(mU,1);
AIC      = NaN(mU,1);
BIC      = NaN(mU,1);
nExcRaw  = NaN(mU,1);
nExc     = NaN(mU,1);
mrlMean  = NaN(mU,1);
mrlSE    = NaN(mU,1);
adStat   = NaN(mU,1);
adP      = NaN(mU,1);
fitNotice = strings(mU,1);

PDF_FLOOR = realmin;

for i = 1:mU
    u = uVec(i);
    switch lower(opts.tailMode)
        case 'positive'; idx = x > u;                    y = x(idx) - u;
        case 'abs';      ax = abs(x);  idx = ax > u;     y = ax(idx) - u;
        case 'negative'; ax = -x;      idx = ax > u;     y = ax(idx) - u;
        otherwise;    error('Unknown tailMode.');
    end
    nExcRaw(i) = numel(y);
    if nExcRaw(i) < opts.minExceed, continue; end

    if opts.doDecluster && opts.gapSamples > 0
        y = decluster_max(y, sourceRows(idx), opts.gapSamples);
    end
    nExc(i) = numel(y);
    if nExc(i) < opts.minExceed, continue; end

    mrlMean(i) = mean(y);
    mrlSE(i)   = std(y) / sqrt(nExc(i));

    try
        [phat,notice] = fitWithNotice(y);
        fitNotice(i) = notice;
        xiHat(i)   = phat(1);
        betaHat(i) = phat(2);

        ll = sum(log(max(gppdf(y, xiHat(i), betaHat(i)), PDF_FLOOR)));
        logL(i)   = ll;
        AIC(i)    = 4 - 2*ll;
        BIC(i)    = 2*log(nExc(i)) - 2*ll;

        F = gpcdf(y, xiHat(i), betaHat(i));
        adStat(i) = ad_statistic(F);

        if opts.doADBootstrap
            adP(i) = ad_bootstrap_pvalue(y, xiHat(i), betaHat(i), opts.bootstrapN);
        else
            % Asymptotic approximation (Stephens, 1986) without bootstrapping
            adP(i) = ad_asymptotic_p(adStat(i));
        end
    catch
        continue;
    end
end

ok = isfinite(xiHat) & isfinite(betaHat) & isfinite(BIC) & (nExc >= opts.minExceed);
ok = ok(:);   % ensure column

if ~any(ok)
    error(['No threshold produced a valid GPD fit. ' ...
           'Possible causes include insufficient exceedances, ' ...
           'an unsuitable grid or a rate column with too few valid values.']);
end
okIdx = find(ok);

% Force all arrays to column before passing to helpers
xiHat   = xiHat(:);   betaHat = betaHat(:);
logL    = logL(:);    AIC     = AIC(:);    BIC = BIC(:);
nExcRaw = nExcRaw(:); nExc    = nExc(:);
mrlMean = mrlMean(:); mrlSE   = mrlSE(:);
adStat  = adStat(:);  adP     = adP(:);

% MRL linearity R² for each candidate threshold
mrlLinearity = compute_mrl_linearity(uVec, mrlMean, ok);

% Larger composite scores have priority among eligible thresholds.
composite = compute_composite_score(BIC, adP, mrlLinearity, xiHat, ok, ...
    opts.wBIC, opts.wAD, opts.wMRL, opts.wXi, opts.xiStabilityWindowK);

% Best by composite score
[~,tmp] = max(composite(okIdx));
iBestComposite = okIdx(tmp);

% Best by BIC alone (fallback reference)
[~,tmp2] = min(BIC(okIdx));
iBestBIC = okIdx(tmp2);

% Strict EVT selection (xi-stability first, then composite)
iBest_strict = NaN;
reason_strict = "Strict EVT: not evaluated.";
if opts.strictEVT
    iXiStable = find_xi_stable_u(uVec, xiHat, ok, ...
        opts.xiStabilityWindowK, opts.xiStabilityTolAbs);
    if ~isnan(iXiStable)
        % The first stable window sets the lower bound for eligible candidates.
        cand = okIdx(okIdx >= iXiStable);
        if ~isempty(cand)
            [~,ci] = max(composite(cand));
            iBest_strict = cand(ci);
            reason_strict = sprintf('Strict EVT: xi-stable (window=%d, tol=%.3g) + max composite score', ...
                opts.xiStabilityWindowK, opts.xiStabilityTolAbs);
        else
            iBest_strict = iXiStable;
            reason_strict = sprintf('Strict EVT: xi-stable at u=%.4g (no composite refinement)', uVec(iXiStable));
        end
    else
        reason_strict = "Strict EVT: no stable xi window found. Alternative criteria apply.";
    end
end

% Loose stability (xi+beta, 5-point window)
iStable_loose = find_stable_u(uVec, xiHat, betaHat, ok, 5, 0.15);

% Final selection hierarchy
if opts.strictEVT && isfinite(iBest_strict)
    iBest = iBest_strict;
    selectionReason = char(reason_strict);
elseif ~isnan(iStable_loose)
    iBest = iStable_loose;
    selectionReason = "Loose parameter stability (xi+beta, 5-pt window)";
else
    iBest = iBestComposite;
    selectionReason = "Max composite score (BIC+AD+MRL-linearity+xi-stability)";
end

uBest = uVec(iBest);

% Rebuild the selected excess sample for plotting. Reuse its scanned fit.
switch lower(opts.tailMode)
    case 'positive'; idxBest = x > uBest;              yBest = x(idxBest) - uBest;
    case 'abs';      ax=abs(x); idxBest = ax > uBest;  yBest = ax(idxBest) - uBest;
    case 'negative'; ax=-x;     idxBest = ax > uBest;  yBest = ax(idxBest) - uBest;
end
if opts.doDecluster && opts.gapSamples > 0
    yBest = decluster_max(yBest, sourceRows(idxBest), opts.gapSamples);
end
bestFit = struct('xi', xiHat(iBest), 'beta', betaHat(iBest));

switch lower(opts.tailMode)
    case 'positive'; pEx = mean(x > uBest);
    case 'abs';      pEx = mean(abs(x) > uBest);
    case 'negative'; pEx = mean(x < -uBest);
end

R = struct();
R.opts            = opts;
R.uVec            = uVec(:);
R.ok              = ok(:);
R.fitNotice       = fitNotice;
R.xi              = xiHat;
R.beta            = betaHat;
R.logL            = logL;
R.AIC             = AIC;
R.BIC             = BIC;
R.nExcRaw         = nExcRaw;
R.nExc            = nExc;
R.mrlMean         = mrlMean;
R.mrlSE           = mrlSE;
R.adStat          = adStat;
R.adP             = adP;
R.mrlLinearity    = mrlLinearity;
R.composite       = composite;
R.iBest           = iBest;
R.uBest           = uBest;
R.iBestBIC        = iBestBIC;
R.iBestComposite  = iBestComposite;
R.iLoose          = iStable_loose;
R.iStrict         = iBest_strict;
R.selectionReason = selectionReason;
R.reasonStrict    = char(reason_strict);
R.bestFit         = bestFit;
R.yBest           = yBest;
R.pExceed_uBest   = pEx;
R.n               = numel(x);
end

%% =======================================================================
function [p,notice]=fitWithNotice(y)
% Keep MATLAB warnings enabled. Isolate the most recent one from this fit.
[oldText,oldID]=lastwarn('','');
restore=onCleanup(@()lastwarn(oldText,oldID));
p=gpfit(y);
[msg,id]=lastwarn;
notice="";
if ~isempty(msg)
    notice=string(strtrim(regexprep(msg,'\s+',' ')));
    if ~isempty(id), notice=string(id)+" | "+notice; end
end
end

function L=appendFitNotices(L,R,details)
warned=find(strlength(R.fitNotice)>0);
if isempty(warned), return; end
if strlength(R.fitNotice(R.iBest))>0
    L{end+1}=sprintf('WARNING at selected u* = %.8g. %s',R.uBest,char(R.fitNotice(R.iBest)));
else
    L{end+1}=sprintf('No gpfit warning at selected u* = %.8g. Other thresholds raised warnings.',R.uBest);
end
L{end+1}=sprintf('gpfit warnings at %d grid points. Selection rules are unchanged.',numel(warned));
if details
    for j=warned(:)'
        L{end+1}=sprintf('  u = %.10g, n = %d, xi = %.6g. %s', ...
            R.uVec(j),R.nExc(j),R.xi(j),char(R.fitNotice(j)));
    end
end
end

%% MRL LINEARITY  (R² of linear fit to MRL vs u, for thresholds >= u_i)
function mrlR2 = compute_mrl_linearity(uVec, mrlMean, ok)
% Force everything to column vectors.
uVec    = uVec(:);
mrlMean = mrlMean(:);
ok      = logical(ok(:));

mU    = numel(uVec);
mrlR2 = NaN(mU,1);
for i = 1:mU
    if ~ok(i), continue; end
    win = (i:mU)';          % column of indices
    win = win(ok(win));     % keep only valid indices (result is column)
    if numel(win) < 3
        mrlR2(i) = 0;
        continue;
    end
    u_v = uVec(win);        % column
    m_v = mrlMean(win);     % column
    fin = isfinite(m_v);
    if sum(fin) < 3
        mrlR2(i) = 0;
        continue;
    end
    u_v = u_v(fin);
    m_v = m_v(fin);
    % Linear fit by normal equations
    A      = [ones(numel(u_v),1), u_v];
    coeffs = A \ m_v;
    m_fit  = A * coeffs;
    ss_res = sum((m_v - m_fit).^2);
    ss_tot = sum((m_v - mean(m_v)).^2);
    if ss_tot < 1e-15
        mrlR2(i) = 1;
    else
        mrlR2(i) = max(0, 1 - ss_res / ss_tot);
    end
end
end

%% =======================================================================
%% COMPOSITE SCORE  (higher = better threshold)
function score = compute_composite_score(BIC, adP, mrlR2, xiHat, ok, wBIC, wAD, wMRL, wXi, kWin)
% Force all inputs to column vectors to avoid any row/column mismatch.
BIC   = BIC(:);
adP   = adP(:);
mrlR2 = mrlR2(:);
xiHat = xiHat(:);
ok    = logical(ok(:));

mU    = numel(BIC);
score = NaN(mU,1);
okIdx = find(ok);
if isempty(okIdx), return; end

% Normalize BIC: invert and scale to [0,1] (lower BIC = better = score 1)
bicOk = BIC(okIdx);
bicRange = max(bicOk) - min(bicOk);
if bicRange < 1e-12, bicRange = 1e-12; end
bicN = (max(bicOk) - BIC) / bicRange;
bicN = bicN(:);
bicN(~ok) = 0;
bicN = max(min(bicN, 1), 0);

% AD p-value: already in [0,1]; NaN -> 0
adPN = adP(:);
adPN(~isfinite(adPN)) = 0;
adPN(~ok) = 0;

% MRL linearity: already in [0,1]; NaN -> 0
mrlN = mrlR2(:);
mrlN(~isfinite(mrlN)) = 0;
mrlN(~ok) = 0;

% xi stability: local std over kWin window, normalised (lower std = better)
xiStd = NaN(mU,1);
for i = 1:mU
    if ~ok(i), continue; end
    iEnd = min(i + kWin - 1, mU);
    win  = (i:iEnd)';           % column index
    win  = win(ok(win));        % keep only valid
    if numel(win) < 2
        xiStd(i) = Inf;
    else
        xiStd(i) = std(xiHat(win));
    end
end
xiFinite = ok & isfinite(xiStd);
if ~any(xiFinite)
    xiN = zeros(mU,1);
else
    xiStdOk = xiStd(xiFinite);
    xiRange  = max(xiStdOk) - min(xiStdOk);
    if xiRange < 1e-12, xiRange = 1e-12; end
    xiN = (max(xiStdOk) - xiStd) / xiRange;
    xiN = xiN(:);
    xiN(~xiFinite) = 0;
    xiN = max(min(xiN, 1), 0);
end

% All components are mU-by-1 column vectors.
w_tot = wBIC + wAD + wMRL + wXi;
if w_tot < 1e-10, w_tot = 1; end
score = (wBIC*bicN + wAD*adPN + wMRL*mrlN + wXi*xiN) / w_tot;
score(~ok) = NaN;
end

%% =======================================================================
%% BODY DISTRIBUTION FITTING
function BF = fit_body_distributions(x, tailMode, uBest)
% The body fits provide density, cumulative distribution and quantile functions.
%
% Signed modes (positive / negative):
%   Normal, Logistic, tLocationScale, Laplace, Cauchy,
%   SkewedT (Azzalini), TruncatedT (two-sided)
%
% Abs mode (positive-only data):
%   Weibull, Gamma, Lognormal, Exponential, HalfNormal, Rayleigh

PDF_FLOOR = realmin;
mleOpts   = statset('MaxIter',3000,'MaxFunEvals',3000,'TolFun',1e-9,'TolX',1e-9);

% ─────────────────────────────────────────────────────────────────────
% Optional truncated t distribution for signed body fits.
INCLUDE_TRUNCATED_T = false;
% ─────────────────────────────────────────────────────────────────────

signedDists = {'Normal','Logistic','tLocationScale','Laplace','Cauchy','SkewedT'};
if INCLUDE_TRUNCATED_T
    signedDists{end+1} = 'TruncatedT';
end

switch lower(tailMode)
    case 'abs'
        xBody = abs(x(:));
        xBody = xBody(isfinite(xBody) & xBody <= uBest & xBody > 0);
        distNames = {'Weibull','Gamma','Lognormal','Exponential','HalfNormal','Rayleigh'};
    case 'negative'
        xBody = x(:);
        xBody = xBody(isfinite(xBody) & xBody >= -uBest);
        distNames = signedDists;
    otherwise  % 'positive' or legacy 'right'
        xBody = x(:);
        xBody = xBody(isfinite(xBody) & xBody <= uBest);
        distNames = signedDists;
end

if numel(xBody) < 20, BF = []; return; end

n  = numel(xBody);
nD = numel(distNames);

BF            = struct();
BF.distNames  = distNames;
BF.params     = cell(nD,1);
BF.pdfFuncs   = cell(nD,1);    % PDF(x)  function handles
BF.cdfFuncs   = cell(nD,1);    % CDF(x)  function handles
BF.quantFuncs = cell(nD,1);    % ICDF(p) function handles (for Q-Q)
BF.AIC        = NaN(nD,1);
BF.BIC        = NaN(nD,1);
BF.logL       = NaN(nD,1);
BF.kParams    = NaN(nD,1);
BF.xBody      = xBody;
BF.uBest      = uBest;
BF.tailMode   = tailMode;
BF.pdfUStar   = NaN;   % set later by compute_pdf_ustar via onRun

% Azzalini skewed-t PDF (shared)
skew_t_fn = @(x,m,s,nu,a) (2./s) .* tpdf((x-m)./s, nu) .* tcdf(a.*(x-m)./s, nu);

for d = 1:nD
    dname = distNames{d};
    try
    switch dname

        case 'HalfNormal'
            sigma = sqrt(mean(xBody.^2));
            ll    = sum(log(2*normpdf(xBody,0,sigma)));
            BF.params{d}     = struct('sigma',sigma);
            BF.pdfFuncs{d}   = @(x) 2*normpdf(x,0,sigma);
            BF.cdfFuncs{d}   = @(x) 2*normcdf(x,0,sigma)-1;
            BF.quantFuncs{d} = @(p) norminv((p+1)/2,0,sigma);
            k = 1;

        case 'Rayleigh'
            sigma = sqrt(mean(xBody.^2)/2);
            ll    = sum(log(raylpdf(xBody,sigma)));
            BF.params{d}     = struct('sigma',sigma);
            BF.pdfFuncs{d}   = @(x) raylpdf(x,sigma);
            BF.cdfFuncs{d}   = @(x) raylcdf(x,sigma);
            BF.quantFuncs{d} = @(p) sqrt(-2*sigma^2.*log(1-p));
            k = 1;

        case 'Laplace'
            mu_l = median(xBody);
            b_l  = max(mean(abs(xBody-mu_l)), eps);
            ll   = sum(-log(2*b_l) - abs(xBody-mu_l)/b_l);
            BF.params{d}     = struct('mu',mu_l,'b',b_l);
            BF.pdfFuncs{d}   = @(x) (1/(2*b_l))*exp(-abs(x-mu_l)/b_l);
            BF.cdfFuncs{d}   = @(x) 0.5 + 0.5*sign(x-mu_l).*(1-exp(-abs(x-mu_l)/b_l));
            BF.quantFuncs{d} = @(p) mu_l - b_l.*sign(p-0.5).*log(1-2*abs(p-0.5));
            k = 2;

        case 'Cauchy'
            cmle = mle(xBody, ...
                'pdf', @(x,m,s) max(pdf('tLocationScale',x,m,s,1), PDF_FLOOR), ...
                'start', [median(xBody), max(iqr(xBody)/2, eps)], ...
                'lowerbound', [-inf, 1e-12], 'upperbound', [inf, inf], ...
                'options', mleOpts);
            mu_c = cmle(1); sig_c = cmle(2);
            pd_c = makedist('tLocationScale','mu',mu_c,'sigma',sig_c,'nu',1);
            ll   = sum(log(max(pdf(pd_c,xBody), PDF_FLOOR)));
            BF.params{d}     = pd_c;
            BF.pdfFuncs{d}   = @(x) pdf(pd_c,x);
            BF.cdfFuncs{d}   = @(x) cdf(pd_c,x);
            BF.quantFuncs{d} = @(p) icdf(pd_c,p);
            k = 2;

        case 'SkewedT'
            try
                pd_t0 = fitdist(xBody,'tLocationScale');
                sp = [pd_t0.ParameterValues(1), max(pd_t0.ParameterValues(2),eps), ...
                      max(pd_t0.ParameterValues(3),5), 0];
            catch
                sp = [median(xBody), max(std(xBody),eps), 10, 0];
            end
            sk = mle(xBody, ...
                'pdf', @(x,m,s,nu,a) max(skew_t_fn(x,m,s,nu,a), PDF_FLOOR), ...
                'start', sp, ...
                'lowerbound', [-inf, 1e-12, 2.01, -inf], ...
                'upperbound', [ inf, inf, 200, inf], ...
                'options', mleOpts);
            mu_sk=sk(1); sig_sk=sk(2); nu_sk=sk(3); a_sk=sk(4);
            ll = sum(log(max(skew_t_fn(xBody,mu_sk,sig_sk,nu_sk,a_sk), PDF_FLOOR)));
            xw = linspace(min(xBody)-5*std(xBody), max(xBody)+5*std(xBody), 3000);
            pg = max(skew_t_fn(xw,mu_sk,sig_sk,nu_sk,a_sk), 0);
            cg = cumtrapz(xw, pg);
            if cg(end) > 0, cg = cg/cg(end); end
            BF.params{d}     = struct('mu',mu_sk,'sigma',sig_sk,'nu',nu_sk,'a',a_sk);
            BF.pdfFuncs{d}   = @(x) max(skew_t_fn(x,mu_sk,sig_sk,nu_sk,a_sk), 0);
            BF.cdfFuncs{d}   = @(x) interp1(xw, cg, x, 'linear', 'extrap');
            [uq,iq]=unique(max(cg,0));
            BF.quantFuncs{d} = @(p) interp1(uq, xw(iq), p, 'linear', NaN);
            k = 4;

        case 'TruncatedT'
            pd_t  = fitdist(xBody,'tLocationScale');
            L_tr  = min(xBody); U_tr = max(xBody);
            F_L   = cdf(pd_t,L_tr); F_U = cdf(pd_t,U_tr);
            mass  = max(F_U-F_L, eps);
            pdf_tr  = @(x) (x>=L_tr & x<=U_tr) .* pdf(pd_t,x) ./ mass;
            cdf_tr  = @(x) max(0, min(1, (cdf(pd_t,x)-F_L) ./ mass));
            ll = sum(log(max(pdf_tr(xBody), PDF_FLOOR)));
            BF.params{d}     = struct('mu',pd_t.mu,'sigma',pd_t.sigma,'nu',pd_t.nu, ...
                                      'L',L_tr,'U',U_tr,'mass',mass);
            BF.pdfFuncs{d}   = pdf_tr;
            BF.cdfFuncs{d}   = cdf_tr;
            BF.quantFuncs{d} = @(p) icdf(pd_t, p*mass + F_L);
            k = 3;

        otherwise  % Normal, Logistic, tLocationScale, Weibull, Gamma, Lognormal, Exponential
            pd = fitdist(xBody, dname);
            ll = sum(log(max(pdf(pd,xBody), PDF_FLOOR)));
            BF.params{d}     = pd;
            BF.pdfFuncs{d}   = @(x) pdf(pd,x);
            BF.cdfFuncs{d}   = @(x) cdf(pd,x);
            BF.quantFuncs{d} = @(p) icdf(pd,p);
            k = numel(pd.ParameterValues);
    end
    BF.logL(d)    = ll;
    BF.kParams(d) = k;
    BF.AIC(d)     = 2*k - 2*ll;
    BF.BIC(d)     = k*log(n) - 2*ll;
    catch
    end
end

bicFS = BF.BIC; bicFS(~isfinite(bicFS)) = Inf;
[~, ord] = sort(bicFS,'ascend');
if ~any(isfinite(bicFS)), BF=[]; return; end
BF.rankOrder = ord;
BF.bestIdx   = ord(1);
BF.bestName  = distNames{ord(1)};
end

%% =======================================================================
%% PDF-u* : data-driven threshold where the best body PDF departs from data
function pdfU = compute_pdf_ustar(x, tailMode, uBest, BF)
% PDF-u* marks a sustained difference between empirical and fitted densities.
%   1. The analysis uses body magnitudes r = |x|.
%   2. Quantile bins contain similar numbers of observations.
%      A density estimate requires at least 20 observations per bin.
%   3. Empirical density d_emp per bin = count / (N * binWidth).
%      Model density  d_mod per bin = (F_model over bin) / binWidth,
%      with the model CDF renormalised onto the truncated body support.
%   4. Log-density ratio  L = log(d_emp / d_mod). A good fit keeps L flat.
%   5. Baseline L0 = median(L) over the inner 50% of the body.
%   6. PDF-u* = centre of the first bin (beyond the inner 50%) where
%      |L - L0| exceeds a threshold for a sustained run of bins. The
%      threshold is max(effLog, kZ/sqrt(count)) where:
%         effLog = 0.55  (~1.7x density ratio: a practically meaningful gap)
%         kZ     = 3.5   (Poisson sampling guard for sparse bins)
%   7. If no sustained practical departure occurs, PDF-u* = u* (fall back).

pdfU = NaN;
if isempty(BF) || ~isfinite(uBest), return; end

% --- 1. body data selection (mirror fit_body_distributions) ---
switch lower(tailMode)
    case 'abs'
        r = abs(x(:));
        r = r(isfinite(r) & r <= uBest & r > 0);
    case 'negative'
        xb = x(:);
        xb = xb(isfinite(xb) & xb >= -uBest);
        r  = abs(xb);
    otherwise  % positive
        xb = x(:);
        xb = xb(isfinite(xb) & xb <= uBest);
        r  = abs(xb);
end
r = sort(r(r > 0));
nB = numel(r);
if nB < 30, pdfU = uBest; return; end

cdfFun = BF.cdfFuncs{BF.bestIdx};
if isempty(cdfFun), pdfU = uBest; return; end

% --- 2. equal-count (quantile) bin edges ---
nbin  = max(12, min(40, round(nB/250)));
qe    = quantile(r, linspace(0,1,nbin+1));
edges = unique(qe(:)');
if numel(edges) < 6, pdfU = uBest; return; end
ctr = 0.5*(edges(1:end-1) + edges(2:end));
bw  = diff(edges);
cnt = histcounts(r, edges);
dEmp = cnt ./ (nB * bw);

% --- 3. model density per bin (renormalised onto body support) ---
% The model CDF is evaluated at bin edges on the support of the body.
switch lower(tailMode)
    case 'negative'
        % body is on the negative side; magnitude r maps to signed -r
        Cu = cdfFun(-edges);             % CDF at signed edges (decreasing)
        % cumulative mass below magnitude e is 1 - cdf(-e), restricted to body
        Fhi = 1 - cdfFun(-edges(2:end));
        Flo = 1 - cdfFun(-edges(1:end-1));
        Pm  = Fhi - Flo;
        F0  = 1 - cdfFun(0);
        Fu  = 1 - cdfFun(-uBest);
    otherwise  % 'abs' or 'positive'
        Pm  = cdfFun(edges(2:end)) - cdfFun(edges(1:end-1));
        F0  = cdfFun(0);
        Fu  = cdfFun(uBest);
end
den = (Fu - F0);
if ~isfinite(den) || den <= 0, pdfU = uBest; return; end
Pm   = Pm(:)' / den;
dMod = Pm ./ bw;

% --- 4. log-density ratio with validity mask ---
valid = (cnt >= 20) & (dMod > 0) & (dEmp > 0);
if nnz(valid) < 4, pdfU = uBest; return; end
L      = nan(1, numel(ctr));
sigBin = nan(1, numel(ctr));
L(valid)      = log(dEmp(valid) ./ dMod(valid));
sigBin(valid) = 1 ./ sqrt(cnt(valid));   % ~ sd of log-density from Poisson

% --- 5. baseline over inner 50% ---
innerMask = (ctr <= prctile(r,50)) & valid;
if nnz(innerMask) < 2, innerMask = valid; end
L0 = median(L(innerMask));

% --- 6. first sustained, practically-large departure ---
effLog    = 0.55;     % ln(1.7): a practically meaningful density gap
kZ        = 3.5;      % Poisson guard for sparse bins
runNeeded = 3;        % sustained run of bins
startBin  = find(ctr > prctile(r,50), 1, 'first');
if isempty(startBin), pdfU = uBest; return; end

runLen   = 0;
hitBin   = NaN;
for i = startBin:numel(ctr)
    if valid(i)
        thr = max(effLog, kZ * sigBin(i));
        if abs(L(i) - L0) > thr
            runLen = runLen + 1;
            if runLen >= runNeeded
                hitBin = i - runNeeded + 1;
                break;
            end
        else
            runLen = 0;
        end
    else
        runLen = 0;
    end
end

% --- 7. result ---
if isnan(hitBin)
    pdfU = uBest;        % no sustained practical departure within the body
else
    pdfU = ctr(hitBin);  % magnitude at onset of sustained departure
end
end

%% =======================================================================
%% PLOTTING
function plotAll(R, x, bodyFits, opts, AX, history)
% Diagnostic plots with previous fits from the same series
if nargin < 6, history = {}; end

% Grey palette: oldest entry = lightest, most recent = darkest grey
MAX_HIST  = 5;
nH        = min(numel(history), MAX_HIST);
grayBase  = 0.88;   % lightest grey (oldest)
grayStep  = 0.08;   % step darker per entry toward present
uVec  = R.uVec;
ok    = R.ok;
uBest = R.uBest;
xi    = R.bestFit.xi;
beta  = R.bestFit.beta;
yBest = R.yBest;

axMRL      = AX.MRL;
axStab     = AX.Stab;
axAICBIC   = AX.IC;
axAD       = AX.GOF;
axQQ       = AX.QQ;
axSurv     = AX.Surv;
axTailHist = AX.TailHist;
axFinal    = AX.Final;

for currentAxes={axMRL,axStab,axAD}
    dual=currentAxes{1};
    yyaxis(dual,'right'); cla(dual);
    yyaxis(dual,'left'); cla(dual);
end
cla(axAICBIC);
cla(axQQ);  cla(axSurv); cla(axTailHist); cla(axFinal);

% ---- Tab 2: MRL ----
cla(axMRL); hold(axMRL,'on');
% Ghost curves (previous runs), oldest first = index nH down to 1
for hi = nH:-1:1
    H  = history{hi};
    gc = grayBase - (nH - hi) * grayStep;
    gC = [gc gc gc];
    if any(H.ok)
        plot(axMRL, H.uVec(H.ok), H.mrlMean(H.ok), '-', ...
            'Color',gC,'LineWidth',0.9,'HandleVisibility','off');
        xline(axMRL, H.uBest, ':','Color',gC,'LineWidth',0.9,'HandleVisibility','off');
    end
end
hold(axMRL,'on');
errorbar(axMRL, uVec(ok), R.mrlMean(ok), R.mrlSE(ok), 'ko', ...
    'MarkerSize',4,'CapSize',3,'LineWidth',0.8,'DisplayName','MRL ±SE');
% Overlay MRL linearity in faint colour
yyaxis(axMRL,'right');
plot(axMRL, uVec(ok), R.mrlLinearity(ok), 'm.-','MarkerSize',8,'DisplayName','MRL R²');
ylabel(axMRL,'MRL linearity R²');
axMRL.YColor = [0.80 0.10 0.80];   % magenta to match the plotted line
yyaxis(axMRL,'left');
xline(axMRL, uBest, 'b--', sprintf('uBest=%.4g',uBest),'HandleVisibility','off', 'LabelVerticalAlignment','top');
ylabel(axMRL,'Mean excess  E[X − u | X > u]');
xlabel(axMRL,'Threshold u');
legend(axMRL,'Location','best');
title(axMRL,'Mean residual life and linearity'); grid(axMRL,'on');
hold(axMRL,'off');

% ---- Tab 2: stability ----
cla(axStab); hold(axStab,'on');
for hi = nH:-1:1
    H  = history{hi};
    gc = grayBase - (nH - hi) * grayStep;
    gC = [gc gc gc];
    if any(H.ok)
        plot(axStab, H.uVec, H.nExcRaw, '-','Color',gC,'LineWidth',0.8,'HandleVisibility','off');
yyaxis(axStab,'right');
plot(axStab, H.uVec(H.ok), H.xi(H.ok),   '-.','Color',gC,'LineWidth',0.8,'HandleVisibility','off');
plot(axStab, H.uVec(H.ok), H.beta(H.ok),  ':','Color',gC,'LineWidth',0.8,'HandleVisibility','off');
yyaxis(axStab,'left');
    end
end
hold(axStab,'on');
plot(axStab, uVec, R.nExcRaw, 'k-','DisplayName','raw count');
hold(axStab,'on');
plot(axStab, uVec, R.nExc, 'r-','DisplayName','declustered count');
yyaxis(axStab,'right');
plot(axStab, uVec(ok), R.xi(ok),   'b.-','MarkerSize',10,'DisplayName','ξ (xi)');
plot(axStab, uVec(ok), R.beta(ok), 'g.-','MarkerSize',10,'DisplayName','β (beta)');
ylabel(axStab,'GPD parameters');
axStab.YColor = [0.05 0.35 0.80];   % blue to match the xi/beta axis
yyaxis(axStab,'left');
xline(axStab, uBest, 'b--', sprintf('uBest=%.4g',uBest),'HandleVisibility','off');
grid(axStab,'on');
xlabel(axStab,'Threshold u');
ylabel(axStab,'# exceedances');
legend(axStab,'Location','best');
title(axStab,'Shape, scale and exceedance counts'); grid(axStab,'on');
hold(axStab,'off');

% ---- Tab 3: AIC/BIC ----
cla(axAICBIC); hold(axAICBIC,'on');
for hi = nH:-1:1
    H  = history{hi};
    gc = grayBase - (nH - hi) * grayStep;
    gC = [gc gc gc];
    if any(H.ok)
        plot(axAICBIC, H.uVec(H.ok), H.BIC(H.ok), '-','Color',gC,'LineWidth',0.8,'HandleVisibility','off');
        xline(axAICBIC, H.uBest, ':','Color',gC,'LineWidth',0.8,'HandleVisibility','off');
    end
end
hold(axAICBIC,'on');
plot(axAICBIC, uVec(ok), R.AIC(ok), 'r.-','MarkerSize',8,'DisplayName','AIC');
hold(axAICBIC,'on');
plot(axAICBIC, uVec(ok), R.BIC(ok), 'b.-','MarkerSize',8,'DisplayName','BIC');
xline(axAICBIC, uBest, 'b--', sprintf('uBest=%.4g',uBest),'HandleVisibility','off');
grid(axAICBIC,'on');
xlabel(axAICBIC,'u'); ylabel(axAICBIC,'Information Criterion');
legend(axAICBIC,'Location','best');
title(axAICBIC,'Information criteria'); grid(axAICBIC,'on');
hold(axAICBIC,'off');

% ---- Tab 3: AD + composite ----
cla(axAD); hold(axAD,'on');
for hi = nH:-1:1
    H  = history{hi};
    gc = grayBase - (nH - hi) * grayStep;
    gC = [gc gc gc];
    if any(H.ok) && any(isfinite(H.adP(H.ok)))
        plot(axAD, H.uVec(H.ok), H.adP(H.ok), '-','Color',gC,'LineWidth',0.8,'HandleVisibility','off');
        xline(axAD, H.uBest, ':','Color',gC,'LineWidth',0.8,'HandleVisibility','off');
    end
end
hold(axAD,'on');
plot(axAD, uVec(ok), R.adStat(ok), 'k.-','MarkerSize',8,'DisplayName','AD stat');
hold(axAD,'on');
if any(isfinite(R.adP(ok)))
    plot(axAD, uVec(ok), R.adP(ok), 'b.-','MarkerSize',8,'DisplayName','AD p-value');
    yline(axAD, opts.alphaGOF, 'r--', sprintf('α=%.2g',opts.alphaGOF),'HandleVisibility','off');
end
yyaxis(axAD,'right');
compOk = R.composite(ok);
compOk(~isfinite(compOk)) = NaN;
plot(axAD, uVec(ok), compOk, 'm.-','MarkerSize',8,'DisplayName','Composite score');
ylabel(axAD,'Composite score (higher=better)');
yyaxis(axAD,'left');
xline(axAD, uBest, 'b--', sprintf('uBest=%.4g',uBest),'HandleVisibility','off');
grid(axAD,'on');
xlabel(axAD,'u'); ylabel(axAD,'GOF metric');
legend(axAD,'Location','best');
title(axAD,'Anderson–Darling diagnostic and composite score'); grid(axAD,'on');
hold(axAD,'off');

% ---- Tab 4: Q-Q ----
cla(axQQ); hold(axQQ,'on');
for hi = nH:-1:1
    H  = history{hi};
    gc = grayBase - (nH - hi) * grayStep;
    gC = [gc gc gc];
    yHs = sort(H.yBest);
    nHs = numel(yHs);
    if nHs > 3
        pH   = ((1:nHs)' - 0.375) ./ (nHs + 0.25);
        yTH  = gp_inv(pH, H.bestFit.xi, H.bestFit.beta);
        plot(axQQ, yTH, yHs, '.','Color',gC,'MarkerSize',5,'HandleVisibility','off');
    end
end
hold(axQQ,'on');
nQ    = numel(yBest);
p_emp = ((1:nQ)' - 0.375) ./ (nQ + 0.25);   % Blom plotting positions
yEmp  = sort(yBest);
yTheo = gp_inv(p_emp, xi, beta);
plot(axQQ, yTheo, yEmp, 'b.','MarkerSize',8);
hold(axQQ,'on');
lim = [0, max([yTheo; yEmp])*1.05];
plot(axQQ, lim, lim, 'k-','LineWidth',1.2);
grid(axQQ,'on');
xlabel(axQQ,'GPD quantile (theoretical)');
ylabel(axQQ,'Empirical quantile');
title(axQQ, sprintf('Tail Q-Q  (u = %.4g,  n_{exc} = %d)', uBest, nQ));
hold(axQQ,'off');

% ---- Tab 4: survival ----
cla(axSurv); hold(axSurv,'on');
for hi = nH:-1:1
    H  = history{hi};
    gc = grayBase - (nH - hi) * grayStep;
    gC = [gc gc gc];
    yGH = linspace(0, max(H.yBest)*1.1, 400);
    sH  = gpSurvival(yGH, H.bestFit.xi, H.bestFit.beta);
    semilogy(axSurv, yGH, max(sH,1e-9), '-','Color',gC,'LineWidth',0.9,'HandleVisibility','off');
    hold(axSurv,'on');
end
hold(axSurv,'on');
nS      = numel(yEmp);
yGrid   = linspace(0, max(yBest)*1.1, 600);
survFit = gpSurvival(yGrid, xi, beta);
survEmp = (nS - (1:nS)' + 1) ./ nS;
semilogy(axSurv, yGrid, max(survFit,1e-9), 'k-','LineWidth',1.8,'DisplayName','GPD fit');
hold(axSurv,'on');
semilogy(axSurv, yEmp, max(survEmp,1e-9), 'b.','MarkerSize',9,'DisplayName','Empirical');
axSurv.YScale='log'; grid(axSurv,'on');
xlabel(axSurv,'Excess y = X − u*');
ylabel(axSurv,'P(Y > y)');
title(axSurv,'Tail Survival Function');
legend(axSurv,'Location','northeast');
hold(axSurv,'off');

% ---- Tab 5: tail histogram + GPD PDF ----
histogram(axTailHist, yBest, 'Normalization','pdf', ...
    'FaceColor',[0.6 0.8 1],'EdgeColor',[0.3 0.4 0.6]);
hold(axTailHist,'on');
pdfFit = gppdf(yGrid, xi, beta);
plot(axTailHist, yGrid, pdfFit, 'k-','LineWidth',2);
grid(axTailHist,'on');
xlabel(axTailHist,'Excess y = X − u*');
ylabel(axTailHist,'Probability density');
title(axTailHist, sprintf('Tail: GPD fit  [ξ=%.4g, β=%.4g]', xi, beta));
legend(axTailHist,{'Exceedances','GPD (Pareto-type) PDF'},'Location','northeast');
hold(axTailHist,'off');

% ---- Tab 8: Full histogram (left axis=count) + PDF curves (right axis) ----
rL = opts.rateLabel;
switch lower(opts.tailMode)
    case 'positive'; z = x;       histLabel = rL;           threshX =  uBest; threshLbl = sprintf('u*=+%.4g',uBest);
    case 'negative'; z = x;       histLabel = rL;           threshX = -uBest; threshLbl = sprintf('u*=−%.4g',uBest);
    otherwise;       z = abs(x);  histLabel = ['|' rL '|']; threshX =  uBest; threshLbl = sprintf('u*=%.4g', uBest);
end
edges = linspace(min(z), max(z), 90);

% Left axis — raw count histogram
cla(axFinal);
yyaxis(axFinal,'left');
histogram(axFinal, z, edges, 'Normalization','count', ...
    'FaceColor',[0.85 0.90 0.95],'EdgeColor',[0.50 0.60 0.70],'DisplayName','Data (count)');
hold(axFinal,'on');
ylabel(axFinal,'Count','FontSize',11);
axFinal.YColor = [0.20 0.40 0.72];    % blue for count axis

% Right axis — PDF curves
yyaxis(axFinal,'right');

% Grid for body PDF (from data edge to threshold)
if strcmpi(opts.tailMode,'negative')
    xBgrid = linspace(threshX, max(z), 400);
else
    xBgrid = linspace(min(z), threshX, 400);
end

if ~isempty(bodyFits) && numel(bodyFits.pdfFuncs) >= bodyFits.bestIdx ...
        && ~isempty(bodyFits.pdfFuncs{bodyFits.bestIdx})
    try
        pBody = 1 - R.pExceed_uBest;
        yBody = real(bodyFits.pdfFuncs{bodyFits.bestIdx}(xBgrid));
        yBody(~isfinite(yBody)) = NaN;
        plot(axFinal, xBgrid, yBody * pBody, 'm-','LineWidth',2.0, ...
            'DisplayName', ['Body PDF: ' bodyFits.bestName]);
    catch
    end
end

if strcmpi(opts.tailMode,'negative')
    zTailGrid = linspace(min(z)*1.02, threshX, 500);
    yTailPDF  = gppdf(-(zTailGrid - threshX), xi, beta) * R.pExceed_uBest;
else
    zTailGrid = linspace(threshX, max(z)*1.02, 500);
    yTailPDF  = gppdf(zTailGrid - threshX, xi, beta) * R.pExceed_uBest;
end
plot(axFinal, zTailGrid, yTailPDF, 'r-','LineWidth',2.2,'DisplayName','Tail GPD (PDF)');
ylabel(axFinal,'PDF','FontSize',11);
axFinal.YColor = [0.75 0.12 0.12];    % red for PDF axis

% Shared decorations — switch back to left axis so xline attaches cleanly
yyaxis(axFinal,'left');
xline(axFinal, threshX, 'b--', threshLbl, 'LabelVerticalAlignment','top','LineWidth',1.4);
% PDF-u*: data-driven body-departure threshold (green dash-dot)
if ~isempty(bodyFits) && isfield(bodyFits,'pdfUStar') && isfinite(bodyFits.pdfUStar)
    if strcmpi(opts.tailMode,'negative'), pdfX = -bodyFits.pdfUStar;
    else,                                 pdfX =  bodyFits.pdfUStar;
    end
    xline(axFinal, pdfX, '-.', sprintf('PDF-u*=%.4g', bodyFits.pdfUStar), ...
        'Color',[0.00 0.55 0.20],'LineWidth',1.4, ...
        'LabelVerticalAlignment','bottom');
end
grid(axFinal,'on');
xlabel(axFinal, histLabel,'FontSize',11);
title(axFinal, sprintf('Full distribution + body PDF + tail GPD  (u*=%.4g)', uBest));
legend(axFinal,'Location','northeast');
hold(axFinal,'off');
if isfield(opts,'areaUnits'), labelAreaDiagnostics(AX,opts.areaUnits); end

end

%% =======================================================================
%% CLUSTER BOUNDS (extends decluster_max with cluster min/max indices)
function [peakVals, peakIdx, clMinIdx, clMaxIdx] = ...
        get_cluster_bounds(y, idxOrig, gapLimit, posMetric)
% Returns peak values/indices and cluster boundary row-indices.
% Default metric is row/ID-index distance. With posMetric supplied, gaps are
% measured in that metric (Tab 9 uses elapsed hours for Datetime basis).
if nargin < 4, posMetric = []; end
if isempty(idxOrig), peakVals=[]; peakIdx=[]; clMinIdx=[]; clMaxIdx=[]; return; end
[~, ord] = sort(idxOrig);
idxOrig  = idxOrig(ord);
y        = y(ord);
if isempty(posMetric)
    gaps = [Inf; diff(idxOrig)];
else
    pm = posMetric(idxOrig);
    gaps = [Inf; diff(pm(:))];
    gaps(~isfinite(gaps) | gaps<=0) = Inf; % missing/non-monotonic metric splits clusters
    seg=metricSegments(posMetric);
    gaps([false; diff(seg(idxOrig(:)))~=0])=Inf;
end
newC = gaps > gapLimit;
cid  = cumsum(newC);
nC   = cid(end);
keep = false(size(y));
clMinIdx = zeros(nC,1); clMaxIdx = zeros(nC,1);
for c=1:nC
    inC=(cid==c);
    [~,imx]=max(y(inC));
    ii=find(inC);
    keep(ii(imx))=true;
    clMinIdx(c)=idxOrig(ii(1));
    clMaxIdx(c)=idxOrig(ii(end));
end
peakVals=y(keep);
peakIdx=idxOrig(keep);
end

%% =======================================================================
%% GLOF REPORT TEXT
function L = buildGLOFReport(G,P,S,waveIdx,xcorrThr,waveHours,idToHours,basisUsed)
nG = numel(G); nPairs = numel(P);
nPass = ternary(nPairs>0,sum([P.isGLOF]),0);
[idVec,dtVec] = idDateVectors(S.colData);
haveRaw = ~isempty(S.colData.rawLevel) && numel(S.colData.rawLevel)==S.colData.n;
L = {};
L{end+1}='══════════════════════════════════════════';
L{end+1}=sprintf('  GLOF RESULTS:  %d event(s) detected',nG);
L{end+1}='══════════════════════════════════════════';
if isempty(S.colData.idTime), L{end+1}='  ID column omitted. IDs are one-based source rows.'; end
if strcmpi(basisUsed,'Datetime')
    L{end+1}=sprintf('  Event basis     = Datetime (actual elapsed time)');
    L{end+1}=sprintf('  λ (wavelength)  = %g h',waveHours);
else
    L{end+1}=sprintf('  Event basis     = IDs  (ID→hours = %.5g)',idToHours);
    L{end+1}=sprintf('  λ (wavelength)  = %g h (= %.10g ID steps)',waveHours,waveIdx);
end
L{end+1}=sprintf('  ρ (XCorr min)   = %.3f',xcorrThr);
L{end+1}='';

for gi=1:nG
    g=G(gi);
    [sid,sdt]=fmtIDDate(idVec,dtVec,g.intervalStart);
    [eid,edt]=fmtIDDate(idVec,dtVec,g.intervalEnd);
    L{end+1}=sprintf('── GLOF %d ──────────────────────────────────',gi);
    L{end+1}=sprintf('  Interval Start : ID %s | %s',sid,sdt);
    L{end+1}=sprintf('  Interval End   : ID %s | %s',eid,edt);
    if isfinite(g.maxLevelVal) && isfinite(g.maxLevelI)
        [ii,dd]=fmtIDDate(idVec,dtVec,g.maxLevelI);
        L{end+1}=sprintf('  Max Level      : %.5g  (ID %s | %s)',g.maxLevelVal,ii,dd);
    else
        L{end+1}='  Max Level      : –';
    end
    if haveRaw
        if isfinite(g.maxRawLevelVal) && isfinite(g.maxRawLevelI)
            [ii,dd]=fmtIDDate(idVec,dtVec,g.maxRawLevelI);
            L{end+1}=sprintf('  Max Raw Level  : %.5g  (ID %s | %s)',g.maxRawLevelVal,ii,dd);
        else
            L{end+1}='  Max Raw Level  : – (no finite raw level in interval)';
        end
    end
    [ii,dd]=fmtIDDate(idVec,dtVec,g.maxRateI);
    L{end+1}=sprintf('  Max dL/dT      : %+.5g  (ID %s | %s)',g.maxRate,ii,dd);
    [ii,dd]=fmtIDDate(idVec,dtVec,g.minRateI);
    L{end+1}=sprintf('  Min dL/dT      : %+.5g  (ID %s | %s)',g.minRate,ii,dd);
    [ii,dd]=fmtIDDate(idVec,dtVec,g.maxXCorrI);
    L{end+1}=sprintf('  Max XCorr      : %.4f   (ID %s | %s)',g.maxXCorr,ii,dd);
    L{end+1}='';
end

if nG>0
    L{end+1}='── GLOF Statistics (across all events) ─────';
    intHours=nan(nG,1);
    for kk=1:nG
        a=G(kk).intervalStart; b=G(kk).intervalEnd;
        if strcmpi(basisUsed,'Datetime')
            if a<=numel(dtVec) && b<=numel(dtVec) && ~isnat(dtVec(a)) && ~isnat(dtVec(b))
                intHours(kk)=hours(dtVec(b)-dtVec(a));
            end
        elseif a<=numel(idVec) && b<=numel(idVec) && isfinite(idVec(a)) && isfinite(idVec(b))
            intHours(kk)=(idVec(b)-idVec(a))*idToHours;
        end
    end
    iv=intHours(isfinite(intHours));
    if ~isempty(iv)
        L{end+1}=sprintf('  Interval length : mean %.4g h  std %.4g h',mean(iv),std(iv));
        L{end+1}=sprintf('                    min  %.4g h  max %.4g h',min(iv),max(iv));
    end
    lvlArr=arrayfun(@(g)g.maxLevelVal,G); posArr=arrayfun(@(g)g.maxRate,G);
    negArr=arrayfun(@(g)g.minRate,G); xcArr=arrayfun(@(g)g.maxXCorr,G);
    lvlV=lvlArr(isfinite(lvlArr));
    if ~isempty(lvlV)
        L{end+1}=sprintf('  Max Level       : mean %.5g  std %.5g',mean(lvlV),std(lvlV));
        L{end+1}=sprintf('                    min  %.5g  max %.5g',min(lvlV),max(lvlV));
    end
    if haveRaw
        rawArr=arrayfun(@(g)g.maxRawLevelVal,G); rawV=rawArr(isfinite(rawArr));
        if ~isempty(rawV)
            L{end+1}=sprintf('  Max Raw Level   : mean %.5g  std %.5g',mean(rawV),std(rawV));
            L{end+1}=sprintf('                    min  %.5g  max %.5g',min(rawV),max(rawV));
        end
    end
    L{end+1}=sprintf('  Max +dL/dT      : mean %+.4g  max %+.4g',mean(posArr),max(posArr));
    L{end+1}=sprintf('  Min −dL/dT      : mean %+.4g  min %+.4g',mean(negArr),min(negArr));
    L{end+1}=sprintf('  Max XCorr       : mean %.4f  max %.4f',mean(xcArr),max(xcArr));
    L{end+1}='';
end

L{end+1}='── Wavelength-passing intervals (λ) ────────';
L{end+1}=sprintf('  Pairs passing λ ≤ %g h        : %d',waveHours,nPairs);
if nPairs>0
    L{end+1}=sprintf('  …also passing XCorr ≥ %.3f : %d  (%.0f%%)',xcorrThr,nPass,100*nPass/nPairs);
    L{end+1}='';
    L{end+1}=sprintf('  %-12s %-20s %-12s %-20s %-9s %-5s','Start ID','Start Date','End ID','End Date','MaxXCorr','GLOF');
    L{end+1}=repmat('─',1,94);
    for p=1:nPairs
        pp=P(p); mark=ternary(pp.isGLOF,'YES',' – ');
        xcS=ternary(isfinite(pp.maxXCorr),sprintf('%.4f',pp.maxXCorr),'  –  ');
        [sid,sdt]=fmtIDDate(idVec,dtVec,pp.intervalStart);
        [eid,edt]=fmtIDDate(idVec,dtVec,pp.intervalEnd);
        L{end+1}=sprintf('  %-12s %-20s %-12s %-20s %-9s %-5s',sid,sdt,eid,edt,xcS,mark);
    end
    L{end+1}='';
    L{end+1}='  Plot stripes: red = GLOF (XCorr passed); gray = λ-passed, XCorr failed';
else
    L{end+1}='  No pos→neg cluster pairs satisfied the λ condition.';
end
L{end+1}='══════════════════════════════════════════';
end

%% =======================================================================
%% X-AXIS / DATETIME HELPERS
function tf = isDatetimeCol(v)
% True if the column can be interpreted as datetime by parseDatetimeCol
% (datetime, parseable text, or numeric serial date).
% The display and the date indicator share the same parser.
tf = ~isempty(parseDatetimeCol(v));
end

function dt = parseDatetimeCol(v)
% The parser accepts datetime values, date strings and numeric serial dates.
% An unrecognised column yields an empty datetime vector.
% Numeric values in the date column may represent Excel or MATLAB serial dates.
dt = datetime.empty;
if isempty(v), return; end
if isa(v,'datetime')
    dt=v(:);
    if ~isempty(dt.TimeZone), dt.TimeZone='UTC'; dt.TimeZone=''; end
    return;
end
if isduration(v), return; end

if isnumeric(v)
    x = double(v(:));
    if all(~isfinite(x)), return; end
    m = median(x(isfinite(x)));
    % Heuristic: distinguish a serial date from a small integer ID.
    % Excel serial dates (1900 system) for ~1990–2050 are ~33000–55000.
    % MATLAB datenums for the same era are ~720000–750000.
    if m > 60000      % MATLAB datenum range
        try
            dd = datetime(x,'ConvertFrom','datenum');
            if any(~isnat(dd)), dt = dd(:); return; end
        catch; end
    elseif m > 10000  % Excel serial-date range
        try
            dd = datetime(x,'ConvertFrom','excel');   % 1900 date system
            if any(~isnat(dd)), dt = dd(:); return; end
        catch; end
    end
    return;   % small integers → treat as IDs, not dates
end

s = string(v(:));
try
    d = datetime(s);
    if any(~isnat(d)), dt = d(:); return; end
catch; end
fmts = ["yyyy-MM-dd HH:mm:ss","yyyy-MM-dd HH:mm","yyyy/MM/dd HH:mm:ss", ...
        "dd-MM-yyyy HH:mm:ss","dd-MM-yyyy HH:mm","dd/MM/yyyy HH:mm:ss", ...
        "dd/MM/yyyy HH:mm","MM/dd/yyyy HH:mm:ss","MM/dd/yyyy HH:mm", ...
        "yyyy-MM-dd","dd-MM-yyyy","dd/MM/yyyy","MM/dd/yyyy"];
for f = fmts
    try
        d = datetime(s,'InputFormat',f);
        if any(~isnat(d)), dt = d(:); return; end
    catch; end
end
end

function s = fmtX(v)
% Format an x-axis value (numeric ID or datetime) as a short string.
if isdatetime(v)
    s = char(datestr(v,'yyyy-mm-dd HH:MM'));
else
    s = sprintf('%.15g', v);
end
end

function s = fmtDate(v)
% Format a value as a DATE only (day, month, year — no time of day).
if isdatetime(v)
    if isnat(v), s = '–'; else, s = char(datestr(v,'dd-mmm-yyyy')); end
else
    s = sprintf('%.15g', v);
end
end

function s = fmtLen(a, b)
% Format an interval length b-a. For datetimes, report hours; else numeric.
d = b - a;
if isduration(d)
    s = sprintf('%.3g h', hours(d));
else
    s = sprintf('%g', d);
end
end

function [xv, isDT] = buildXAxis(CD, mode)
% Horizontal coordinates for time-series plots
%   mode : 'IDs' (default) or 'Datetime'
%   xv   : numeric row-index/ID vector OR a datetime vector
%   isDT : true if xv is datetime
n = CD.n;
xv = (1:n)';
isDT = false;
if nargin < 2 || isempty(mode), mode = 'IDs'; end

if strcmpi(mode,'Datetime') && ~isempty(CD.dtCol)
    dt = parseDatetimeCol(CD.dtCol);
    if ~isempty(dt) && numel(dt)==n && any(~isnat(dt))
        xv = dt; isDT = true; return;
    end
    % The display falls back to IDs when no date is usable.
end

% IDs mode (default): use numeric ID column if available, else row index
if ~isempty(CD.idTime), [xv,~]=idDateVectors(CD); end
end

function CD = extractColData(T, colIDTime, colXCorr, colLevel, colRate, colDeltaVal, colDeltaT, colDErr, colDateTime, colDAErr, colRawLevel)
if nargin < 8, colDErr = '(none)'; end
if nargin < 9, colDateTime = '(none)'; end
if nargin < 10, colDAErr = '(none)'; end
if nargin < 11, colRawLevel = '(none)'; end
vars = string(T.Properties.VariableNames);
n    = height(T);
CD   = struct('idTime',[],'dtCol',[],'xCorr',[],'areaLevel',[],'rawLevel',[],'rate',[],...
              'deltaVal',[],'deltaT',[],'dErr',[],'dAErr',[],'n',n);
    function v = gc(nm)
        nm = string(nm);
        if ~isempty(nm) && ismember(nm,vars) && ~startsWith(nm,'(')
            v = T.(nm);
        else
            v = [];
        end
    end
CD.idTime    = gc(colIDTime);
CD.dtCol     = gc(colDateTime);   % raw datetime column (kept as-is for parsing)
CD.xCorr     = toNumeric(gc(colXCorr));
CD.areaLevel = toNumeric(gc(colLevel));
CD.rawLevel  = toNumeric(gc(colRawLevel));
CD.rate      = toNumeric(gc(colRate));
CD.rate(~isfinite(CD.rate))=NaN;
CD.deltaVal  = toNumeric(gc(colDeltaVal));
CD.deltaT    = toNumeric(gc(colDeltaT));
CD.dErr      = toNumeric(gc(colDErr));    % rate error (dA/dT_Error) — C0b/C0c
CD.dAErr     = toNumeric(gc(colDAErr));   % area error (dA_Error)   — C1
end

function [metric, gapLimit, basisUsed] = tab9EventMetric(CD, opts)
% Independent metric for Tab-9 declustering and lambda pairing.
% IDs mode uses the actual selected numeric ID values when available (row
% positions only when no ID column is mapped). Datetime mode uses actual
% elapsed hours. Missing/corrupted metric values are NaN and therefore split
% clusters / prevent lambda pairing across the corrupted location.
n=CD.n; gapLimit=opts.gapSamples; basisUsed='IDs';
metric=(1:n)';
if isfield(opts,'eventBasis') && strcmpi(opts.eventBasis,'Datetime')
    dt=parseDatetimeCol(CD.dtCol);
    if isempty(dt) || numel(dt)~=n || all(isnat(dt))
        metric=[]; basisUsed='Unavailable'; return;
    end
    first=find(~isnat(dt),1,'first');
    metric=hours(dt-dt(first));
    gapLimit=opts.gapSamples;       % hours in Datetime mode
    basisUsed='Datetime';
    return;
end
% Missing values in a mapped ID column remain NaN.
if ~isempty(CD.idTime)
    try
        v=toNumeric(CD.idTime);
        if numel(v)==n && any(isfinite(v))
            metric=v(:);
        else
            metric=[]; basisUsed='Unavailable';
        end
    catch
        metric=[]; basisUsed='Unavailable';
    end
end
end

function [excPos, excNeg] = tab9DeclusteredIndices(rate, threshPos, threshNeg, CD, opts)
% Single Tab-9 declustering definition used by plotting/export/GLOF pairing.
excPos=[]; excNeg=[];
[metric,gapLimit,basisUsed]=tab9EventMetric(CD,opts);
if isempty(metric) || strcmpi(basisUsed,'Unavailable'), return; end
if isfinite(threshPos)
    raw=find(isfinite(rate) & rate>threshPos);
    if ~isempty(raw), [~,excPos]=get_cluster_bounds(rate(raw),raw,gapLimit,metric); end
end
if isfinite(threshNeg)
    raw=find(isfinite(rate) & rate<threshNeg);
    if ~isempty(raw), [~,excNeg]=get_cluster_bounds(-rate(raw),raw,gapLimit,metric); end
end
excPos=excPos(:); excNeg=excNeg(:);
end

function [idVec,dtVec] = idDateVectors(CD)
n=CD.n;
if isempty(CD.idTime)
    idVec=(1:n)';
else
    idVec=nan(n,1);
    try
        v=toNumeric(CD.idTime);
        if numel(v)==n, idVec=v(:); end
    catch
    end
end
dtVec=parseDatetimeCol(CD.dtCol);
if isempty(dtVec) || numel(dtVec)~=n, dtVec=NaT(n,1); else, dtVec=dtVec(:); end
dtVec.Format='yyyy-MM-dd HH:mm:ss';
end

function [idS,dtS] = fmtIDDate(idVec,dtVec,i)
idS='–'; dtS='–';
if isempty(i) || ~isfinite(i), return; end
i=round(i);
if i>=1 && i<=numel(idVec) && isfinite(idVec(i)), idS=sprintf('%.15g',idVec(i)); end
if i>=1 && i<=numel(dtVec) && ~isnat(dtVec(i)), dtS=fmtDateTime(dtVec(i)); end
end

function out = indexNumeric(v,idx)
out=nan(numel(idx),1);
for k=1:numel(idx)
    i=idx(k); if isfinite(i) && i>=1 && i<=numel(v), out(k)=v(round(i)); end
end
end

function out = indexDatetime(v,idx)
out=NaT(numel(idx),1);
for k=1:numel(idx)
    i=idx(k); if isfinite(i) && i>=1 && i<=numel(v), out(k)=v(round(i)); end
end
out.Format='yyyy-MM-dd HH:mm:ss';
end

function s = fmtDateTime(d)
if isempty(d) || ~isdatetime(d) || isnat(d), s='–'; return; end
try
    d.Format='yyyy-MM-dd HH:mm:ss'; s=char(d);
catch
    s=char(string(d));
end
end

%% =======================================================================
%% TIME SERIES PLOTS  (Tab 9)
function plotTimeSeries(S, AX, threshPos, threshNeg, refLines, opts)
if ~strcmp(S.datasetMode,'river'), return; end
% threshPos / threshNeg : operative thresholds for exceedance calculation.
% refLines              : struct(p1, p99, uStar) — checkbox reference lines.

CD = S.colData;
x  = S.x;
n  = CD.n;
if n == 0 || isempty(x), return; end

rL     = opts.rateLabel;
yLab   = 'dL';
rate   = CD.rate;
if numel(rate)~=n, error('Rate column lost row alignment.'); end

% X-axis: respect the per-tab mode (IDs default, or Datetime when available)
xmode = 'IDs';
if isfield(opts,'xAxisMode'), xmode = opts.xAxisMode; end
[xIdx, xIsDT] = buildXAxis(CD, xmode);

% ── Declustered exceedances (same Tab-9 cluster definition as GLOF run) ──
[excIdx_pos, excIdx_neg] = tab9DeclusteredIndices(rate,threshPos,threshNeg,CD,opts);

% ── TOP plot: Level vs ID/Datetime ────────────────────────
cla(AX.TSLevel,'reset'); hold(AX.TSLevel,'on');
lvl = CD.areaLevel;
if ~isempty(lvl) && numel(lvl) == n
    plot(AX.TSLevel, xIdx, lvl, 'Color',[0.20 0.55 0.35],'LineWidth',0.8,...
        'DisplayName', 'Level');
    % Highlight exceedances on level plot too
    allExcForLevel = sort(union(excIdx_pos, excIdx_neg));
    if ~isempty(allExcForLevel)
        plot(AX.TSLevel, xIdx(allExcForLevel), lvl(allExcForLevel), 'o', ...
            'Color',[0.80 0.20 0.05],'MarkerFaceColor',[1 0.45 0.30], ...
            'MarkerSize',5,'LineWidth',0.6,'HandleVisibility','off');
    end
    legend(AX.TSLevel,'Location','best','FontSize',8);
else
    text(AX.TSLevel,0.5,0.5,'Level unavailable', ...
        'Units','normalized','HorizontalAlignment','center', ...
        'FontSize',10,'Color',[0.55 0.55 0.55]);
end
hold(AX.TSLevel,'off'); grid(AX.TSLevel,'on');
xlabel(AX.TSLevel,'ID / Datetime','FontSize',9);
ylabel(AX.TSLevel, 'Level','FontSize',9);
title(AX.TSLevel, 'Level vs ID/Datetime');

% ── MIDDLE plot: Rate vs ID/Datetime (thresholds + exceedances) ──
cla(AX.TSRate,'reset'); hold(AX.TSRate,'on');
plot(AX.TSRate, xIdx, rate, 'Color',[0.30 0.55 0.80],'LineWidth',0.8,...
    'DisplayName', rL);

% Statistical reference lines from checkboxes
refSpec = { ...
    refLines.p1,    [0.55 0.20 0.70], 'P1'; ...
    refLines.p99,   [0.80 0.40 0.00], 'P99'; ...
    refLines.uStar, [0.10 0.55 0.10], 'u*'};
for ri = 1:3
    rv = refSpec{ri,1};
    if isfinite(rv)
        yline(AX.TSRate, rv, '--','Color',refSpec{ri,2},'LineWidth',1.2,...
            'Label',sprintf('%s = %.4g',refSpec{ri,3},rv),...
            'LabelHorizontalAlignment','right',...
            'LabelVerticalAlignment','middle','HandleVisibility','off');
    end
end

% Operative threshold lines
% Label placement: positive line label sits ABOVE the line (where the
% positive excesses are); negative line label sits BELOW the line (where
% the negative excesses are).
if isfinite(threshPos)
    yline(AX.TSRate, threshPos,'r-','LineWidth',2.0,...
        'Label',sprintf('(+) excesses  >  %.4g',threshPos),...
        'LabelHorizontalAlignment','left',...
        'LabelVerticalAlignment','top','HandleVisibility','off');
end
if isfinite(threshNeg)
    yline(AX.TSRate, threshNeg,'b-','LineWidth',2.0,...
        'Label',sprintf('(−) excesses  <  %.4g',threshNeg),...
        'LabelHorizontalAlignment','left',...
        'LabelVerticalAlignment','bottom','HandleVisibility','off');
end

% Positive exceedances — red downward triangles
if ~isempty(excIdx_pos)
    plot(AX.TSRate, xIdx(excIdx_pos), rate(excIdx_pos), 'v', ...
        'Color',[0.80 0.05 0.05],'MarkerFaceColor',[1 0.30 0.30], ...
        'MarkerSize',5,'LineWidth',0.6, ...
        'DisplayName',sprintf('Exc+ (%d)', numel(excIdx_pos)));
end
% Negative exceedances — blue upward triangles
if ~isempty(excIdx_neg)
    plot(AX.TSRate, xIdx(excIdx_neg), rate(excIdx_neg), '^', ...
        'Color',[0.05 0.20 0.80],'MarkerFaceColor',[0.30 0.55 1.00], ...
        'MarkerSize',5,'LineWidth',0.6, ...
        'DisplayName',sprintf('Exc− (%d)', numel(excIdx_neg)));
end
hold(AX.TSRate,'off'); grid(AX.TSRate,'on');
xlabel(AX.TSRate,'ID / Datetime','FontSize',9);
ylabel(AX.TSRate, rL,'FontSize',9);
title(AX.TSRate, sprintf('%s vs ID/Datetime   (n = %d)', rL, n));
legend(AX.TSRate,'Location','best','FontSize',8);

% ── BOTTOM plot: Cross-correlation vs ID/Datetime ────────────────
cla(AX.TSXCorr,'reset'); hold(AX.TSXCorr,'on');
xcorr = CD.xCorr;
if ~isempty(xcorr) && numel(xcorr) == n && any(isfinite(xcorr))
    plot(AX.TSXCorr, xIdx, xcorr, 'Color',[0.55 0.35 0.70],'LineWidth',0.8,...
        'DisplayName','Cross-corr');
    % Highlight exceedance rows on xcorr plot
    allExc = sort(union(excIdx_pos, excIdx_neg));
    validXC = allExc(isfinite(xcorr(allExc)));
    if ~isempty(validXC)
        plot(AX.TSXCorr, xIdx(validXC), xcorr(validXC), 'o', ...
            'Color',[0.80 0.20 0.05],'MarkerFaceColor',[1 0.45 0.30], ...
            'MarkerSize',5,'LineWidth',0.6,'HandleVisibility','off');
    end
    legend(AX.TSXCorr,'Location','best','FontSize',8);
else
    text(AX.TSXCorr,0.5,0.5,'Cross-correlation unavailable', ...
        'Units','normalized','HorizontalAlignment','center', ...
        'FontSize',10,'Color',[0.55 0.55 0.55]);
end
hold(AX.TSXCorr,'off'); grid(AX.TSXCorr,'on');
xlabel(AX.TSXCorr,'ID / Datetime','FontSize',9);
ylabel(AX.TSXCorr,'Cross-corr','FontSize',9);
title(AX.TSXCorr,'Cross-correlation vs ID/Datetime');

% ── Exceedances text report ───────────────────────────────────────
allExc=sort(union(excIdx_pos,excIdx_neg));
if isfinite(threshPos) || isfinite(threshNeg)
    [met,~,~]=tab9EventMetric(CD,opts);
    if isempty(met), AX.TSRpt.Value={'Selected timing column unavailable.'}; return; end
    if isempty(allExc), AX.TSRpt.Value={'No exceedances for these thresholds.'}; return; end
end
if isempty(allExc) || (~isfinite(threshPos) && ~isfinite(threshNeg))
    AX.TSRpt.Value={'Declustered exceedances appear after a threshold is applied.'};
    return;
end
[idVec,dtVec]=idDateVectors(CD);
allExc=allExc(:); nE=numel(allExc); L={};
L{end+1}=sprintf('Declustered exceedances: %d total',nE);
if isfinite(threshPos), L{end+1}=sprintf('  (+) threshold = %.4g',threshPos); end
if isfinite(threshNeg), L{end+1}=sprintf('  (−) threshold = %.4g',threshNeg); end
L{end+1}=repmat('─',1,106);
L{end+1}=sprintf('%-8s %-20s %-9s %-11s %-11s %-11s %-9s', ...
    'ID','Datetime','XCorr','Level',rL,yLab,'dT');
L{end+1}=repmat('─',1,106);
for ki=1:nE
    ii=allExc(ki); [idS,dtS]=fmtIDDate(idVec,dtVec,ii);
    xcS=optionalNumber(CD.xCorr,ii,'%.4g');
    lvS=optionalNumber(CD.areaLevel,ii,'%.5g');
    dvS=optionalNumber(CD.deltaVal,ii,'%.5g');
    dtstepS=optionalNumber(CD.deltaT,ii,'%.4g');
    L{end+1}=sprintf('%-8s %-20s %-9s %-11s %+-11.5g %-11s %-9s', ...
        idS,dtS,xcS,lvS,rate(ii),dvS,dtstepS);
end
AX.TSRpt.Value=L;
end

%% =======================================================================
%% TAB 10 (dA/dT) TIME-SERIES PLOTS
function plotAreaTS(S, AX, threshNeg, refLines, opts)
if ~strcmp(S.datasetMode,'area'), return; end
% Three plots for Area Change data:
%   TOP    : Area vs ID/Datetime
%   MIDDLE : dA/dT vs ID/Datetime  (negative threshold + declustered minima)
%   BOTTOM : dA vs dT
% Declustered NEGATIVE exceedances (criterion 0) are highlighted throughout.

CD = S.colData;
x  = S.x;
n  = CD.n;
if n == 0 || isempty(x), return; end

rate = CD.rate;
if numel(rate)~=n, error('Rate column lost row alignment.'); end
dV   = CD.deltaVal;
dT   = CD.deltaT;

% Tab 10 uses IDs by default and supports Datetime when available.
xmode = 'IDs';
if isfield(opts,'xAxisModeA'), xmode = opts.xAxisModeA; end
[xIdx, ~] = buildXAxis(CD, xmode);


% ─────────────────────────────────────────────────────────────────────
% Optional rate-error boundaries appear after tiered classification.
SHOW_DE_BAND = true;
dEcol  = CD.dErr;
showLines = ~isfield(opts,'showDELines') || opts.showDELines;   % checkbox (default on)
deBandOn = SHOW_DE_BAND && showLines && isfield(opts,'useDEthreshA') && opts.useDEthreshA && ...
           ~isempty(S.gloFResultsA) && ~isempty(dEcol) && numel(dEcol)==n && ...
           isfinite(threshNeg);
deGrey  = [0.35 0.35 0.35];   % C0b boundary line (dark grey):  threshNeg − dE
deGreyL = [0.62 0.62 0.62];   % C0c boundary line (light grey): threshNeg − dE/2
% ─────────────────────────────────────────────────────────────────────

% The preview and classification share the same input validation and grouping.
excIdx_neg=[]; gapSummary=''; problem='';
if isfinite(threshNeg)
    [excIdx_neg,gapSummary,problem]=areaCandidates(CD,opts,threshNeg);
end

% GLOF indices (if a detection exists for the current threshold): used to
% colour stripes red. All declustered exceedances get grey stripes; those
% that are classified GLOFs are overdrawn red.
glofIdx = [];
if ~isempty(S.gloFResultsA)
    Gd = S.gloFResultsA;
    isG = logical([Gd.isGLOF]);
    glofIdx = [Gd(isG).idx];
end

% Stripe colours (match Tab 9): grey = exceedance, red = GLOF.
stripeGray = [0.65 0.65 0.65];
stripeRed  = [1.00 0.70 0.70];

% Left edge of each stripe = the leftward threshold crossing of the exceedance
% interval containing the event (see leftCrossingIdx); right edge = the event
% (minimum) index. Each stripe therefore spans the whole contiguous dip up to
% its minimum, i.e. [xIdx(leftCross), xIdx(i)].
leftExc = [];
if ~isempty(excIdx_neg)
    leftExc = arrayfun(@(i) leftCrossingIdx(rate, threshNeg, i, opts.mergeRunsA), excIdx_neg(:));
end
leftGlof = [];
if ~isempty(glofIdx)
    leftGlof = arrayfun(@(i) leftCrossingIdx(rate, threshNeg, i, opts.mergeRunsA), glofIdx(:));
end

drawStripes = @(axH) localAreaStripes(axH, xIdx, excIdx_neg, leftExc, ...
                                      glofIdx, leftGlof, stripeGray, stripeRed);

% ── TOP: Area vs ID/Datetime ──
cla(AX.Area,'reset'); hold(AX.Area,'on');
lvl = CD.areaLevel;
if ~isempty(lvl) && numel(lvl) == n
    plot(AX.Area, xIdx, lvl, 'Color',[0.20 0.55 0.35],'LineWidth',0.8, ...
        'DisplayName','Area');
    if ~isempty(excIdx_neg)
        plot(AX.Area, xIdx(excIdx_neg), lvl(excIdx_neg), 'o', ...
            'Color',[0.80 0.20 0.05],'MarkerFaceColor',[1 0.45 0.30], ...
            'MarkerSize',5,'LineWidth',0.6,'HandleVisibility','off');
    end
    legend(AX.Area,'Location','best','FontSize',8);
else
    text(AX.Area,0.5,0.5,'Area unavailable', ...
        'Units','normalized','HorizontalAlignment','center', ...
        'FontSize',10,'Color',[0.55 0.55 0.55]);
end
drawStripes(AX.Area);
hold(AX.Area,'off'); grid(AX.Area,'on');
xlabel(AX.Area,'ID / Datetime','FontSize',9);
ylabel(AX.Area,opts.refLabel,'FontSize',9);
title(AX.Area,'Area vs ID/Datetime');

% ── MIDDLE: dA/dT vs ID/Datetime ──
cla(AX.Rate,'reset'); hold(AX.Rate,'on');
plot(AX.Rate, xIdx, rate, 'Color',[0.30 0.55 0.80],'LineWidth',0.8, ...
    'DisplayName','dA/dT');

% Reference lines (checkboxes): P1, −u*
refSpec = { refLines.p1,      [0.55 0.20 0.70], 'P1'; ...
            refLines.negUStar,[0.10 0.55 0.10], '−u*'};
for ri = 1:2
    rv = refSpec{ri,1};
    if isfinite(rv)
        yline(AX.Rate, rv, '--','Color',refSpec{ri,2},'LineWidth',1.2, ...
            'Label',sprintf('%s = %.4g',refSpec{ri,3},rv), ...
            'LabelHorizontalAlignment','right', ...
            'LabelVerticalAlignment','middle','HandleVisibility','off');
    end
end
% Operative negative threshold
if isfinite(threshNeg)
    yline(AX.Rate, threshNeg,'b-','LineWidth',2.0, ...
        'Label',sprintf('(−) excesses  <  %.4g',threshNeg), ...
        'LabelHorizontalAlignment','left', ...
        'LabelVerticalAlignment','bottom','HandleVisibility','off');
end
% Declustered negative minima (criterion 0)
if ~isempty(excIdx_neg)
    plot(AX.Rate, xIdx(excIdx_neg), rate(excIdx_neg), '^', ...
        'Color',[0.05 0.20 0.80],'MarkerFaceColor',[0.30 0.55 1.00], ...
        'MarkerSize',5,'LineWidth',0.6, ...
        'DisplayName',sprintf('Exc− (%d)', numel(excIdx_neg)));
end
% dE band (middle plot): per-row threshNeg − dE (C0b, dark) and
% threshNeg − dE/2 (C0c, light grey); the upper +dE line completes the band.
if deBandOn
    gd = isfinite(dEcol(:)) & dEcol(:)>=0;
    if any(gd)
        [xs, si] = sort(xIdx(gd));
        eg = dEcol(gd); eg = eg(si);
        plot(AX.Rate, xs, threshNeg - eg, '-', 'Color',deGrey,'LineWidth',0.8, ...
            'DisplayName','threshold − dE (C0b)');
        plot(AX.Rate, xs, threshNeg - eg/2, '-', 'Color',deGreyL,'LineWidth',0.8, ...
            'DisplayName','threshold − dE/2 (C0c)');
        plot(AX.Rate, xs, threshNeg + eg, '-', 'Color',deGrey,'LineWidth',0.8, ...
            'HandleVisibility','off');
    end
end
drawStripes(AX.Rate);
hold(AX.Rate,'off'); grid(AX.Rate,'on');
xlabel(AX.Rate,'ID / Datetime','FontSize',9);
ylabel(AX.Rate,opts.rateLabel,'FontSize',9);
title(AX.Rate, sprintf('dA/dT vs ID/Datetime   (n = %d)', n));
legend(AX.Rate,'Location','best','FontSize',8);

% ── BOTTOM: dA vs dT ──
cla(AX.DADT,'reset'); hold(AX.DADT,'on');
if ~isempty(dV) && numel(dV)==n && ~isempty(dT) && numel(dT)==n
    % Log x-axis requires strictly positive dT
    good = isfinite(dV) & isfinite(dT) & (dT > 0);
    nNonPos = sum(isfinite(dT) & ~(dT > 0));
    if any(good)
        plot(AX.DADT, dT(good), dV(good), '.', ...
            'Color',[0.55 0.60 0.70],'MarkerSize',6, ...
            'DisplayName','all points');
    end
    % Threshold line: dA = threshNeg * dT (dA/dT = threshNeg → dA = threshNeg·dT)
    % Drawn across the positive dT range so it renders on a log x-axis.
    if isfinite(threshNeg) && any(good)
        dtMin = min(dT(good)); dtMax = max(dT(good));
        if dtMin <= 0, dtMin = dtMax/1000; end
        dtSpan = logspace(log10(dtMin), log10(dtMax), 50);
        plot(AX.DADT, dtSpan, threshNeg .* dtSpan, '-', ...
            'Color',[0.05 0.20 0.80],'LineWidth',1.5, ...
            'DisplayName',sprintf('dA = %.4g·dT', threshNeg));
    end
    % dE band (bottom plot): per-row C0b boundary dA=(threshNeg−dE)·dT (dark)
    % and C0c boundary dA=(threshNeg−dE/2)·dT (light); +dE completes the band.
    if deBandOn
        gb = good & isfinite(dEcol(:)) & dEcol(:)>=0;
        if any(gb)
            [ts, si] = sort(dT(gb));
            eg = dEcol(gb); eg = eg(si);
            plot(AX.DADT, ts, (threshNeg - eg).*ts, '-', 'Color',deGrey, ...
                'LineWidth',0.8,'DisplayName','(threshold − dE)·dT (C0b)');
            plot(AX.DADT, ts, (threshNeg - eg/2).*ts, '-', 'Color',deGreyL, ...
                'LineWidth',0.8,'DisplayName','(threshold − dE/2)·dT (C0c)');
            plot(AX.DADT, ts, (threshNeg + eg).*ts, '-', 'Color',deGrey, ...
                'LineWidth',0.8,'HandleVisibility','off');
        end
    end
    if ~isempty(excIdx_neg)
        ge = excIdx_neg(isfinite(dT(excIdx_neg)) & isfinite(dV(excIdx_neg)) & dT(excIdx_neg)>0);
        if ~isempty(ge)
            plot(AX.DADT, dT(ge), dV(ge), 'o', ...
                'Color',[0.05 0.20 0.80],'MarkerFaceColor',[0.30 0.55 1.00], ...
                'MarkerSize',6,'LineWidth',0.6, ...
                'DisplayName',sprintf('Exc− (%d)', numel(ge)));
        end
    end
    set(AX.DADT,'XScale','log');
    legend(AX.DADT,'Location','best','FontSize',8);
    if nNonPos > 0
        title(AX.DADT, sprintf('dA vs dT  (log dT; %d non-positive dT hidden)', nNonPos));
    else
        title(AX.DADT,'dA vs dT  (log dT)');
    end
else
    set(AX.DADT,'XScale','linear');
    text(AX.DADT,0.5,0.5,'Area change or time step unavailable', ...
        'Units','normalized','HorizontalAlignment','center', ...
        'FontSize',10,'Color',[0.55 0.55 0.55]);
    title(AX.DADT,'dA vs dT');
end
hold(AX.DADT,'off'); grid(AX.DADT,'on');
xlabel(AX.DADT,['dT (' opts.areaUnits.time ')'],'FontSize',9);
ylabel(AX.DADT,['dA (' opts.areaUnits.change ')'],'FontSize',9);

% ── Declustered exceedances text report (criterion 0) ──
if ~isempty(problem)
    AX.Rpt.Value={problem};
    return;
end
if isempty(excIdx_neg) || ~isfinite(threshNeg)
    if isfinite(threshNeg), AX.Rpt.Value={gapSummary;'No negative exceedances.'}; return; end
    AX.Rpt.Value = {'Declustered minima appear after a negative threshold is applied.'};
    return;
end
e = sort(excIdx_neg(:)); nE = numel(e);
[idsE,dtVecE]=idDateVectors(CD);
L = {};
L{end+1} = gapSummary;
L{end+1} = opts.areaUnits.note;
L{end+1} = sprintf('  (−) threshold = %.4g', threshNeg);
L{end+1} = repmat('─',1,80);
L{end+1} = sprintf('%-10s  %-19s  %-12s  %-12s  %-10s  %-10s', ...
    'ID','Datetime','Area','dA/dT','dA','dT');
L{end+1} = repmat('─',1,80);
for ki = 1:nE
    ii = e(ki);
    [idStr,dtDate]=fmtIDDate(idsE,dtVecE,ii);
    arStr=optionalNumber(CD.areaLevel,ii,'%.5g');
    dvStr=optionalNumber(CD.deltaVal,ii,'%.5g');
    dtStr=optionalNumber(CD.deltaT,ii,'%.4g');
    L{end+1} = sprintf('%-10s  %-19s  %-12s  %-12s  %-10s  %-10s', ...
        idStr, dtDate, arStr, sprintf('%+.5g',rate(ii)), dvStr, dtStr);
end
AX.Rpt.Value = L;
end

%% =======================================================================
%% Tab 10 bands from the preceding crossing to the cluster minimum
function localAreaStripes(axH, xIdx, excIdx, leftExc, glofIdx, leftGlof, cGray, cRed)
% Each vertical band on axH extends from the preceding
% threshold crossing to the sample at the cluster minimum.
% Grey bands mark declustered exceedances. Red bands mark classified GLOFs.
% The bands use the vertical limits of the plotted series.

if isempty(excIdx) && isempty(glofIdx), return; end
yl  = ylim(axH);
ylo = yl(1); yhi = yl(2);

% Grey stripes for all declustered exceedances
for k = 1:numel(excIdx)
    i  = excIdx(k);
    if k <= numel(leftExc), lc = leftExc(k); else, lc = max(1,i-1); end
    x0 = xIdx(lc);  x1 = xIdx(i);
    shadeInterval(axH, [x0 x1 x1 x0], [ylo ylo yhi yhi], cGray, ...
        'FaceAlpha',0.30,'EdgeColor','none','HandleVisibility','off');
end
% Red stripes for classified GLOFs (drawn on top of grey)
for k = 1:numel(glofIdx)
    i  = glofIdx(k);
    if k <= numel(leftGlof), lc = leftGlof(k); else, lc = max(1,i-1); end
    x0 = xIdx(lc);  x1 = xIdx(i);
    shadeInterval(axH, [x0 x1 x1 x0], [ylo ylo yhi yhi], cRed, ...
        'FaceAlpha',0.45,'EdgeColor','none','HandleVisibility','off');
end
% The bands preserve the plotted data limits.
ylim(axH, [ylo yhi]);
end

%% =======================================================================
%% TAB 10 (dA/dT) GLOF REPORT TEXT
function L = buildGLOFReportA(G, threshNeg, stsi, dAEcol, dEcol, useDEthresh, opts)
if nargin < 4 || isempty(dAEcol),     dAEcol = '(none)'; end
if nargin < 5 || isempty(dEcol),      dEcol  = '(none)'; end
if nargin < 6 || isempty(useDEthresh),useDEthresh = false; end
nAll  = numel(G);
nC0b  = ternary(nAll>0, sum([G.passC0b]), 0);
nC0c  = ternary(nAll>0, sum([G.passC0c]), 0);
nC1   = ternary(nAll>0, sum([G.passC1]), 0);
nC2   = ternary(nAll>0, sum([G.passC2]), 0);
nGLOF = ternary(nAll>0, sum([G.isGLOF]), 0);
nPot  = ternary(nAll>0, sum([G.isPotential]), 0);
% Tiered significance (per the interpretation of the criteria):
%   C0            → significant area change
%   C0 & C1       → significant area REDUCTION (dA beyond its area error)
nSig     = nAll;                                    % all declustered = C0
nSigRed  = ternary(nAll>0, sum([G.passC1]), 0);     % C0 & C1
L = {};
L{end+1} = '══════════════════════════════════════════';
L{end+1} = sprintf('  dA/dT RESULTS:  %d GLOF + %d potential', nGLOF, nPot);
L{end+1} = '══════════════════════════════════════════';
L{end+1} = sprintf('  (−) threshold   = %.4g', threshNeg);
L{end+1} = opts.areaUnits.note;
L{end+1} = ['  Gap             : ' areaGapLabel(opts)];
L{end+1} = '  Crit 0          : dA/dT < threshold  (declustered)';
L{end+1} = sprintf('  Crit 1          : |dA| > dA_Error     [%s]', dAEcol);
L{end+1} = sprintf('  Crit 2          : 0 < dT < STSI (%.4g %s)', stsi,opts.areaUnits.time);
if useDEthresh
    L{end+1} = sprintf('  Crit 0b (GLOF)  : dA/dT < thr − dA/dT_Error   [%s]', dEcol);
    L{end+1} = '  Crit 0c (poten.): thr−err ≤ dA/dT < thr−err/2';
end
L{end+1} = '';
L{end+1} = '  ── Tiered counts ──';
L{end+1} = sprintf('  Significant area changes    (C0)      : %d', nSig);
L{end+1} = sprintf('  Significant area reductions  (C0&C1)  : %d', nSigRed);
L{end+1} = sprintf('  Reliable-rate reductions (C0&C1&C2)   : %d', ternary(nAll>0,sum([G.passC1]&[G.passC2]),0));
if useDEthresh
    L{end+1} = sprintf('   …passing C0b (<thr−err)     : %d', nC0b);
    L{end+1} = sprintf('   …passing C0c (band)         : %d', nC0c);
    L{end+1} = sprintf('  GLOFs      (C0b & C1 & C2)   : %d', nGLOF);
    L{end+1} = sprintf('  Potential  (C0c & C1 & C2)   : %d', nPot);
else
    L{end+1} = sprintf('  GLOFs (C0 & C1 & C2)         : %d', nGLOF);
end
L{end+1} = '';
% Conditions that preclude classification.
if stsi <= 0
    L{end+1} = '  ⚠ STSI ≤ 0: criterion 2 (dT < STSI) can never pass.';
    L{end+1} = '    STSI must be positive and use the same units as dT.';
    L{end+1} = '';
end
if strcmp(dAEcol,'(none)')
    L{end+1} = '  ⚠ No dA_Error column selected: C1 (|dA|>dA_Error) cannot pass.';
    L{end+1} = '    Area significance requires the dA_Error column.';
    L{end+1} = '';
elseif nAll>0 && nC1==0
    L{end+1} = '  ⚠ No minimum met the area-change criterion |dA| > dA_Error.';
    L{end+1} = '';
end
% Per-event detail (high-confidence GLOFs and potential GLOFs)
gi = 0;
for k = 1:nAll
    if ~(G(k).isGLOF || G(k).isPotential), continue; end
    gi = gi + 1;
    if G(k).isGLOF
        L{end+1} = sprintf('── GLOF %d  [high confidence] ───────────────', gi);
    else
        L{end+1} = sprintf('── GLOF %d  [potential] ───────────', gi);
    end
    L{end+1} = sprintf('  ID          : %s', fmtX(G(k).idVal));
    if ~isnat(G(k).dtVal)
        L{end+1} = sprintf('  Date        : %s', fmtDateTime(G(k).dtVal));
    end
    L{end+1} = sprintf('  dA/dT (min) : %+.5g', G(k).rate);
    L{end+1} = sprintf('  dA          : %+.5g', G(k).dA);
    L{end+1} = sprintf('  dA_Error    : %.5g   (|dA| > dA_Error → C1)', G(k).dAE);
    if useDEthresh
        L{end+1} = sprintf('  dA/dT_Error : %.5g   (rate tiers C0b/C0c)', G(k).dE);
    end
    L{end+1} = sprintf('  dT          : %.4g  (< %.4g)', G(k).dT, stsi);
    if isfinite(G(k).area)
        L{end+1} = sprintf('  Area        : %.5g', G(k).area);
    end
    L{end+1} = '';
end

% Aggregate statistics over high-confidence GLOFs
if nGLOF > 0
    isG  = logical([G.isGLOF]);
    rts  = [G(isG).rate];
    dAs  = [G(isG).dA];
    dTs  = [G(isG).dT];
    L{end+1} = '── GLOF statistics (high confidence) ───────';
    L{end+1} = sprintf('  dA/dT (min) : mean %+.4g  min %+.4g', mean(rts), min(rts));
    L{end+1} = sprintf('  |dA|        : mean %.4g  max %.4g', mean(abs(dAs)), max(abs(dAs)));
    L{end+1} = sprintf('  dT          : mean %.4g  min %.4g', mean(dTs), min(dTs));
end
% Aggregate statistics over potential GLOFs
if nPot > 0
    isP  = logical([G.isPotential]);
    rtsP = [G(isP).rate];
    dAsP = [G(isP).dA];
    dTsP = [G(isP).dT];
    L{end+1} = '── Potential-GLOF statistics ───────────────';
    L{end+1} = sprintf('  dA/dT (min) : mean %+.4g  min %+.4g', mean(rtsP), min(rtsP));
    L{end+1} = sprintf('  |dA|        : mean %.4g  max %.4g', mean(abs(dAsP)), max(abs(dAsP)));
    L{end+1} = sprintf('  dT          : mean %.4g  min %.4g', mean(dTsP), min(dTsP));
end

% Full candidate table
% C0  = declustered exceedance (true for every row listed here, by definition)
% C0b = dA/dT < threshold − dA/dT_Error     (high-confidence GLOF zone)
% C0c = thr−err ≤ dA/dT < thr−err/2          (potential-GLOF zone)
% C1  = |dA| > dA_Error      C2 = dT < STSI
L{end+1} = '';
L{end+1} = '── All declustered minima (criterion 0) ────';
L{end+1} = '   Class: GLOF=C0b&C1&C2  poten=C0c&C1&C2   (✓ pass / · fail)';
L{end+1} = sprintf('  %-9s %-12s %-8s %-6s %-6s %-3s %-4s %-4s %-3s %-3s %-6s', ...
    'ID','Date','dA/dT','dA','dT','C0','C0b','C0c','C1','C2','Class');
L{end+1} = repmat('─',1,82);
chk = @(b) ternary(logical(b),'✓','·');
for k = 1:nAll
    if     G(k).isGLOF,      cls = 'GLOF';
    elseif G(k).isPotential, cls = 'poten';
    else,                    cls = ' –';
    end
    dAs  = ternary(isfinite(G(k).dA), sprintf('%.4g',G(k).dA), '  –  ');
    dTs  = ternary(isfinite(G(k).dT), sprintf('%.4g',G(k).dT), '  –  ');
    dtS  = ternary(~isnat(G(k).dtVal), fmtDateTime(G(k).dtVal), '   –   ');
    % C0b / C0c only meaningful when the dE-threshold option is on
    if useDEthresh
        c0bS = chk(G(k).passC0b);
        c0cS = chk(G(k).passC0c);
    else
        c0bS = ' –'; c0cS = ' –';
    end
    L{end+1} = sprintf('  %-9s %-12s %-8.4g %-6s %-6s %-3s %-4s %-4s %-3s %-3s %-6s', ...
        fmtX(G(k).idVal), dtS, G(k).rate, dAs, dTs, ...
        chk(true), c0bS, c0cS, chk(G(k).passC1), chk(G(k).passC2), cls);
end
L{end+1} = '══════════════════════════════════════════';
end

function plotBodyFits(BF, AX)
% Tab 6 shows PDF and CDF overlays, P-P plots and information criteria.
% Tab 7 shows Q-Q plots and tail diagnostics.

if isempty(BF), return; end

xBody = BF.xBody;
n     = numel(xBody);
nD    = numel(BF.distNames);
iBest = BF.bestIdx;

% Colour palette — one colour per distribution
clrs = lines(max(nD,1));

% X grid for smooth curves (padded beyond data range)
xMn = min(xBody); xMx = max(xBody);
pad = 0.18*(xMx - xMn);
xG  = linspace(xMn - pad, xMx + pad, 800);

% Empirical CDF and sorted data
[f_ecdf, x_ecdf] = ecdf(xBody);
sortedBody = sort(xBody);
pp = ((1:n)' - 0.375) / (n + 0.25);  % Blom plotting positions

% ─────────────────────────────────────────────────────────────────
% Tab 6: PDF overlay
% ─────────────────────────────────────────────────────────────────
cla(AX.BodyPDF);
histogram(AX.BodyPDF, xBody, 'Normalization','pdf', ...
    'FaceColor',[0.87 0.92 0.96],'EdgeColor',[0.55 0.65 0.75], ...
    'DisplayName','Data');
hold(AX.BodyPDF,'on');
for d = 1:nD
    if ~isfinite(BF.logL(d)) || isempty(BF.pdfFuncs{d}), continue; end
    try
        yp = real(BF.pdfFuncs{d}(xG));
        yp(~isfinite(yp)) = NaN;
        lw = 1.2 + 1.3*(d==iBest);
        ls = '-';  if d~=iBest, ls = '--'; end
        plot(AX.BodyPDF, xG, yp, ls, 'Color',clrs(d,:), 'LineWidth',lw, ...
            'DisplayName', BF.distNames{d});
    catch; end
end
% Threshold markers: u* (body edge) and PDF-u* (body-fit departure).
% xBody is in body coordinates: signed for positive/negative modes (the
% body sits on one side of 0), magnitude for abs mode. Map accordingly.
if isfield(BF,'uBest') && isfinite(BF.uBest)
    bodyIsNeg = any(xBody < 0) && all(xBody <= 0);
    uX = ternary(bodyIsNeg, -BF.uBest, BF.uBest);
    xline(AX.BodyPDF, uX, 'b--', sprintf('u*=%.4g',BF.uBest), ...
        'LabelVerticalAlignment','top','LineWidth',1.4,'HandleVisibility','off');
    if isfield(BF,'pdfUStar') && isfinite(BF.pdfUStar)
        pX = ternary(bodyIsNeg, -BF.pdfUStar, BF.pdfUStar);
        xline(AX.BodyPDF, pX, '-.', sprintf('PDF-u*=%.4g',BF.pdfUStar), ...
            'Color',[0.00 0.55 0.20],'LineWidth',1.4, ...
            'LabelVerticalAlignment','bottom','HandleVisibility','off');
    end
end
hold(AX.BodyPDF,'off');
grid(AX.BodyPDF,'on');
xlabel(AX.BodyPDF,'x');  ylabel(AX.BodyPDF,'PDF');
title(AX.BodyPDF, sprintf('Body data: PDFs compared  (best BIC: %s)', BF.bestName));
legend(AX.BodyPDF,'Location','northeast','FontSize',8);

% ─────────────────────────────────────────────────────────────────
% Tab 6: ECDF vs CDFs
% ─────────────────────────────────────────────────────────────────
cla(AX.BodyCDF);
stairs(AX.BodyCDF, x_ecdf, f_ecdf, 'k-', 'LineWidth',1.8, 'DisplayName','ECDF');
hold(AX.BodyCDF,'on');
for d = 1:nD
    if ~isfinite(BF.logL(d)) || isempty(BF.cdfFuncs{d}), continue; end
    try
        yc = real(BF.cdfFuncs{d}(xG));
        yc(~isfinite(yc)) = NaN;
        lw = 1.2 + 1.3*(d==iBest);
        ls = '-';  if d~=iBest, ls = '--'; end
        plot(AX.BodyCDF, xG, yc, ls, 'Color',clrs(d,:), 'LineWidth',lw, ...
            'DisplayName', BF.distNames{d});
    catch; end
end
hold(AX.BodyCDF,'off');
grid(AX.BodyCDF,'on');
xlabel(AX.BodyCDF,'x');  ylabel(AX.BodyCDF,'F(x)');
title(AX.BodyCDF,'ECDF vs fitted CDFs');
legend(AX.BodyCDF,'Location','southeast','FontSize',8);

% ─────────────────────────────────────────────────────────────────
% Tab 6: P-P plot for best BIC model
% ─────────────────────────────────────────────────────────────────
cla(AX.BodyPP);
if ~isempty(BF.cdfFuncs{iBest}) && isfinite(BF.logL(iBest))
    try
        Fh = real(BF.cdfFuncs{iBest}(sortedBody));
        Fh = min(max(Fh,0),1);
        plot(AX.BodyPP, pp, Fh, '.', 'Color',clrs(iBest,:), 'MarkerSize',5);
        hold(AX.BodyPP,'on');
        plot(AX.BodyPP, [0 1],[0 1],'k-','LineWidth',1.4);
        hold(AX.BodyPP,'off');
    catch; end
end
axis(AX.BodyPP,[0 1 0 1]);
grid(AX.BodyPP,'on');
xlabel(AX.BodyPP,'Empirical p'); ylabel(AX.BodyPP,'Model F(x)');
title(AX.BodyPP, sprintf('P-P plot: %s', BF.bestName),'FontSize',9);

% ─────────────────────────────────────────────────────────────────
% Tab 6: AIC / BIC comparison bar chart
% ─────────────────────────────────────────────────────────────────
cla(AX.BodyAIC);
vIdx = find(isfinite(BF.AIC));
if ~isempty(vIdx)
    xp = 1:numel(vIdx);
    bar(AX.BodyAIC, xp-0.2, BF.AIC(vIdx), 0.36, 'FaceColor',[0.25 0.50 0.80],'DisplayName','AIC');
    hold(AX.BodyAIC,'on');
    bar(AX.BodyAIC, xp+0.2, BF.BIC(vIdx), 0.36, 'FaceColor',[0.85 0.42 0.18],'DisplayName','BIC');
    hold(AX.BodyAIC,'off');
    set(AX.BodyAIC,'XTick',xp,'XTickLabel',BF.distNames(vIdx), ...
        'XTickLabelRotation',28,'FontSize',8);
    grid(AX.BodyAIC,'on');
    legend(AX.BodyAIC,'Location','northwest','FontSize',8);
    title(AX.BodyAIC,'AIC / BIC comparison  (lower = better)');
end

% ─────────────────────────────────────────────────────────────────
% Tab 6: text report
% ─────────────────────────────────────────────────────────────────
AX.BodyRpt.Value = build_body_report(BF);

% ─────────────────────────────────────────────────────────────────
% Tab 7 uses two columns and three rows for six fitted distributions.
% Only successful fits occupy cells. A final unpaired plot spans both columns.
qqGrid = AX.BodyQQPane;
delete(qqGrid.Children);
fitIdx = find(isfinite(BF.logL(:)) & ~cellfun(@isempty,BF.quantFuncs(:)));
nPlots = numel(fitIdx);
nCols = min(2,max(1,nPlots));
nRows = max(1,ceil(nPlots/nCols));
qqGrid.ColumnWidth = repmat({'1x'},1,nCols);
qqGrid.RowHeight = repmat({'1x'},1,nRows);
for qi = 1:nPlots
    d = fitIdx(qi);
    ax = uiaxes(qqGrid,'Tag','BodyQQ');
    ax.Layout.Row = ceil(qi/nCols);
    if qi == nPlots && mod(nPlots,nCols) ~= 0
        ax.Layout.Column = [1 nCols];
    else
        ax.Layout.Column = mod(qi-1,nCols)+1;
    end
    try
        QF  = BF.quantFuncs{d};
        tQ  = real(QF(pp));
        tQ(~isfinite(tQ)) = NaN;
        lim = [min([tQ;sortedBody],[],'all','omitnan'), ...
               max([tQ;sortedBody],[],'all','omitnan')];
        plot(ax, tQ, sortedBody, '.', 'Color',clrs(d,:), 'MarkerSize',4);
        hold(ax,'on');
        if isfinite(lim(1)) && isfinite(lim(2)) && lim(2)>lim(1)
            plot(ax, lim, lim, 'k-', 'LineWidth',1.2);
        end
        hold(ax,'off');
    catch; end
    grid(ax,'on');
    title(ax, sprintf('Q-Q: %s', BF.distNames{d}), 'FontSize',8.5);
    xlabel(ax,'Theory','FontSize',7.5);
    ylabel(ax,'Data','FontSize',7.5);
    ax.FontSize = 8;
end

% ─────────────────────────────────────────────────────────────────
% Tab 7: Right-tail survival  P(X > x)  log scale
% ─────────────────────────────────────────────────────────────────
cla(AX.BodySurv);
surv_emp = 1 - f_ecdf;
med_x    = median(xBody);
msk_r    = x_ecdf > med_x & surv_emp > 0;
if any(msk_r)
    semilogy(AX.BodySurv, x_ecdf(msk_r), surv_emp(msk_r), 'k.', ...
        'MarkerSize',6,'DisplayName','Empirical');
    hold(AX.BodySurv,'on');
    xR = linspace(med_x, max(xBody), 400);
    for d = 1:nD
        if ~isfinite(BF.logL(d)) || isempty(BF.cdfFuncs{d}), continue; end
        try
            sv = max(real(1 - BF.cdfFuncs{d}(xR)), 1e-10);
            lw = 1.0 + 1.2*(d==iBest);
            semilogy(AX.BodySurv, xR, sv, 'Color',clrs(d,:), 'LineWidth',lw, ...
                'DisplayName',BF.distNames{d});
        catch; end
    end
    hold(AX.BodySurv,'off');
end
grid(AX.BodySurv,'on');
xlabel(AX.BodySurv,'x');  ylabel(AX.BodySurv,'P(X > x)');
title(AX.BodySurv,'Right-tail survival  P(X > x)  [log scale]','FontSize',9);
legend(AX.BodySurv,'Location','southwest','FontSize',7);

% ─────────────────────────────────────────────────────────────────
% Tab 7: Left-tail CDF  P(X < x)  log scale
% ─────────────────────────────────────────────────────────────────
cla(AX.BodySurvLeft);
msk_l = x_ecdf < med_x & f_ecdf > 0;
if any(msk_l)
    semilogy(AX.BodySurvLeft, x_ecdf(msk_l), f_ecdf(msk_l), 'k.', ...
        'MarkerSize',6,'DisplayName','Empirical');
    hold(AX.BodySurvLeft,'on');
    xL = linspace(min(xBody), med_x, 400);
    for d = 1:nD
        if ~isfinite(BF.logL(d)) || isempty(BF.cdfFuncs{d}), continue; end
        try
            lc = max(real(BF.cdfFuncs{d}(xL)), 1e-10);
            lw = 1.0 + 1.2*(d==iBest);
            semilogy(AX.BodySurvLeft, xL, lc, 'Color',clrs(d,:), 'LineWidth',lw, ...
                'DisplayName',BF.distNames{d});
        catch; end
    end
    hold(AX.BodySurvLeft,'off');
end
grid(AX.BodySurvLeft,'on');
xlabel(AX.BodySurvLeft,'x');  ylabel(AX.BodySurvLeft,'P(X < x)');
title(AX.BodySurvLeft,'Left-tail CDF  P(X < x)  [log scale]','FontSize',9);
legend(AX.BodySurvLeft,'Location','northeast','FontSize',7);

% ─────────────────────────────────────────────────────────────────
% Body-fit summaries in Tabs 6 and 8.
% ─────────────────────────────────────────────────────────────────
rpt = build_body_report(BF);
AX.BodyRpt.Value     = rpt;
AX.BodyRptTab6.Value = rpt;
end

%% =======================================================================
%% BODY FIT REPORT TEXT
function L = build_body_report(BF)
n = numel(BF.xBody);
L = {};
L{end+1} = '══════════════════════════════════════';
L{end+1} = '  BODY DISTRIBUTION FIT REPORT';
L{end+1} = '══════════════════════════════════════';
L{end+1} = sprintf('  n body = %d   |   models tested = %d', n, numel(BF.distNames));
L{end+1} = '';
L{end+1} = '── Model comparison (ranked by BIC) ──';
L{end+1} = sprintf('  %-14s  %7s  %7s  %7s', 'Model','logL','AIC','BIC');
L{end+1} = sprintf('  %-14s  %7s  %7s  %7s','──────────────','───────','───────','───────');
for ki = 1:numel(BF.rankOrder)
    d = BF.rankOrder(ki);
    if ~isfinite(BF.logL(d)), continue; end
    mk = '  '; if ki==1, mk = ' ★'; end
    L{end+1} = sprintf('  %-14s  %7.1f  %7.1f  %7.1f%s', ...
        BF.distNames{d}, BF.logL(d), BF.AIC(d), BF.BIC(d), mk);
end
L{end+1} = '';
L{end+1} = sprintf('  Best (BIC): %s', BF.bestName);
L{end+1} = '';
L{end+1} = '── Parameters: best model ────────────';
try
    p = BF.params{BF.bestIdx};
    if isstruct(p)
        fn = fieldnames(p);
        for fi = 1:numel(fn)
            v = p.(fn{fi});
            if isnumeric(v) && isscalar(v)
                L{end+1} = sprintf('  %-10s = %.6g', fn{fi}, v);
            end
        end
    elseif isnumeric(p)
        L{end+1} = sprintf('  sigma      = %.6g', p);
    else
        for pi = 1:numel(p.ParameterNames)
            L{end+1} = sprintf('  %-10s = %.6g', p.ParameterNames{pi}, p.ParameterValues(pi));
        end
    end
catch; L{end+1} = '  (parameters unavailable)'; end
L{end+1} = '';
L{end+1} = '── All model parameters ──────────────';
for ki = 1:numel(BF.rankOrder)
    d = BF.rankOrder(ki);
    if ~isfinite(BF.logL(d)), continue; end
    L{end+1} = sprintf('  %s:', BF.distNames{d});
    try
        p = BF.params{d};
        if isstruct(p)
            fn = fieldnames(p);
            for fi = 1:numel(fn)
                v = p.(fn{fi});
                if isnumeric(v) && isscalar(v)
                    L{end+1} = sprintf('    %-8s= %.5g', fn{fi}, v);
                end
            end
        elseif isnumeric(p)
            L{end+1} = sprintf('    sigma   = %.5g', p);
        else
            for pi = 1:numel(p.ParameterNames)
                L{end+1} = sprintf('    %-8s= %.5g', p.ParameterNames{pi}, p.ParameterValues(pi));
            end
        end
    catch; end
end
L{end+1} = '';
L{end+1} = '── Glossary ──────────────────────────';
L{end+1} = '  AIC  Akaike IC  (lower = better)';
L{end+1} = '  BIC  Bayesian IC (lower = better;';
L{end+1} = '       stronger complexity penalty)';
L{end+1} = '  logL log-likelihood at MLE params';
L{end+1} = '  mu   location parameter';
L{end+1} = '  sigma scale parameter';
L{end+1} = '  nu   degrees of freedom (t-family)';
L{end+1} = '  a    Azzalini skew parameter';
L{end+1} = '  b    Laplace scale (= MAD from median)';
L{end+1} = '  L,U  truncation bounds (TruncatedT)';
L{end+1} = '══════════════════════════════════════';
L = cellstr(L);
end
function txt = buildSummaryText(R, x, bodyFits, opts, levelCol, dLdtCol, filePath)
nl = newline;

switch lower(opts.tailMode)
    case 'abs';      ax = abs(x);
    case 'negative'; ax = abs(x(x < 0));   % magnitudes of negative events
    otherwise;       ax = x(x > 0);
end

% ---- Descriptive stats ----
xValid = x(isfinite(x));
n  = numel(xValid);
mn = mean(xValid);
sd = std(xValid);
sk = skewness(xValid);
ku = kurtosis(xValid);
p05  = prctile(xValid, 5);   p25  = prctile(xValid,25);
p50  = prctile(xValid,50);   p75  = prctile(xValid,75);
p95  = prctile(xValid,95);   p99  = prctile(xValid,99);
p2_5 = prctile(xValid, 2.5); p97_5= prctile(xValid,97.5);

% Tail Weight Ratios
iqr_s   = p75 - p25;
twr_s   = ternary(iqr_s > 0, (p97_5 - p2_5) / iqr_s, NaN);
twr_r   = ternary((p75-p50) > 0, (p97_5 - p50) / (p75 - p50), NaN);
twr_l   = ternary((p50-p25) > 0, (p50 - p2_5) / (p50 - p25), NaN);

L = {};
L{end+1} = '╔══════════════════════════════════════════════════════════╗';
L{end+1} = '║        POT / GPD ANALYSIS  –  FULL SUMMARY REPORT        ║';
L{end+1} = '╚══════════════════════════════════════════════════════════╝';
L{end+1} = '';
L{end+1} = sprintf('File      : %s', char(filePath));
L{end+1} = sprintf('Column    : %s   (%s: %s)', char(dLdtCol), opts.refLabel, char(levelCol));
L{end+1} = sprintf('Dataset   : %s   |  Rate variable: %s', upper(opts.datasetMode), opts.rateLabel);
L{end+1} = sprintf('Tail mode : %s', char(opts.tailMode));
if isfield(opts,'areaUnits'), L{end+1}=opts.areaUnits.note; end
L{end+1} = sprintf('Run date  : %s', char(datetime('now','Format','yyyy-MM-dd HH:mm')));
L{end+1} = '';
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = sprintf('  SECTION 1 — DESCRIPTIVE STATISTICS (raw %s)', opts.rateLabel);
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = sprintf('  N               = %d', n);
L{end+1} = sprintf('  Mean            = %+.6g', mn);
L{end+1} = sprintf('  Std Dev         = %.6g', sd);
L{end+1} = sprintf('  Skewness        = %+.4f', sk);
L{end+1} = sprintf('  Excess Kurtosis = %+.4f', ku-3);
L{end+1} = '';
L{end+1} = '  Crow–Siddiqui (CS) kurtosis:';
L{end+1} = '  CS = (P97.5−P2.5)/(P75−P25)  |  Excess CS = CS − 2.91';
L{end+1} = '  Normal reference: CS = 2.91, Excess CS = 0';
L{end+1} = sprintf('  CS kurtosis (full)  = %.4f  %s', twr_s, twr_label(twr_s));
L{end+1} = sprintf('  Excess CS   (full)  = %+.4f', twr_s - 2.91);
L{end+1} = sprintf('  CS kurtosis (right) = %.4f  %s', twr_r, twr_label(twr_r));
L{end+1} = sprintf('  Excess CS   (right) = %+.4f', twr_r - 2.91);
L{end+1} = sprintf('  CS kurtosis (left)  = %.4f  %s', twr_l, twr_label(twr_l));
L{end+1} = sprintf('  Excess CS   (left)  = %+.4f', twr_l - 2.91);
L{end+1} = twr_asymmetry(twr_r, twr_l);
L{end+1} = sprintf('  Min / Max       = %.6g  /  %.6g', min(xValid), max(xValid));
L{end+1} = sprintf('  p5  / p25       = %.6g  /  %.6g', p05, p25);
L{end+1} = sprintf('  p50 (median)    = %.6g', p50);
L{end+1} = sprintf('  p75 / p95       = %.6g  /  %.6g', p75, p95);
L{end+1} = sprintf('  p99             = %.6g', p99);
L{end+1} = '';

% ---- Threshold info ----
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = '  SECTION 2 — THRESHOLD SELECTION';
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = sprintf('  Threshold grid  : u ∈ [%.5g, %.5g],  step=%.5g,  N_grid=%d', ...
    opts.uMin, opts.uMax, opts.uStep, numel(R.uVec));
L{end+1} = sprintf('  Declustering    : %s  (gap=%d samples)', ...
    onoff(opts.doDecluster), opts.gapSamples);
L{end+1} = sprintf('  Composite weights: w_BIC=%.2f  w_AD=%.2f  w_MRL=%.2f  w_xi=%.2f', ...
    opts.wBIC, opts.wAD, opts.wMRL, opts.wXi);
L{end+1} = '';
L{end+1} = sprintf('  ► SELECTED THRESHOLD  u* = %.6g', R.uBest);
L=appendFitNotices(L,R,false);
L{end+1} = sprintf('    Selection reason : %s', R.selectionReason);
L{end+1} = sprintf('    Composite score  : %.4f  (at u*)', ...
    R.composite(R.iBest));
L{end+1} = sprintf('    MRL R² at u*     : %.4f', R.mrlLinearity(R.iBest));
if isfinite(R.adP(R.iBest))
    L{end+1} = sprintf('    AD p-value at u* : %.4f', R.adP(R.iBest));
end
L{end+1} = sprintf('    AIC at u*        : %.4f', R.AIC(R.iBest));
L{end+1} = sprintf('    BIC at u*        : %.4f', R.BIC(R.iBest));
L{end+1} = '';
% PDF-u*: data-driven threshold where the best body PDF departs from data
if ~isempty(bodyFits) && isfield(bodyFits,'pdfUStar') && isfinite(bodyFits.pdfUStar)
    L{end+1} = sprintf('  ► PDF-u* (body-fit departure) = %.6g', bodyFits.pdfUStar);
    L{end+1} = sprintf('    Best body PDF    : %s', bodyFits.bestName);
    L{end+1} = '    Three consecutive bins with a sustained log-density departure are required.';
    L{end+1} = '    Without a resolved departure, PDF-u* defaults to u*.';
    if isfinite(R.uBest) && R.uBest ~= 0
        L{end+1} = sprintf('    PDF-u* / u*      : %.3f', bodyFits.pdfUStar / R.uBest);
    end
    L{end+1} = '';
end
L{end+1} = '  Candidate thresholds compared:';
L{end+1} = sprintf('    Best-by-BIC alone      : u = %.5g', R.uVec(R.iBestBIC));
L{end+1} = sprintf('    Best composite score   : u = %.5g', R.uVec(R.iBestComposite));
if isfinite(R.iStrict)
    L{end+1} = sprintf('    Strict EVT (xi-stable) : u = %.5g', R.uVec(R.iStrict));
end
if ~isnan(R.iLoose)
    L{end+1} = sprintf('    Loose stability        : u = %.5g', R.uVec(R.iLoose));
end
L{end+1} = '';

% ---- Tail GPD fit ----
xi   = R.bestFit.xi;
beta = R.bestFit.beta;
n_tail = numel(R.yBest);

L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = '  SECTION 3 — TAIL MODEL  (GPD / Pareto-type)';
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = sprintf('  Fitted distribution : Generalised Pareto (GPD)');
L{end+1} = sprintf('  GPD shape  ξ (xi)  = %+.6f', xi);
L{end+1} = sprintf('  GPD scale  β (beta) = %.6f', beta);
L{end+1} = sprintf('  n exceedances (decl): %d', n_tail);
L{end+1}=sprintf('  Exceedance fraction (%s tail) = %.6f',char(opts.tailMode),R.pExceed_uBest);
L{end+1} = '';
if xi > 0
    L{end+1} = '  Tail type : HEAVY-TAILED (Fréchet domain, xi > 0)';
    L{end+1} = sprintf('  Finite mean condition : xi < 1  → %s', ternary(xi<1,'YES','NO (xi≥1, heavy)'));
elseif xi < -0.01
    L{end+1} = '  Tail type : BOUNDED UPPER TAIL (Weibull domain, xi < 0)';
    L{end+1} = sprintf('  Upper bound estimate  : u + beta/|xi| = %.5g', R.uBest + beta/abs(xi));
else
    L{end+1} = '  Tail type : EXPONENTIAL TAIL (Gumbel domain, xi ≈ 0)';
end
L{end+1} = '';

% Exceedance probability table
switch lower(opts.tailMode)
    case 'negative'
        tabLabel1 = 'v (|rate|, neg)'; tabLabel2 = 'P(rate<-v)';
    case 'positive'
        tabLabel1 = 'v (rate, pos)';   tabLabel2 = 'P(rate>v)';
    otherwise
        tabLabel1 = 'v (|rate|)';       tabLabel2 = 'P(|rate|>v)';
end
L{end+1} = '  Exceedance probability table (unconditional):';
L{end+1} = sprintf('  %-18s  %-18s  %-18s', tabLabel1, tabLabel2, 'Return period');
L{end+1} = sprintf('  %-18s  %-18s  %-18s', '--------------', '-----------', '-------------');
axPos = ax;
vTable = [R.uBest*[1.1 1.5 2 3], prctile(axPos,99), prctile(axPos,99.9)];
vTable = unique(vTable(vTable > R.uBest));
for vi = 1:numel(vTable)
    vv    = vTable(vi);
    yy    = vv - R.uBest;
    pcond = gpSurvival(yy, xi, beta);
    punc  = R.pExceed_uBest * pcond;
    L{end+1} = sprintf('  %-18.5g  %-18.4g  %-18.1f', vv, punc, 1/punc);
end
L{end+1} = '';

% ---- Body distribution fits ----
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = '  SECTION 4 — BODY DISTRIBUTION FITS  (X ≤ u*)';
L{end+1} = '──────────────────────────────────────────────────────────';
if isempty(bodyFits)
    L{end+1} = '  Body fitting not available.';
else
    n_body = numel(bodyFits.xBody);
    L{end+1} = sprintf('  Body sample size: %d observations', n_body);
    L{end+1} = '';
    L{end+1} = sprintf('  %-20s  %8s  %8s  %8s', 'Distribution','AIC','BIC','Rank');
    L{end+1} = sprintf('  %-20s  %8s  %8s  %8s', '------------','---','---','----');
    for k = 1:numel(bodyFits.rankOrder)
        di   = bodyFits.rankOrder(k);
        dname = bodyFits.distNames{di};
        aic_v = bodyFits.AIC(di);
        bic_v = bodyFits.BIC(di);
        if isfinite(aic_v)
            best_mark = ternary(k==1, '  ← BEST', '');
            L{end+1} = sprintf('  %-20s  %8.2f  %8.2f  %8d%s', ...
                dname, aic_v, bic_v, k, best_mark);
        end
    end
    L{end+1} = '';
    % Best body fit parameters
    bd = bodyFits.bestIdx;
    L{end+1} = sprintf('  Best body PDF: %s', bodyFits.bestName);
    try
        pobj = bodyFits.params{bd};
        if isnumeric(pobj)
            L{end+1} = sprintf('    sigma = %.6g', pobj);
        else
            pnames = pobj.ParameterNames;
            pvals  = pobj.ParameterValues;
            for pi = 1:numel(pnames)
                L{end+1} = sprintf('    %s = %.6g', pnames{pi}, pvals(pi));
            end
        end
    catch
        L{end+1} = '    (parameters unavailable)';
    end
end
L{end+1} = '';

% ---- Settings ----
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = '  SECTION 5 — ANALYSIS SETTINGS';
L{end+1} = '──────────────────────────────────────────────────────────';
L{end+1} = sprintf('  minExceed      = %d', opts.minExceed);
L{end+1} = sprintf('  strictEVT      = %s  (window=%d, tolAbs=%.4g)', ...
    onoff(opts.strictEVT), opts.xiStabilityWindowK, opts.xiStabilityTolAbs);
L{end+1} = sprintf('  AD bootstrap   = %s  (B=%d, alpha=%.3g)', ...
    onoff(opts.doADBootstrap), opts.bootstrapN, opts.alphaGOF);
L{end+1} = '';
L{end+1} = '══════════════════════════════════════════════════════════';

txt = char(strjoin(string(L), nl));
end

%% =======================================================================
%% SHORT REPORT TEXT  (for tab5 sidebar and _report.txt)
function txt = buildReportText(R, bodyFits, opts, refCol, rateCol, dTCol)
nl = newline;
L  = {};

rL = opts.rateLabel;   % 'dL/dT' or 'dA/dT'

L{end+1} = sprintf('=== POT / GPD REPORT  [%s dataset] ===', upper(opts.datasetMode));
L{end+1} = '';
L{end+1} = sprintf('%s col  : %s', opts.refLabel, char(refCol));
L{end+1} = sprintf('%s col  : %s', rL, char(rateCol));
L{end+1} = sprintf('dT col    : %s', char(dTCol));
L{end+1} = sprintf('Tail mode : %s', char(opts.tailMode));
if isfield(opts,'areaUnits'), L{end+1}=opts.areaUnits.note; end
L{end+1} = '';
L{end+1} = '--- THRESHOLD ---';
L{end+1} = sprintf('u grid    : [%.4g : %.4g : %.4g]', opts.uMin, opts.uStep, opts.uMax);
L{end+1} = sprintf('u*  (best): %.6g', R.uBest);
L{end+1} = sprintf('Reason    : %s', R.selectionReason);
L=appendFitNotices(L,R,true);
if ~isempty(bodyFits) && isfield(bodyFits,'pdfUStar') && isfinite(bodyFits.pdfUStar)
    L{end+1} = sprintf('PDF-u*    : %.6g   (body-fit departure, best PDF: %s)', ...
        bodyFits.pdfUStar, bodyFits.bestName);
end
L{end+1} = '';
L{end+1} = '--- TAIL GPD FIT ---';
L{end+1} = sprintf('xi  (shape) = %+.5f', R.bestFit.xi);
L{end+1} = sprintf('beta (scale)= %.5f', R.bestFit.beta);
L{end+1} = sprintf('n_exc (decl)= %d', numel(R.yBest));
L{end+1} = sprintf('P(>u*)      = %.5g', R.pExceed_uBest);
L{end+1} = '';

% ---- Full body PDF ranking + parameters ----
if ~isempty(bodyFits)
    L{end+1} = sprintf('--- BODY PDF FITS (data ≤ u*, ranked by BIC) ---');
    L{end+1} = sprintf('  %-18s  %8s  %8s', 'Distribution', 'AIC', 'BIC');
    L{end+1} = sprintf('  %-18s  %8s  %8s', '--------------', '-------', '-------');
    for ki = 1:numel(bodyFits.rankOrder)
        di    = bodyFits.rankOrder(ki);
        dname = bodyFits.distNames{di};
        av    = bodyFits.AIC(di);
        bv    = bodyFits.BIC(di);
        if isfinite(bv)
            mark = ternary(ki == 1, '  ★ BEST', '');
            L{end+1} = sprintf('  %-18s  %8.2f  %8.2f%s', dname, av, bv, mark);
        end
    end
    L{end+1} = '';
    % Best body PDF parameters
    bd    = bodyFits.bestIdx;
    L{end+1} = sprintf('Best body PDF : %s', bodyFits.bestName);
    L{end+1} = sprintf('  n body       = %d observations', numel(bodyFits.xBody));
    L{end+1} = sprintf('  BIC          = %.4f', bodyFits.BIC(bd));
    L{end+1} = sprintf('  AIC          = %.4f', bodyFits.AIC(bd));
    L{end+1} = '  Parameters:';
    try
        pobj = bodyFits.params{bd};
        if isnumeric(pobj)
            L{end+1} = sprintf('    sigma = %.6g', pobj);
        else
            pnames = pobj.ParameterNames;
            pvals  = pobj.ParameterValues;
            for pi = 1:numel(pnames)
                L{end+1} = sprintf('    %-12s = %.6g', pnames{pi}, pvals(pi));
            end
        end
    catch
        L{end+1} = '    (parameters unavailable)';
    end
end

L{end+1} = '';
L{end+1} = '--- SCORES AT u* ---';
L{end+1} = sprintf('Composite   : %.4f', R.composite(R.iBest));
L{end+1} = sprintf('MRL R²      : %.4f', R.mrlLinearity(R.iBest));
if isfinite(R.adP(R.iBest))
    L{end+1} = sprintf('AD p-value  : %.4f', R.adP(R.iBest));
end
L{end+1} = sprintf('BIC         : %.4f', R.BIC(R.iBest));
L{end+1} = '========================';

txt = char(strjoin(string(L), nl));
end

%% =======================================================================
%% TABLE SPLIT
function [Tbody, Ttail] = splitTable(T, dLdtColName, tailMode, u)
x = toNumeric(T.(dLdtColName));
switch lower(tailMode)
    case 'positive'; idxTail = x > u;
    case 'negative'; idxTail = x < -u;
    otherwise;    idxTail = abs(x) > u;
end
idxTail = idxTail & isfinite(x);
Ttail   = T(idxTail,:);
Tbody   = T(~idxTail & isfinite(x),:);
end

%% =======================================================================
%% AD STATISTIC & P-VALUE
function A2 = ad_statistic(F)
F  = sort(F(:));
n  = numel(F);
ep = 1e-12;
F  = min(max(F,ep),1-ep);
i  = (1:n)';
A2 = -n - mean((2*i-1).*(log(F) + log(1-flipud(F))));
end

function p = ad_bootstrap_pvalue(y, xi, beta, B)
F    = gpcdf(y, xi, beta);
Aobs = ad_statistic(F);
Ab   = NaN(B,1);
n    = numel(y);
for b = 1:B
    yb     = gprnd(xi, beta, 0, n, 1);
    Fb     = gpcdf(sort(yb), xi, beta);
    Ab(b)  = ad_statistic(Fb);
end
p = mean(Ab >= Aobs);
end

function p = ad_asymptotic_p(A2)
% Stephens (1986) approximate p-value for A² statistic.
% Valid for A² not too extreme.
if ~isfinite(A2) || A2 <= 0
    p = NaN; return;
end
z = A2;
if     z < 0.200, p = 1 - exp(-13.436 + 101.14*z - 223.73*z^2);
elseif z < 0.340, p = 1 - exp(-8.318  +  42.796*z -  59.938*z^2);
elseif z < 0.600, p = exp( 0.9177 - 4.279*z - 1.38*z^2);
else,              p = exp( 1.2937 - 5.709*z + 0.0186*z^2);
end
p = min(max(p,0),1);
end

%% =======================================================================
%% GPD HELPERS
function y = gp_inv(p, xi, beta)
p = min(max(p,1e-12),1-1e-12);
if abs(xi) < 1e-10
    y = -beta .* log(1 - p);
else
    y = (beta/xi) .* ((1-p).^(-xi) - 1);
end
end

function label=areaGapLabel(opts)
if strcmp(opts.gapModeA,'rows'), gap=opts.gapSamples; else, gap=opts.gapTimeA; end
if opts.mergeRunsA, method='runs first'; else, method='gap only'; end
label=sprintf('%g %s, %s',gap,opts.gapModeA,method);
end

function [keepIdx,summary,problem]=areaCandidates(CD,opts,threshold)
% C0. Source rows remain intact regardless of the display axis.
keepIdx=[]; summary=''; problem='';
mode=opts.gapModeA;
limit=opts.gapTimeA;
switch mode
    case 'rows'
        limit=opts.gapSamples;
        position=(1:CD.n)';
    case 'ID units'
        if isempty(CD.idTime) || numel(CD.idTime)~=CD.n || isdatetime(CD.idTime)
            problem='ID gaps require a mapped numeric ID column.'; return
        end
        position=toNumeric(CD.idTime); position=position(:);
        bad=find(~isfinite(position) | [false; diff(position)<=0],1);
        if ~isempty(bad)
            if ~isfinite(position(bad))
                problem=sprintf('Missing or nonnumeric ID at source row %d.',bad);
            else
                problem=sprintf('ID at source row %d (%g) must exceed the ID at row %d (%g).', ...
                    bad,position(bad),bad-1,position(bad-1));
            end
            return
        end
    case {'hours','days'}
        dt=parseDatetimeCol(CD.dtCol);
        if isempty(dt) || numel(dt)~=CD.n
            problem='Time gaps require a mapped Datetime column with valid dates.'; return
        end
        dt=dt(:);
        bad=find(isnat(dt) | [false; diff(dt)<=seconds(0)],1);
        if ~isempty(bad)
            if isnat(dt(bad))
                problem=sprintf('Missing or unreadable timestamp at source row %d. Check the Datetime mapping and worksheet.',bad);
            else
                problem=sprintf('Timestamp at source row %d (%s) must follow row %d (%s).', ...
                    bad,fmtX(dt(bad)),bad-1,fmtX(dt(bad-1)));
            end
            return
        end
        % Elapsed hours from the first observation preserve sub-day times.
        position=hours(dt-dt(1));
        if strcmp(mode,'days'), limit=24*limit; end
    otherwise
        problem='Unknown declustering basis.'; return
end
if ~isscalar(limit) || ~isfinite(limit) || limit<0
    problem='The declustering gap must be finite and nonnegative.'; return
end
rate=CD.rate(:);
idx=find(isfinite(rate) & rate<threshold);
nRaw=numel(idx);
if opts.mergeRunsA && nRaw>0
    % The historical rule first collapses consecutive below-threshold rows.
    starts=find([true;diff(idx)>1]);
    stops=[starts(2:end)-1;nRaw];
    peaks=zeros(numel(starts),1);
    for k=1:numel(starts)
        part=idx(starts(k):stops(k));
        [~,whichMin]=min(rate(part));
        peaks(k)=part(whichMin);
    end
    idx=peaks;
end
% Neighbouring peaks at or below the limit form a chain. The first minimum wins ties.
[~,keepIdx]=decluster_max(-rate(idx),idx,limit,position);
summary=sprintf('%s | %d raw',areaGapLabel(opts),nRaw);
if opts.mergeRunsA, summary=sprintf('%s → %d runs',summary,numel(idx)); end
summary=sprintf('%s → %d C0',summary,numel(keepIdx));
end

function le = leftCrossingIdx(rate, threshNeg, i, mergeRuns)
% Left boundary of the exceedance interval containing the minimum at index i:
% walk left through the contiguous below-threshold run, then return the sample
% just before it (the last sample at/above threshold — the leftward crossing).
% If the run reaches the series start, returns index 1.
le = i;
while mergeRuns && le > 1 && rate(le-1) < threshNeg
    le = le - 1;
end
le = max(1, le - 1);   % one sample before the first exceedance of the run
end

function [yKeep, idxKeep] = decluster_max(y, idxOrig, gapSamples, posVec)
% Peak values and their source rows, grouped by row or coordinate distance.
% Separations equal to the gap limit remain in the same cluster.
[~,ord]  = sort(idxOrig);
if isempty(idxOrig), yKeep=[]; idxKeep=[]; return; end
idxOrig  = idxOrig(ord);
y        = y(ord);

useTime = (nargin >= 4) && ~isempty(posVec);
if useTime
    p = posVec(idxOrig);                 % positions at the exceedance rows
    if isdatetime(p)
        dd = [Inf; hours(diff(p(:)))];   % elapsed hours between exceedances
        % Datetime differences and the gap limit are expressed in hours.
    else
        dd = [Inf; diff(double(p(:)))];  % numeric time units
    end
    newC = dd > gapSamples;              % new cluster when elapsed time > gap
else
    gaps = [Inf; diff(idxOrig)];
    newC = gaps > gapSamples;            % source-row distance
end

cid      = cumsum(newC);
nC       = cid(end);
keep     = false(size(y));
for c = 1:nC
    inC      = (cid == c);
    [~,imx]  = max(y(inC));
    ii       = find(inC);
    keep(ii(imx)) = true;
end
yKeep   = y(keep);
idxKeep = idxOrig(keep);   % original row indices of kept peaks
end

function iStable = find_xi_stable_u(uVec, xiHat, ok, kWin, tolAbs)
iStable = NaN;
if sum(ok) < kWin, return; end
for i = 1:numel(uVec)-kWin+1
    win = i:(i+kWin-1);
    if ~all(ok(win)), continue; end
    xiW = xiHat(win);
    if any(~isfinite(xiW)), continue; end
    if (max(xiW)-min(xiW)) <= tolAbs
        iStable = i; return;
    end
end
end

function iStable = find_stable_u(uVec, xiHat, betaHat, ok, kWin, tolFrac)
iStable = NaN;
if sum(ok) < kWin, return; end
for i = 1:numel(uVec)-kWin+1
    win = i:(i+kWin-1);
    if ~all(ok(win)), continue; end
    xiW = xiHat(win); bW = betaHat(win);
    rXi = (max(xiW)-min(xiW)) / max(abs(median(xiW)),1e-6);
    rB  = (max(bW) -min(bW))  / max(abs(median(bW)) ,1e-6);
    if rXi < tolFrac && rB < tolFrac
        iStable = i; return;
    end
end
end

%% =======================================================================
%% MISC HELPERS
function x = toNumeric(v)
if isnumeric(v),  x = double(v);
else,             x = str2double(string(v));
end
end

function [T,excluded] = readObservationTable(filename)
T=readtable(filename,'PreserveVariableNames',true);
excluded=false;
if height(T)<2, return; end
vars=string(T.Properties.VariableNames);
if ~any(contains(lower(vars),["area","área","dadt","da/dt","da_dt"])), return; end
% A mixed column can lose a text label during type inference. Check the
% full final record, including totals that start after blank or merged cells.
excluded=isSubtotalRow(table2cell(T(end,:)));
if ~excluded
    % readcell retains the original types. The single header and row count
    % must agree before removing anything inferred from the raw sheet.
    raw=readcell(filename,'Sheet',1);
    if size(raw,1)==height(T)+1
        excluded=isSubtotalRow(raw(end,:));
    end
end
if excluded, T(end,:)=[]; end
end

function tf=isSubtotalRow(row)
% Only an explicit first nonblank label identifies a summary. A gap,
% an invalid coordinate, or a comment on a real row cannot remove it.
tf=false;
for k=1:numel(row)
    value=row{k};
    if isempty(value) || (isscalar(value) && ismissing(value)), continue; end
    if ~(ischar(value) || (isstring(value) && isscalar(value))), return; end
    label=strtrim(replace(string(value),char(160),' '));
    if ismissing(label) || strlength(label)==0, continue; end
    tf=~isempty(regexpi(char(label),'^sub[ -]*total\s*:?$','once'));
    return;
end
end

function h = areaColumns(vars)
% Header scores favour physical measurements over error and flag columns.
% A tie at the best score leaves the mapping open for manual selection.
names=string(vars(:));
scores=zeros(numel(names),6);
for k=1:numel(names)
    raw=lower(strtrim(char(names(k))));
    raw=strrep(strrep(strrep(strrep(raw,'á','a'),'δ','d'),'Δ','d'),'∆','d');
    if contains(raw,{'%','>','<','=','percent','flag','criterion','threshold','glof','reduction'}), continue; end
    key=regexprep(raw,'[^a-z0-9]','');
    if startsWith(key,{'date','datetime','data','timestamp','day','julian'}), continue; end
    % Ignore unit suffixes for exact matches, e.g. Area (Km2) or dT [days].
    base=regexprep(raw,'[(\[].*$','');
    base=regexprep(base,'[^a-z0-9]','');
    base=strrep(strrep(strrep(base,'deltaarea','da'),'deltaa','da'),'deltat','dt');
    base=regexprep(base,'^darea','da');
    err=contains(key,{'error','uncert','sigma','stderr'}) || endsWith(key,'err');
    if err
        if ismember(string(base),["2xdaerror","2xdaerr"]), scores(k,5)=3;
        elseif ismember(string(base),["daerror","daerr"]), scores(k,5)=2;
        elseif ismember(string(base),["2xdadterror","2xdadterr"]), scores(k,6)=3;
        elseif ismember(string(base),["dadterror","dadterr","derror"]), scores(k,6)=2;
        end
        continue
    end
    if startsWith(raw,{'c_','c0','c1','c2'}), continue; end
    % The rate test precedes both the area and the step tests.
    tokens=regexprep(raw,'[^a-z0-9]+',' ');
    hasPair=~isempty(regexp(tokens,'(^| )da( |$).*dt( |$)','once')) || ...
            ~isempty(regexp(tokens,'(^| )dt( |$).*da( |$)','once'));
    if strcmp(base,'dadt')
        scores(k,2)=5;
    elseif contains(base,'dadt') || contains(key,'dadt') || hasPair
        scores(k,2)=4;
    elseif contains(base,{'arearate','ratearea','areachangerate'}) || strcmp(base,'rate')
        scores(k,2)=3;
    elseif strcmp(base,'da') || strcmp(base,'areachange')
        scores(k,3)=5;
    elseif startsWith(base,{'dakm','dam2'}) || endsWith(base,'da')
        scores(k,3)=3;
    elseif any(strcmp(base,{'dt','timediff','dth','dtd','dthr'}))
        scores(k,4)=5;
    elseif startsWith(base,{'dtdays','dthours','dthrs','dtday','dtstep'})
        scores(k,4)=3;
    elseif strcmp(base,'area')
        scores(k,1)=5;
    elseif contains(base,'area') && ~contains(base,{'change','rate','diff','loss','delta'})
        scores(k,1)=3;
    end
end
cols=repmat("(none)",1,6);
for j=1:6
    best=max(scores(:,j));
    idx=find(scores(:,j)==best);
    if best>0 && isscalar(idx), cols(j)=names(idx); end
end
h=struct('area',cols(1),'rate',cols(2),'change',cols(3),'step',cols(4), ...
    'areaError',cols(5),'rateError',cols(6));
end

function v = pickVar(vars, patterns)
v   = vars(1);
low = lower(vars);
for p = patterns
    idx=find(low==lower(p),1);
    if ~isempty(idx), v=vars(idx); return; end
end
for p = patterns
    hit = contains(low, lower(p));
    if any(hit); v = vars(find(hit,1,'first')); return; end
end
end

function v = pickVarWithNone(vars, patterns)
v   = "(none)";
low = lower(vars);
for p = patterns
    idx=find(low==lower(p),1);
    if ~isempty(idx), v=vars(idx); return; end
end
for p = patterns
    hit = contains(low, lower(p));
    if any(hit); v = vars(find(hit,1,'first')); return; end
end
end

function txt = buildParamsTxt(opts, levelCol, dLdtCol, dTCol, filePath)
txt = sprintf(['=== POT PARAMETERS ===\n'...
    'File: %s\n%s: %s | Rate(%s): %s | dT: %s\n\n'...
    'datasetMode=%s\ntailMode=%s\nuMin=%.6g\nuMax=%.6g\nuStep=%.6g\nminExceed=%d\n'...
    'doDecluster=%d  gapSamples=%.12g\n'...
    'strictEVT=%d  xiWindowK=%d  xiTolAbs=%.4g\n'...
    'wBIC=%.2f  wAD=%.2f  wMRL=%.2f  wXi=%.2f\n'...
    'doADBootstrap=%d  bootstrapN=%d  alphaGOF=%.4g\n'...
    '======================\n'], ...
    char(filePath), opts.refLabel, char(levelCol), opts.rateLabel, char(dLdtCol), char(dTCol), ...
    opts.datasetMode, char(opts.tailMode), opts.uMin, opts.uMax, opts.uStep, opts.minExceed, ...
    opts.doDecluster, opts.gapSamples, opts.strictEVT, ...
    opts.xiStabilityWindowK, opts.xiStabilityTolAbs, ...
    opts.wBIC, opts.wAD, opts.wMRL, opts.wXi, ...
    opts.doADBootstrap, opts.bootstrapN, opts.alphaGOF);
end

function writeTextFile(fn, txt)
fid     = fopen(fn,'w','n','UTF-8');
if fid < 0, error('Cannot write file: %s', fn); end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid,'%s',txt);
end

function s = onoff(b)
if b, s='ON'; else, s='OFF'; end
end

%% =======================================================================
%% Fit history for comparison curves
function entry = buildHistoryEntry(R)
entry = struct();
entry.uVec    = R.uVec;
entry.ok      = R.ok;
entry.mrlMean = R.mrlMean;
entry.nExcRaw = R.nExcRaw;
entry.xi      = R.xi;
entry.beta    = R.beta;
entry.uBest   = R.uBest;
entry.AIC     = R.AIC;
entry.BIC     = R.BIC;
entry.adP     = R.adP;
entry.composite = R.composite;
entry.yBest   = R.yBest;
entry.bestFit = R.bestFit;
end

%% =======================================================================
%% DATA OVERVIEW PLOT  (Tab 1)
function plotDataOverview(x, rateLabel, ax, taDesc, binWidth)
% Histogram of all raw data with statistical markers + descriptive stats.
% binWidth: bin width in data units; 0 or omitted = automatic.

if nargin < 5, binWidth = 0; end

x = x(isfinite(x));
n = numel(x);
if n < 2, return; end

% ---- Statistics ----
xmean = mean(x);       xmed  = median(x);
xstd  = std(x);        xskew = skewness(x);
xkurt = kurtosis(x);
xmin  = min(x);        xmax  = max(x);

% MAD (Median Absolute Deviation)
xmad       = median(abs(x - xmed));
xmadScaled = 1.4826 * xmad;

pcts = prctile(x,[1 2.5 10 25 50 75 90 97.5 99]);
P1=pcts(1); P2_5=pcts(2); P10=pcts(3); P25=pcts(4); P50=pcts(5);
P75=pcts(6); P90=pcts(7); P97_5=pcts(8); P99=pcts(9);

% Tail Weight Ratio (Crow-Siddiqui statistic)
% TWR = (P97.5 - P2.5) / (P75 - P25)   [Normal reference = 2.91]
iqr_val  = P75 - P25;
twr_full  = ternary(iqr_val > 0, (P97_5 - P2_5) / iqr_val, NaN);
twr_right = ternary(P75-P50 > 0, (P97_5 - P50) / (P75 - P50), NaN);  % right half
twr_left  = ternary(P50-P25 > 0, (P50 - P2_5)  / (P50 - P25), NaN);  % left half

% Mode: centre of most-populated histogram bin (always use auto bins for mode)
nBinsAuto = min(120, max(20, round(n/50)));
[cnts, edges] = histcounts(x, nBinsAuto);
[~, iMx] = max(cnts);
xmode = (edges(iMx) + edges(iMx+1)) / 2;

% ---- Histogram ----
cla(ax);
if binWidth > 0
    histogram(ax, x, 'BinWidth', binWidth, 'Normalization','count', ...
        'FaceColor',[0.75 0.85 0.95],'EdgeColor',[0.40 0.52 0.68]);
else
    histogram(ax, x, nBinsAuto, 'Normalization','count', ...
        'FaceColor',[0.75 0.85 0.95],'EdgeColor',[0.40 0.52 0.68]);
end
hold(ax,'on');

xline(ax, xmean, 'Color',[0.85 0.10 0.10],'LineWidth',2.0, ...
    'Label',sprintf('Mean\n%.4g',xmean),  'LabelVerticalAlignment','top','FontSize',9);
xline(ax, xmed,  'Color',[0.05 0.35 0.85],'LineWidth',2.0, ...
    'Label',sprintf('Median\n%.4g',xmed), 'LabelVerticalAlignment','top','FontSize',9);
xline(ax, xmode, 'Color',[0.10 0.65 0.20],'LineWidth',1.8,'LineStyle','--', ...
    'Label',sprintf('Mode~\n%.4g',xmode),'LabelVerticalAlignment','bottom','FontSize',9);
xline(ax, P1,  'Color',[0.60 0.10 0.70],'LineWidth',1.5,'LineStyle',':', ...
    'Label',sprintf('P1\n%.4g',P1),   'LabelVerticalAlignment','top','FontSize',8);
xline(ax, P99, 'Color',[0.60 0.10 0.70],'LineWidth',1.5,'LineStyle',':', ...
    'Label',sprintf('P99\n%.4g',P99), 'LabelVerticalAlignment','top','FontSize',8);

grid(ax,'on');
if binWidth > 0
    xlabel(ax, sprintf('%s   [bin width = %.4g]', rateLabel, binWidth),'FontSize',11);
else
    xlabel(ax, rateLabel,'FontSize',11);
end
ylabel(ax, 'Count','FontSize',11);
title(ax, sprintf('Data Distribution Overview  (N = %d)', n),'FontSize',12);
hold(ax,'off');

% ---- Descriptive stats text ----
L = {};
L{end+1} = '════════════════════════════════════';
L{end+1} = '  DESCRIPTIVE STATISTICS';
L{end+1} = '════════════════════════════════════';
L{end+1} = sprintf('  N              = %d', n);
L{end+1} = sprintf('  Min            = %+.5g', xmin);
L{end+1} = sprintf('  Max            = %+.5g', xmax);
L{end+1} = '';
L{end+1} = '── Central tendency ─────────────────';
L{end+1} = sprintf('  Mean           = %+.5g', xmean);
L{end+1} = sprintf('  Median         = %+.5g', xmed);
L{end+1} = sprintf('  Mode (approx)  = %+.5g', xmode);
L{end+1} = '';
L{end+1} = '── Spread (parametric) ──────────────';
L{end+1} = sprintf('  Std Dev  (1σ)  = %.5g', xstd);
L{end+1} = sprintf('  2 × Std  (2σ)  = %.5g', 2*xstd);
L{end+1} = sprintf('  3 × Std  (3σ)  = %.5g', 3*xstd);
L{end+1} = '';
L{end+1} = '── Spread (robust) ──────────────────';
L{end+1} = sprintf('  MAD            = %.5g', xmad);
L{end+1} = sprintf('  Scaled MAD     = %.5g', xmadScaled);
L{end+1} = sprintf('  (b·MAD, b = 1.4826 ≈ σ for Normal)');
L{end+1} = '';
L{end+1} = '── Shape ────────────────────────────';
L{end+1} = sprintf('  Skewness       = %+.4f', xskew);
L{end+1} = sprintf('  Kurtosis       = %.4f',  xkurt);
L{end+1} = sprintf('  Excess Kurt.   = %+.4f', xkurt - 3);
L{end+1} = '';
L{end+1} = '── Tail weight (Crow–Siddiqui kurtosis) ─';
L{end+1} = '  CS kurtosis  = (P97.5−P2.5)/(P75−P25)';
L{end+1} = '  Excess CS    = CS kurtosis − 2.91';
L{end+1} = '  (Normal distribution: CS = 2.91, excess = 0)';
L{end+1} = sprintf('  CS kurtosis (full)  = %.4f  %s', twr_full,  twr_label(twr_full));
L{end+1} = sprintf('  Excess CS   (full)  = %+.4f', twr_full  - 2.91);
L{end+1} = sprintf('  CS kurtosis (right) = %.4f  %s', twr_right, twr_label(twr_right));
L{end+1} = sprintf('  Excess CS   (right) = %+.4f', twr_right - 2.91);
L{end+1} = sprintf('  CS kurtosis (left)  = %.4f  %s', twr_left,  twr_label(twr_left));
L{end+1} = sprintf('  Excess CS   (left)  = %+.4f', twr_left  - 2.91);
L{end+1} = twr_asymmetry(twr_right, twr_left);
L{end+1} = '';
L{end+1} = '── Percentiles ──────────────────────';
L{end+1} = sprintf('  P1             = %+.5g', P1);
L{end+1} = sprintf('  P10            = %+.5g', P10);
L{end+1} = sprintf('  P25            = %+.5g', P25);
L{end+1} = sprintf('  P50 (median)   = %+.5g', P50);
L{end+1} = sprintf('  P75            = %+.5g', P75);
L{end+1} = sprintf('  P90            = %+.5g', P90);
L{end+1} = sprintf('  P99            = %+.5g', P99);
L{end+1} = '════════════════════════════════════';

taDesc.Value = L;
end

%% =======================================================================
%% TWR HELPER FUNCTIONS
function s = twr_label(twr)
% Tail-weight category for the given TWR
if ~isfinite(twr)
    s = '';
elseif twr < 2.91
    s = '← lighter than Normal';
elseif twr < 3.0
    s = '≈ Normal';
elseif twr < 3.5
    s = '► mildly heavy (Logistic range)';
elseif twr < 4.5
    s = '►► moderately heavy (Laplace / t5-10)';
elseif twr < 6.0
    s = '►►► heavy (t3-5)';
else
    s = '►►►► very heavy (Cauchy-like)';
end
end

function s = twr_asymmetry(twr_r, twr_l)
% Describe which tail is heavier.
if ~isfinite(twr_r) || ~isfinite(twr_l)
    s = '';
    return;
end
ratio = twr_r / max(twr_l, 1e-9);
if ratio > 1.15
    s = '  → Right tail heavier (positive events dominate)';
elseif ratio < 0.87
    s = '  → Left tail heavier  (negative events dominate)';
else
    s = '  → Tails roughly symmetric';
end
end

%% =======================================================================
%% MAD THRESHOLD COMPUTATION
function M = compute_mad(x, k, b, doDecluster, gapSamples)
% MAD thresholds and associated statistics
sourceRows=find(isfinite(x));
%
%   MAD    = median( |X_i - median(X)| )
%   Scaled = b * MAD      (b=1.4826 makes it comparable to sigma for Normal data)
%   Upper  = median(X) + k * scaled_MAD
%   Lower  = median(X) - k * scaled_MAD
%
% All exceedance counts are provided both raw and declustered.

x = x(isfinite(x));
x = x(:);
n = numel(x);

med       = median(x);
mad_val   = median(abs(x - med));
scaledMAD = b * mad_val;

upperThresh = med + k * scaledMAD;
lowerThresh = med - k * scaledMAD;

% Upper exceedances
idxU_raw    = find(x > upperThresh);
nUpperRaw   = numel(idxU_raw);
pUpper      = nUpperRaw / n;
if doDecluster && gapSamples > 0 && nUpperRaw > 0
    yU       = x(idxU_raw) - upperThresh;   % positive exceedances
    yUd      = decluster_max(yU, sourceRows(idxU_raw), gapSamples);
    nUpperDecl = numel(yUd);
else
    nUpperDecl = nUpperRaw;
end

% Lower exceedances (x < lowerThresh → treat as left tail)
idxL_raw    = find(x < lowerThresh);
nLowerRaw   = numel(idxL_raw);
pLower      = nLowerRaw / n;
if doDecluster && gapSamples > 0 && nLowerRaw > 0
    yL       = -(x(idxL_raw)) - (-lowerThresh);   % positive exceedances
    yLd      = decluster_max(yL, sourceRows(idxL_raw), gapSamples);
    nLowerDecl = numel(yLd);
else
    nLowerDecl = nLowerRaw;
end

M = struct();
M.n           = n;
M.med         = med;
M.mad         = mad_val;
M.scaledMAD   = scaledMAD;
M.k           = k;
M.b           = b;
M.upperThresh = upperThresh;
M.lowerThresh = lowerThresh;
M.pUpper      = pUpper;
M.nUpperRaw   = nUpperRaw;
M.nUpperDecl  = nUpperDecl;
M.pLower      = pLower;
M.nLowerRaw   = nLowerRaw;
M.nLowerDecl  = nLowerDecl;
end

function out = ternary(cond, a, b)
if cond, out = a; else, out = b; end
end

function s = localScalar(v)
% Coerce a struct field value to a single finite-or-NaN scalar double.
% Empty -> NaN; multi-element -> first element. Guards table assembly
% against empty/missing/non-scalar fields when exporting GLOF results.
if isempty(v)
    s = NaN;
else
    v = double(v);
    s = v(1);
end
end

function col = localXColumn(cellVals)
% The export column preserves the type of the source observations.
% Datetime observations produce an N-by-1 datetime column with NaT for missing values.
% Numeric IDs produce an N-by-1 numeric column with NaN for missing values.

n = numel(cellVals);
isDT = false;
for i = 1:n
    if ~isempty(cellVals{i}) && isdatetime(cellVals{i})
        isDT = true; break;
    end
end
if isDT
    col = NaT(n,1);
    for i = 1:n
        v = cellVals{i};
        if ~isempty(v) && isdatetime(v)
            col(i) = v(1);
        end
    end
else
    col = nan(n,1);
    for i = 1:n
        v = cellVals{i};
        if ~isempty(v)
            v = double(v);
            col(i) = v(1);
        end
    end
end
end

%% =======================================================================
%% Embedded Help topics
function U=areaDisplayUnits(headers,step,dates)
% Display metadata only. All input arrays, times and decision limits stay intact.
% Headers are Area, dA, dA/dT and dT in that order.
names=lower(string(headers));
names=replace(names,["²","^2","**2"],["2","2","2"]);
names=regexprep(names,'[ _]+',' ');
a=strings(1,3); timeUnits=strings(1,2);
for j=1:3
    h=char(names(j));
    km=~isempty(regexp(h,'(^|[^a-z]|area|da|dadt)km\s*2?(?![a-z0-9])','once'));
    met=~isempty(regexp(h,'(^|[^a-z]|area|da|dadt)m\s*2(?![a-z0-9])','once'));
    if km && met, a(j)="?"; elseif km, a(j)="km²"; elseif met, a(j)="m²"; end
end
for j=1:2
    h=char(names(j+2));
    dy=~isempty(regexp(h,'(^|[^a-z]|dt)(days?|d)(?![a-z])','once'));
    hr=~isempty(regexp(h,'(^|[^a-z]|dt)(hours?|hrs?|h)(?![a-z])','once'));
    if dy && hr, timeUnits(j)="?"; elseif dy, timeUnits(j)="day"; elseif hr, timeUnits(j)="h"; end
end
% Compare each positive dT with the preceding elapsed interval. Irregular
% spacing is allowed. No inference from the magnitude of dT alone.
inferred=""; n=0; disagree=false;
if ~isempty(step) && ~isempty(dates) && numel(step)==numel(dates)
    try
        ts=parseDatetimeCol(dates);
        v=toNumeric(step); v=v(:);
        if numel(ts)==numel(v) && numel(v)>1
            elapsed=hours(diff(ts(:))); v=v(2:end);
            keep=isfinite(elapsed)&elapsed>0&isfinite(v)&v>0;
            n=nnz(keep);
            if n>=2
                ratio=elapsed(keep)./v(keep);
                if mean(abs(ratio/24-1)<=.01)>=.90
                    inferred="day";
                elseif mean(abs(ratio-1)<=.01)>=.90
                    inferred="h";
                else
                    disagree=true;
                end
            end
        end
    catch
        % An unreadable optional date column supplies no timing evidence.
        inferred=""; n=0;
    end
end
% Never vote away explicit conflicting units, or infer an unrecognised unit.
for j=1:3
    if a(j)=="" && ~isempty(regexp(char(names(j)),'(^|[^a-z])(ha|hectares?|acres?|ft2|mi2|cm2)(?![a-z])','once'))
        a(j)="?";
    end
end
for j=1:2
    if timeUnits(j)=="" && ~isempty(regexp(char(names(j+2)),'(^|[^a-z])(s|secs?|seconds?|min|minutes?|weeks?|months?|years?)(?![a-z])','once'))
        timeUnits(j)="?";
    end
end
explicitArea=unique(a(a~=""));
conflict=numel(explicitArea)>1 || any(a=="?") || any(timeUnits=="?");
if numel(explicitArea)==1, a(a=="")=explicitArea(1); end
a(a=="")="?";
if timeUnits(2)==""
    if inferred~="", timeUnits(2)=inferred;
    elseif ~disagree, timeUnits(2)=timeUnits(1);
    end
end
if timeUnits(1)=="", timeUnits(1)=timeUnits(2); end
timeUnits(timeUnits=="")="?";
conflict=conflict || disagree || (timeUnits(1)~=timeUnits(2) && all(timeUnits~="?")) || ...
    (inferred~="" && inferred~=timeUnits(2));
U.area=char(a(1)); U.change=char(a(2)); U.rate=char(a(3)+"/"+timeUnits(1));
U.time=char(timeUnits(2));
if strcmp(U.time,'day'), U.time='days'; end
if strcmp(U.time,'h'), U.time='hours'; end
U.conflict=conflict;
U.note=sprintf('Area %s | dA %s | dT and STSI %s | rate %s',U.area,U.change,U.time,U.rate);
if conflict
    U.note=['Check units. Headers, dT or timestamps disagree or use unsupported units. ' U.note];
elseif any(a=="?") || any(timeUnits=="?")
    U.note=['? indicates an unspecified unit. ' U.note];
end
if inferred~=""
    U.note=[U.note sprintf(' | %d elapsed intervals checked (%s).',n,char(inferred))];
end
end

function labelAreaDiagnostics(AX,U)
% Attach physical units only to dimensional quantities.
suffix=[' (' U.rate ')'];
xlabel(AX.MRL,['Threshold u' suffix]); yyaxis(AX.MRL,'left');
ylabel(AX.MRL,['Mean excess' suffix]);
xlabel(AX.Stab,['Threshold u' suffix]); yyaxis(AX.Stab,'right');
ylabel(AX.Stab,['ξ (unitless), β' suffix]); yyaxis(AX.Stab,'left');
xlabel(AX.IC,['Threshold u' suffix]); xlabel(AX.GOF,['Threshold u' suffix]);
xlabel(AX.QQ,['GPD quantile' suffix]); ylabel(AX.QQ,['Empirical quantile' suffix]);
xlabel(AX.Surv,['Excess y = X − u*' suffix]);
xlabel(AX.TailHist,['Excess y = X − u*' suffix]);
density=['Density [1/(' U.rate ')]'];
ylabel(AX.TailHist,density);
yyaxis(AX.Final,'right'); ylabel(AX.Final,density); yyaxis(AX.Final,'left');
xlabel(AX.BodyPDF,['Rate' suffix]); ylabel(AX.BodyPDF,density);
xlabel(AX.BodyCDF,['Rate' suffix]); xlabel(AX.BodySurv,['Rate' suffix]);
xlabel(AX.BodySurvLeft,['Rate' suffix]);
children=AX.BodyQQPane.Children;
for j=1:numel(children)
    if isa(children(j),'matlab.ui.control.UIAxes')
        xlabel(children(j),['Theory' suffix],'FontSize',7.5);
        ylabel(children(j),['Data' suffix],'FontSize',7.5);
    end
end
end

function lines = buildHelpText(sectionIdx)
% Each case follows the order of the Help navigation buttons.
switch sectionIdx
case 1  % Overview and first analysis
    lines = { ...
        'Overview and first analysis'; ...
        ''; ...
        'GLOFITOS 7.5.3 screens time series for possible glacial lake outburst floods (GLOFs). A'; ...
        'candidate links an unusual rate of change to observations that can be checked'; ...
        'independently. Imagery, catchment conditions and timing help establish its origin.'; ...
        ''; ...
        'FROM WORKBOOK TO CANDIDATE TABLE'; ...
        '1. River Level activates Tab 9 and Area Change activates Tab 10. The inactive tab shows'; ...
        'no plots. Load .xlsx reads the first worksheet and suggests column assignments from its'; ...
        'headings.'; ...
        ''; ...
        '2. Run POT fits the distribution of extreme rates. Tab 1 summarises the observations. Tabs'; ...
        '2–8 show the statistical diagnostics. Tab 11 brings the fit and its settings together.'; ...
        ''; ...
        '3. The threshold menus in Tabs 9 and 10 offer percentiles, the fitted threshold and custom'; ...
        'values. Add stores a value in the menu. Apply makes the selection active and updates the'; ...
        'exceedance preview. The tab’s Run button starts classification.'; ...
        ''; ...
        '4. Each exported event can be traced to its source rows. The examples in tests/README.md'; ...
        'illustrate the complete analysis with synthetic records.'; ...
        ''; ...
        'AUTHORSHIP'; ...
        'Rodrigo A. Fernández conceived and designed the detection algorithm, manually wrote the initial code for the calculations, tested it, and directed the project. The final version of the code, GUI implementation, and documentation were written and cross-checked with assistance from ChatGPT and Claude.'; ...
        'Universidad de Chile'; ...
        'https://orcid.org/0000-0003-4226-6010'; ...
    };
case 2  % Input columns and model settings
    lines = { ...
        'Input columns and model settings'; ...
        ''; ...
        'OBSERVATIONS'; ...
        'One worksheet represents one ordered series. The rate column contains dL/dT or dA/dT'; ...
        'calculated before import. A POT fit requires at least 100 finite rates. Row numbers refer'; ...
        'to the imported table, starting at 1. The header is excluded.'; ...
        ''; ...
        'A numeric ID identifies an observation. If no ID column is mapped, the row number provides'; ...
        'the ID. A missing entry within a mapped column remains missing. Datetime is a separate'; ...
        'field. Native Excel timestamps reduce ambiguity in day and month order.'; ...
        ''; ...
        'TAIL AND THRESHOLD GRID'; ...
        'abs models |rate|, positive models rate and negative models −rate. Each tail uses a'; ...
        'positive threshold magnitude u. For negative rates the boundary on the original scale is'; ...
        '−u.'; ...
        ''; ...
        'uMin, uMax and uStep define the threshold grid. Zero requests an automatic value. The'; ...
        'automatic limits are the 72nd and 97th percentiles of the relevant nonzero magnitudes. The'; ...
        'default step divides that span into 45 intervals, with a minimum step of 0.000001.'; ...
        ''; ...
        'minExceed defaults to 25. Each fit needs this many excesses before and after optional'; ...
        'declustering. The default gapSamples of 24 measures source-row distance in POT and MAD. The'; ...
        'event tabs have their own timing rules.'; ...
        ''; ...
        'SELECTION AND OUTPUT'; ...
        'Strict EVT uses a six-threshold window and a maximum shape range of 0.06 by default. Tab 3'; ...
        'explains the score. The default bootstrap uses 399 simulations. The reference significance'; ...
        'level is 0.05.'; ...
        ''; ...
        'The output base identifies related files in exports. Separate base names distinguish'; ...
        'repeated analyses. The local run log records settings and file paths.'; ...
    };
case 3  % Tab 1 · Distribution of observed rates
    lines = { ...
        'Tab 1 · Distribution of observed rates'; ...
        ''; ...
        'The histogram gives a first view of the signed rates. A concentration near zero, an'; ...
        'isolated observation or an imbalance between the tails can suggest where closer inspection'; ...
        'would be useful.'; ...
        ''; ...
        'HISTOGRAM AND PERCENTILES'; ...
        'The horizontal axis shows signed rates and the vertical axis counts observations.'; ...
        'Red marks the mean, blue the median and green the midpoint of the most populated'; ...
        'automatic bin. Purple marks P1 and P99. The automatic mode estimate stays fixed'; ...
        'when the displayed bin width changes.'; ...
        'Bin width uses the units of the rate. A value of zero selects automatic spacing. A narrower'; ...
        'bin can reveal rounding or repeated values. A wider bin can obscure a small group of'; ...
        'extremes. Changing the width leaves the observations and fit unchanged.'; ...
        ''; ...
        'P1 and P99 mark the first and 99th percentiles of finite signed rates. The percentile'; ...
        'calculator counts values at or below the selected percentile and values strictly above it.'; ...
        'Repeated observations at a boundary can affect these proportions.'; ...
        ''; ...
        'CENTRE AND SPREAD'; ...
        'The mean and standard deviation are sensitive to unusually large rates. The median and the'; ...
        'interquartile range (P75 − P25) describe the central observations. Skewness identifies'; ...
        'asymmetry. Kurtosis is particularly sensitive to extreme values.'; ...
        ''; ...
        'CROW–SIDDIQUI TAIL-WEIGHT RATIOS'; ...
        'Overall    (P97.5 − P2.5) / (P75 − P25)'; ...
        'Right      (P97.5 − P50) / (P75 − P50)'; ...
        'Left       (P50 − P2.5) / (P50 − P25)'; ...
        ''; ...
        'The normal reference is approximately 2.91. Larger values indicate more spread in the outer'; ...
        'quantiles relative to the central range. A zero denominator leaves the ratio undefined.'; ...
        'These ratios describe distribution shape and cannot establish a flood origin.'; ...
    };
case 4  % Tab 2
    lines = { ...
        'Tab 2 · Mean excess and stability'; ...
        ''; ...
        'Both plots scan the threshold magnitude u from left to right. The dashed blue line marks the automatic choice u* (uBest). Grey traces, when present, show earlier runs. A tail model needs enough extremes to estimate its parameters while excluding rates that belong to the body of the distribution (Scarrott & MacDonald, 2012).'; ...
        ''; ...
        'Upper plot · Mean residual life'; ...
        ''; ...
        'For a signed rate r, X is r in positive mode, −r in negative mode and |r| in abs mode. Each X > u gives an excess Y = X − u. The black circles on the left scale show the mean excess in rate units. With declustering on, each cluster contributes its peak. The bars span one estimated standard error on either side of the mean. Remaining dependence among peaks can make them too narrow.'; ...
        ''; ...
        'For a generalised Pareto distribution (GPD) with finite mean, the mean excess should follow an approximately straight line over a suitable range. It can rise, fall or stay level. The magenta curve on the right gives R² for a line fitted from each u through all higher valid thresholds. Fewer than three points give zero. A nearly flat mean can have low R² despite a plausible fit.'; ...
        ''; ...
        'Lower plot · Sample size and parameters'; ...
        ''; ...
        'The left axis counts raw exceedances in black and those retained for fitting in red. The lines can overlap. On the right, blue ξ describes tail shape and green β describes scale in rate units. Compare trends in each line separately. ξ is dimensionless. For a stable GPD tail, ξ should vary little and β can change with u. The graph shows the ordinary scale β. The adjusted scale would be β − ξu (Coles, 2001).'; ...
        ''; ...
        'Choosing a range'; ...
        ''; ...
        'Look for several nearby thresholds with an approximately linear mean excess and stable ξ. A sudden loss of peaks or wide error bars weakens the evidence. Compare that range with Tab 3 and check the selected fit in Tabs 4 and 5. Declustering can change which peaks enter successive fits (Davison & Smith, 1990).'; ...
        ''; ...
        'References'; ...
        ''; ...
        'Coles, S. (2001). An introduction to statistical modeling of extreme values. Springer. https://doi.org/10.1007/978-1-4471-3675-0'; ...
        ''; ...
        'Davison, A. C., & Smith, R. L. (1990). Models for exceedances over high thresholds. Journal of the Royal Statistical Society: Series B (Methodological), 52(3), 393–425. https://doi.org/10.1111/j.2517-6161.1990.tb01796.x'; ...
        ''; ...
        'Scarrott, C., & MacDonald, A. (2012). A review of extreme value threshold estimation and uncertainty quantification. REVSTAT – Statistical Journal, 10(1), 33–60. https://doi.org/10.57805/revstat.v10i1.110'; ...
    };
case 5  % Tab 3
    lines = { ...
        'Tab 3 · Model fit and ranking'; ...
        ''; ...
        'Both horizontal axes show the threshold magnitude u. The dashed blue vertical line marks u*, the automatic choice. Grey traces show earlier runs when available. Check whether nearby thresholds also fit reasonably well.'; ...
        ''; ...
        'Upper plot · Information criteria'; ...
        ''; ...
        'The vertical axis shows the Akaike information criterion (AIC) in red and Bayesian information criterion (BIC) in blue. Both balance likelihood and model complexity as described by Akaike (1974) and Schwarz (1978). For n fitted excesses, two parameters and maximised log likelihood ℓ, AIC = 4 − 2ℓ and BIC = 2 ln(n) − 2ℓ. Lower values favour a model when it is compared with others fitted to the same observations.'; ...
        ''; ...
        'Raising u changes both the excesses and the sample size. A low point can therefore reflect a change of sample. Treat the curves as exploratory evidence. Only BIC enters the composite score.'; ...
        ''; ...
        'Lower plot · Agreement and score'; ...
        ''; ...
        'The left scale carries the black Anderson–Darling (AD) statistic and blue p-value. AD compares observed and fitted cumulative probabilities. Larger statistics indicate poorer agreement, especially in the tails. Compare the blue p-value alone with the horizontal red α line. Repeated values below α warrant inspection. A high value can also occur with too few peaks to detect a poor fit.'; ...
        ''; ...
        'Calibration matters when GPD parameters are estimated (Choulakian & Stephens, 2001). The simulated p-value is the fraction of simulated statistics at least as large as the observed one. The simulation holds the fitted parameters fixed. The fast approximation has no fitted-GPD calibration here. Both p-values are screening aids.'; ...
        ''; ...
        'The magenta curve on the right ranks thresholds. The default weights favour lower BIC (25%), larger p-values (35%), greater mean excess linearity (25%) and steadier local ξ (15%). A higher score indicates a more favourable combination of these diagnostics.'; ...
        ''; ...
        'Reading the selection'; ...
        ''; ...
        'Strict EVT takes the highest score from the first stable ξ window’s start onward. By default the range of ξ must be at most 0.06 across six consecutive valid grid points. The winner can lie beyond the window. If strict selection is off or unavailable, the first stable five-point window for ξ and β takes priority. Otherwise the highest score wins. Tab 11 gives the rule used. Check isolated maxima against the sample size in Tab 2.'; ...
        ''; ...
        'References'; ...
        ''; ...
        'Akaike, H. (1974). A new look at the statistical model identification. IEEE Transactions on Automatic Control, 19(6), 716–723. https://doi.org/10.1109/TAC.1974.1100705'; ...
        ''; ...
        'Choulakian, V., & Stephens, M. A. (2001). Goodness-of-fit tests for the generalized Pareto distribution. Technometrics, 43(4), 478–484. https://doi.org/10.1198/00401700152672573'; ...
        ''; ...
        'Schwarz, G. (1978). Estimating the dimension of a model. The Annals of Statistics, 6(2), 461–464. https://doi.org/10.1214/aos/1176344136'; ...
    };
case 6  % Tab 4
    lines = { ...
        'Tab 4 · Quantiles and survival'; ...
        ''; ...
        'These plots assess the fitted generalised Pareto distribution (GPD) at the selected threshold u*. Both use retained excesses Y = X − u*. In negative mode X is the magnitude of a negative rate, so stronger decreases appear farther to the right. Grey traces or points represent earlier runs when available.'; ...
        ''; ...
        'Upper plot · Quantile–quantile comparison'; ...
        ''; ...
        'The horizontal axis gives theoretical GPD quantiles. The vertical axis gives ordered observed excesses in the same rate units. Each blue point pairs a model quantile with the observation at the matching rank. The black diagonal shows equality (Coles, 2001).'; ...
        ''; ...
        'A sequence of points close to the diagonal supports the fit. If the largest points bend above it, the model underestimates large excesses. If they fall below it, the model overestimates them. One isolated point is weak evidence, particularly when only a few peaks remain.'; ...
        ''; ...
        'Lower plot · Tail survival'; ...
        ''; ...
        'The horizontal axis gives excess size y. The logarithmic vertical axis shows the chance of exceeding y given that X already exceeded u*. The black line is fitted GPD survival. The blue points show empirical rank fractions. With n ordered excesses, the point at rank i has height (n − i + 1)/n. The largest observation therefore appears at 1/n.'; ...
        ''; ...
        'Each step from 0.1 to 0.01 represents a tenfold drop. Blue points consistently above the line at large y suggest that the fit assigns too little probability to large excesses. The fitted curve has a display floor of 10⁻⁹.'; ...
        ''; ...
        'Cross-check'; ...
        ''; ...
        'If both panels suggest underestimation, check the largest observations, review the peak count and compare a nearby threshold supported by Tab 2. Similar patterns across runs deserve more attention than one isolated discrepancy. Conditional tail probabilities describe retained excesses. Flood recurrence requires separate evidence on timing and independence (Davison & Smith, 1990).'; ...
        ''; ...
        'References'; ...
        ''; ...
        'Coles, S. (2001). An introduction to statistical modeling of extreme values. Springer. https://doi.org/10.1007/978-1-4471-3675-0'; ...
        ''; ...
        'Davison, A. C., & Smith, R. L. (1990). Models for exceedances over high thresholds. Journal of the Royal Statistical Society: Series B (Methodological), 52(3), 393–425. https://doi.org/10.1111/j.2517-6161.1990.tb01796.x'; ...
    };
case 7  % Tab 5
    lines = { ...
        'Tab 5 · Tail histogram and density'; ...
        ''; ...
        'The histogram compares the observed distribution of retained excesses with the fitted generalised Pareto distribution (GPD) at u*. It complements the comparisons of ranks and probabilities in Tab 4 (Coles, 2001).'; ...
        ''; ...
        'Axes and bars'; ...
        ''; ...
        'The horizontal axis gives y = X − u* in rate units. Zero is the fitted boundary. In negative mode a rate of −0.08 km²/day at u* = 0.05 km²/day has X = 0.08 and appears at y = 0.03 km²/day. The original signed rates appear in Tab 1.'; ...
        ''; ...
        'The vertical axis measures probability density per unit of excess. A blue bar has height equal to its count divided by the retained sample size and the bin width. Its area gives the fraction in that bin. For example, a height of 4 over a width of 0.05 accounts for 20% of the peaks. The total area is one.'; ...
        ''; ...
        'Black curve · Fitted density'; ...
        ''; ...
        'The curve shows the fitted GPD density. Its area over a bin gives the model probability for that interval. The title reports ξ (shape) and β (scale). Positive ξ gives a heavy upper tail, zero gives exponential decay and negative ξ gives a finite upper endpoint at −β/ξ on the excess scale.'; ...
        ''; ...
        'Judging agreement'; ...
        ''; ...
        'Look for a curve that follows the broad distribution of bar areas. The model need not cross every bar top. An isolated empty bin or a tall first bar can reflect bin width, rounding or limited data. Persistent shoulders or several groups of peaks can signal distinct processes or measurement regimes.'; ...
        ''; ...
        'Check any persistent mismatch against the original observations and the Q–Q and survival plots. Tab 5 evaluates a single fit. A defensible threshold also needs evidence of stability over neighbouring thresholds and enough peaks to describe the tail (Scarrott & MacDonald, 2012).'; ...
        ''; ...
        'References'; ...
        ''; ...
        'Coles, S. (2001). An introduction to statistical modeling of extreme values. Springer. https://doi.org/10.1007/978-1-4471-3675-0'; ...
        ''; ...
        'Scarrott, C., & MacDonald, A. (2012). A review of extreme value threshold estimation and uncertainty quantification. REVSTAT – Statistical Journal, 10(1), 33–60. https://doi.org/10.57805/revstat.v10i1.110'; ...
    };
case 8  % Tab 6 · Body density and cumulative distribution
    lines = { ...
        'Tab 6 · Body density and cumulative distribution'; ...
        ''; ...
        'The body contains the observations on the non-exceeding side of the selected boundary. In'; ...
        'positive mode this means rate ≤ u*. In negative mode it means rate ≥ −u*. The absolute-mode'; ...
        'body fit uses 0 < |rate| ≤ u*.'; ...
        ''; ...
        'CANDIDATE DISTRIBUTIONS'; ...
        'Signed modes compare normal, logistic, location-scale t, Laplace, Cauchy and skewed t'; ...
        'distributions. The truncated t option is disabled in this version.'; ...
        ''; ...
        'Absolute mode compares Weibull, gamma, lognormal, exponential, half-normal and Rayleigh'; ...
        'distributions. The body fit excludes zero magnitudes. The split table still retains finite'; ...
        'zero rates.'; ...
        ''; ...
        'READING THE PANELS'; ...
        'The density curves show local departures from the histogram. The empirical cumulative'; ...
        'distribution function (ECDF) shows the proportion of observations at or below each value.'; ...
        'The P–P plot compares cumulative probabilities, while the Q–Q plots in Tab 7 compare'; ...
        'quantiles.'; ...
        ''; ...
        'AIC and BIC compare models on the same body observations. The reported best model has the'; ...
        'lowest finite BIC. The report includes fitted parameters. A failed fit provides no usable'; ...
        'basis for comparison.'; ...
    };
case 9  % Tab 7 · Body quantiles and tail behaviour
    lines = { ...
        'Tab 7 · Body quantiles and tail behaviour'; ...
        ''; ...
        'The Q–Q panels compare each fitted model’s theoretical quantiles with the empirical'; ...
        'quantiles of the body data. A model can reproduce the centre closely while missing the'; ...
        'observations nearest the threshold.'; ...
        ''; ...
        'PATTERNS IN THE QUANTILES'; ...
        'A near-linear trace along the diagonal suggests agreement. A vertical offset indicates a'; ...
        'location difference. A change in slope indicates a difference in scale. Curvature near one'; ...
        'end suggests that the model represents that side of the distribution less closely.'; ...
        ''; ...
        'THE TWO TAILS'; ...
        'The right-hand survival plot compares P(X > x) for larger values. The left-hand cumulative'; ...
        'plot compares P(X ≤ x) for smaller values. Each shows how observed frequencies change near'; ...
        'the limits of the fitted body.'; ...
        ''; ...
        'The BIC ranking in Tab 6 and the graphical evidence here are complementary. A small'; ...
        'difference in BIC may matter less than a persistent mismatch near the part of the'; ...
        'distribution relevant to the study.'; ...
    };
case 10  % Tab 8 · Combined model and probability
    lines = { ...
        'Tab 8 · Combined model and probability'; ...
        ''; ...
        'The histogram shows counts on the left axis. The body and tail curves use the density axis'; ...
        'on the right. The sign of the plotted boundary follows the selected tail. In absolute mode'; ...
        'the horizontal axis shows magnitudes.'; ...
        ''; ...
        'TWO THRESHOLDS'; ...
        'u* is the POT threshold. PDF-u* marks a sustained departure between empirical and fitted'; ...
        'body densities. The comparison uses the change in the log-density ratio relative to the'; ...
        'inner half of the body. When a departure cannot be resolved, PDF-u* can coincide with u*.'; ...
        'The second marker is diagnostic. Each of three consecutive bins beyond the median'; ...
        'must contain at least 20 observations and show a departure in log-density ratio'; ...
        'exceeding max(0.55, 3.5/√count) in absolute value relative to the baseline.'; ...
        'The report lists any gpfit warnings. Review a boundary warning at the selected'; ...
        'u* before interpreting standard errors or confidence intervals.'; ...
        ''; ...
        'PROBABILITY AT A CHOSEN MAGNITUDE'; ...
        'For v ≥ u*, the calculator combines the observed exceedance fraction with the fitted'; ...
        'conditional survival at y = v − u*. The event represented is rate > v, rate < −v or |rate|'; ...
        '> v, according to the selected mode.'; ...
        ''; ...
        'For example, if 5% of samples exceed u* and the fitted conditional survival is 0.2, the'; ...
        'estimated probability is 0.05 × 0.2 = 0.01. Its reciprocal is 100 sample intervals. Missing'; ...
        'observations, dependence and declustering limit the interpretation of this quantity as a'; ...
        'waiting time.'; ...
        ''; ...
        'The reciprocal is a sample-based diagnostic. An estimate of flood recurrence also requires'; ...
        'a consistent definition of independent events and observation time.'; ...
    };
case 11  % Tab 9 · River-level change
    lines = { ...
        'Tab 9 · River-level change'; ...
        ''; ...
        'COLUMNS AND CONTROLS'; ...
        'Level represents the declared series. Raw Level is optional. Detection uses the signed'; ...
        'dL/dT series and a cross-correlation column. Optional dL and dT values describe each'; ...
        'observation.'; ...
        ''; ...
        'Checkboxes display reference lines. Add registers a custom threshold. Apply activates a'; ...
        'threshold, updates the exceedance preview and clears the earlier classification. Run GLOF'; ...
        'Algorithm starts a new classification. Export remains unavailable until a run yields'; ...
        'accepted events.'; ...
        ''; ...
        'TIMING AND PAIRING'; ...
        'Plot X-axis changes only the display. Event basis controls declustering and pairing. In IDs'; ...
        'mode, gapSamples measures ID differences. The hours-per-ID factor converts the pairing gap'; ...
        'to hours. In Datetime mode, gapSamples and λ both use hours.'; ...
        ''; ...
        'Each sign is clustered separately. A separation equal to gapSamples remains within the'; ...
        'cluster. A missing, repeated or decreasing timing coordinate breaks continuity. The'; ...
        'strongest exceedance of each cluster appears in Export Declustered.'; ...
        ''; ...
        'In source order, a positive cluster pairs with the nearest unused later negative cluster'; ...
        'when the gap from positive end to negative start is at most λ. Equality qualifies. The'; ...
        'event interval extends from positive start through negative end, including both rows.'; ...
        ''; ...
        'RESULTS AND SOURCE ROWS'; ...
        'The maximum finite cross-correlation must reach the selected cutoff. Red bands denote'; ...
        'accepted pairs. Grey bands denote pairs that pass the gap test but fail the correlation'; ...
        'test. GLOF_ID numbers accepted events in order.'; ...
        ''; ...
        'Level, Raw Level and cross-correlation each have an independent maximum over the interval.'; ...
        'The first tied value determines its row. Missing raw observations leave the maximum and its'; ...
        'location blank. An unmapped raw column omits those fields. Signed rate peaks belong to the'; ...
        'paired clusters.'; ...
        ''; ...
        'The export preserves IDs, timestamps and source rows for the interval boundaries and peaks.'; ...
        'Pair_Gap_Hours measures the gap between clusters. The full event can last longer than λ.'; ...
    };
case 12  % Tab 10 · Lake-area change
    lines = { ...
        'Tab 10 · Lake-area change'; ...
        ''; ...
        'DATA AND TIMING'; ...
        'Area Change uses a negative dA/dT threshold. The upper panels show area and rate. The lower'; ...
        'panel relates signed dA to positive dT on a logarithmic time axis. A nonpositive step'; ...
        'cannot pass the time criterion.'; ...
        ''; ...
        'Decluster gap is independent of the plot axis and the POT / MAD checkbox.'; ...
        'Row gaps use gapSamples from the left panel. ID gaps use the numeric ID difference.'; ...
        'Hours and days use elapsed time from Datetime. The gap box shows the active value.'; ...
        'ID and time modes require complete, strictly increasing coordinates. The first'; ...
        'invalid source row appears in the preview. A labelled subtotal at the foot of the'; ...
        'area worksheet is excluded when the first populated cell says subtotal.'; ...
        ''; ...
        'With Merge adjacent exceedance rows first enabled, each consecutive run below the'; ...
        'threshold contributes its most negative rate, even across a long time interval.'; ...
        'With this option off, the gap applies directly to all below-threshold observations.'; ...
        'Neighbouring values separated by at most the gap form a chain. Each chain retains'; ...
        'its most negative rate. A tie retains the first observation. The preview reports'; ...
        'the grouping steps. A new classification requires a separate Run.'; ...
        ''; ...
        'One drainage may appear in several images. For example, images on days 0, 1 and 3'; ...
        'give intervals of one and two days. If both rates cross the negative threshold, a'; ...
        'two-day gap links them even with adjacent merging off. The group contributes one'; ...
        'minimum. C2 then tests the dT of that minimum against the STSI limit. Unequal'; ...
        'intervals alone do not split the group or disqualify an observation.'; ...
        ''; ...
        'AREA AND TIME UNITS'; ...
        'Area and dA can be in m² or km². For example, Area (Km2), dA (Km2), dT (days) and dAdT (Km2/d) give km², days and km²/day. Case does not matter. A threshold of −0.054 km²/day is equivalent to −54,000 m²/day. The program displays the units and leaves all numbers unchanged.'; ...
        ''; ...
        'When a header omits units, the program uses compatible related headers. It also checks positive dT values against elapsed times between successive timestamps. With at least two usable intervals, 90% must agree within 1% to infer days or hours. A question mark identifies an unresolved unit. A warning calls for a check of inconsistent mappings, headers or times.'; ...
        ''; ...
        'The STSI limit always uses the units of dT. A 21-day limit is 504 hours for hourly dT. Choosing hours for the declustering gap changes only the grouping rule. Before classification, check that dA and its uncertainty share units and that the threshold and rate uncertainty use the rate units. Existing limits are never converted automatically.'; ...
        ''; ...
        'Header matching favours explicit 2X error fields.'; ...
        'The selected error columns supply the bounds directly. The STSI limit uses dT units.'; ...
        ''; ...
        'CLASSIFICATION'; ...
        'C0 is a declustered minimum r below the applied negative threshold u.'; ...
        'C1 requires |dA| > dA_Error for the same observation.'; ...
        'C2 requires 0 < dT < STSI, with dT and STSI in the same units.'; ...
        ''; ...
        'The supplied uncertainty bounds enter directly. Area uncertainty and rate uncertainty have'; ...
        'different units. With rate tiers off, C1 and C2 qualify a C0 candidate.'; ...
        ''; ...
        'When tiers are enabled, e is the nonnegative dA/dT_Error at the candidate row. Both tiers'; ...
        'require C1 and C2.'; ...
        'GLOF           r < u − e'; ...
        'Potential      u − e ≤ r < u − e/2'; ...
        ''; ...
        'For u = −1 and e = 2, a rate of −4 qualifies for the GLOF tier, −3 for the potential tier'; ...
        'and −2 for neither. An unavailable rate-error column prevents tiered classification.'; ...
        ''; ...
        'READING THE TABLE'; ...
        'Gold and white stars distinguish GLOF and potential candidates. The export includes all C0'; ...
        'rows. A blank Class indicates that neither tier was assigned. The criterion flags remain'; ...
        'available for inspection. The num field is the candidate sequence number. Source_Row refers'; ...
        'to the input table.'; ...
    };
case 13  % Tab 11 · Summary and exports
    lines = { ...
        'Tab 11 · Summary and exports'; ...
        ''; ...
        'The summary relates the dataset and selected rate column to the fitted model. The first'; ...
        'section describes the signed observations. The next sections give the threshold choice,'; ...
        'tail estimates, body-model ranking and analysis settings.'; ...
        ''; ...
        'COMPARING RUNS'; ...
        'The recorded selection reason identifies the rule that produced u*. The raw and retained'; ...
        'counts help explain changes after declustering. Differences in estimates can reflect a'; ...
        'change in the sample, threshold grid or time spacing.'; ...
        ''; ...
        'OUTPUT FILES'; ...
        'Export report + params saves the fitted parameters, short report and summary. Export split'; ...
        'tables separates finite body and tail rows using the original rates. The split retains all'; ...
        'exceedances even when the fit used only cluster peaks.'; ...
        ''; ...
        'Event exports in Tabs 9 and 10 contain distinct tables. A river event occupies one accepted'; ...
        'interval. A lake-area candidate occupies one declustered minimum. Source rows, IDs and'; ...
        'timestamps distinguish observations across exports.'; ...
        ''; ...
        'Distinct base names keep analyses separate. Reusing an event workbook replaces its first'; ...
        'worksheet. The local log contains input paths and belongs with the private research record.'; ...
    };
case 14  % Glossary and statistical relationships
    lines = { ...
        'Glossary and statistical relationships'; ...
        ''; ...
        'EXTREME-VALUE THEORY AND PEAKS OVER THRESHOLD'; ...
        'Extreme-value theory (EVT) describes limiting behaviour in the tails of distributions.'; ...
        'Peaks over threshold (POT) models positive excesses over a sufficiently high boundary.'; ...
        'Declustering reduces the contribution of adjacent extremes from a single episode.'; ...
        ''; ...
        'GENERALISED PARETO DISTRIBUTION'; ...
        'For excess y ≥ 0, scale β > 0 and shape ξ, the cumulative distribution is'; ...
        'F(y) = 1 − (1 + ξy/β)^(−1/ξ) for ξ ≠ 0 and 1 + ξy/β > 0.'; ...
        'F(y) = 1 − exp(−y/β) for ξ = 0.'; ...
        ''; ...
        'Positive ξ implies a heavy upper tail. Zero gives exponential decay. Negative ξ implies a'; ...
        'finite endpoint at −β/ξ on the excess scale. The mean excess exists for ξ < 1 and equals'; ...
        'β/(1 − ξ).'; ...
        ''; ...
        'MODEL DIAGNOSTICS'; ...
        'MRL is mean residual life. A Q–Q plot compares quantiles. A P–P plot compares'; ...
        'probabilities. AIC and BIC balance model fit against the number of fitted parameters.'; ...
        'Anderson–Darling (AD) measures differences between cumulative distributions with emphasis'; ...
        'on the tails.'; ...
        ''; ...
        'EVENT TERMINOLOGY'; ...
        'A cluster groups exceedances under a separation rule. A peak identifies one representative'; ...
        'row. An interval covers the observations between its endpoints. A GLOF candidate is a'; ...
        'statistical classification that requires independent hydrological or satellite evidence.'; ...
    };
case 15  % Median absolute deviation
    lines = { ...
        'Median absolute deviation'; ...
        ''; ...
        'The median absolute deviation (MAD) describes the typical absolute distance from the'; ...
        'median. A small number of extreme observations usually has less influence on this measure'; ...
        'than on the standard deviation.'; ...
        ''; ...
        'CALCULATION'; ...
        'm = median(X)'; ...
        'MAD = median(|X − m|)'; ...
        'Scaled MAD = b × MAD'; ...
        'Lower and upper thresholds = m ± k × b × MAD'; ...
        ''; ...
        'For a normal distribution, b = 1 / Φ⁻¹(0.75) ≈ 1.4826 gives a scale comparable to the'; ...
        'standard deviation. The default k is 3.5. A larger k places the bounds farther from the'; ...
        'centre and generally reduces the exceedance count.'; ...
        ''; ...
        'WORKED EXAMPLE'; ...
        'For a median rate of 0.002 m/h and MAD of 0.004 m/h, the scaled MAD is approximately'; ...
        '0.00593 m/h. At k = 3.5 the bounds are approximately −0.0188 and +0.0228 m/h.'; ...
        ''; ...
        'INTERPRETATION'; ...
        'The panel reports finite observations, the median, dispersion, thresholds, counts and'; ...
        'empirical proportions. Declustering uses distances in the original row sequence. A zero MAD'; ...
        'makes the two limits coincide and can reflect repeated or rounded measurements.'; ...
        ''; ...
        'MAD provides a symmetric reference around the median. The POT model describes the selected'; ...
        'tail. A marked difference between the two approaches can reflect asymmetry, time dependence'; ...
        'or an unusually heavy tail.'; ...
    };
case 16
    lines = { ...
        'References · Statistical diagnostics'; ...
        ''; ...
        'Akaike, H. (1974). A new look at the statistical model identification. IEEE Transactions on Automatic Control, 19(6), 716–723. https://doi.org/10.1109/TAC.1974.1100705'; ...
        ''; ...
        'Choulakian, V., & Stephens, M. A. (2001). Goodness-of-fit tests for the generalized Pareto distribution. Technometrics, 43(4), 478–484. https://doi.org/10.1198/00401700152672573'; ...
        ''; ...
        'Coles, S. (2001). An introduction to statistical modeling of extreme values. Springer. https://doi.org/10.1007/978-1-4471-3675-0'; ...
        ''; ...
        'Davison, A. C., & Smith, R. L. (1990). Models for exceedances over high thresholds. Journal of the Royal Statistical Society: Series B (Methodological), 52(3), 393–425. https://doi.org/10.1111/j.2517-6161.1990.tb01796.x'; ...
        ''; ...
        'Scarrott, C., & MacDonald, A. (2012). A review of extreme value threshold estimation and uncertainty quantification. REVSTAT – Statistical Journal, 10(1), 33–60. https://doi.org/10.57805/revstat.v10i1.110'; ...
        ''; ...
        'Schwarz, G. (1978). Estimating the dimension of a model. The Annals of Statistics, 6(2), 461–464. https://doi.org/10.1214/aos/1176344136'; ...
    };
otherwise
    lines = {'Section unavailable.'};
end
lines = cellstr(lines);
end

function regression753()
% Exercises production routines without a GUI. Only temporary files are used.
opts=struct('eventBasis','IDs','idToHours',1,'gapSamples',1, ...
    'useDEthreshA',true,'gapModeA','rows','gapTimeA',24,'mergeRunsA',true);
ID=[100;101;102;103;124;125;126;127];
Datetime=datetime(2020,1,1)+hours(ID-100);
Level=[88;2;4;10;8;2;1;99];
Rate=[0;2;4;0;0;-5;-2;0];
XCorr=[1;0;0;.3;.5;0;0;1];
T=table(ID,Datetime,Level,Rate,XCorr);
C=extractColData(T,'ID','XCorr','Level','Rate','(none)','(none)');
[G,P,b]=detectRiver(C,opts,1,-1,23,.5);
assert(numel(G)==1 && numel(P)==1 && isnan(G.maxRawLevelI));
A=riverTable(G,C);
assert(~any(strcmp('Max_Raw_Level',A.Properties.VariableNames)));
assert(A.Start_Row==2 && A.End_Row==7 && A.Pair_Gap_Hours==23);
assert(A.Interval_Start==101 && A.Interval_End==126 && A.Max_Level_ID==103);
assert(A.Max_dLdT_ID==102 && A.Min_dLdT_ID==125 && A.Max_XCorr_ID==124);
assert(A.Interval_Start_Datetime==Datetime(2) && A.Interval_End_Datetime==Datetime(7));
assert(A.Max_dLdT_Datetime==Datetime(3) && A.Min_dLdT_Datetime==Datetime(6));
assert(A.Max_XCorr_Datetime==Datetime(5) && A.Max_Level_Datetime==Datetime(4));
assert(~isempty(buildGLOFReport(G,P,struct('colData',C),23,.5,23,1,b)));
assert(~isempty(optionalNumber([],4,'%.5g')));
assert(isempty(detectRiver(C,opts,1,-1,22.99,.5)));
assert(isempty(detectRiver(C,opts,1,-1,23,.51)));
assert(isempty(detectRiver(C,opts,9,-1,23,.5)));
assert(isempty(detectRiver(C,opts,1,-9,23,.5)));
C.rawLevel=NaN(8,1); C.areaLevel=NaN(8,1);
B=riverTable(detectRiver(C,opts,1,-1,23,.5),C);
assert(isnan(B.Max_Level_ID) && isnat(B.Max_Level_Datetime));
assert(isnan(B.Max_Raw_Level) && isnan(B.Max_Raw_Level_ID) && isnat(B.Max_Raw_Level_Datetime));
C.areaLevel=Level; C.rawLevel=[100;1;3;NaN;9;9;4;100];
B=riverTable(detectRiver(C,opts,1,-1,23,.5),C);
assert(B.Max_Raw_Level==9 && B.Max_Raw_Level_ID==124 && B.Max_Raw_Level_Datetime==Datetime(5));
assert(B.Max_Level_ID~=B.Max_Raw_Level_ID);
C.idTime(4)=NaN;
assert(isempty(detectRiver(C,opts,1,-1,23,.5)));
opts.eventBasis='Datetime'; opts.idToHours=3;
G=detectRiver(C,opts,1,-1,23,.5);
assert(numel(G)==1 && G.maxLevelI==4);
C.dtCol(4)=NaT;
assert(isempty(detectRiver(C,opts,1,-1,23,.5)));
C.dtCol=Datetime; C.idTime=ID; C.dtCol(4)=Datetime(3);
assert(isempty(detectRiver(C,opts,1,-1,23,.5)));
opts.eventBasis='IDs'; opts.idToHours=.5;
assert(numel(detectRiver(C,opts,1,-1,11.5,.5))==1);
C.dtCol=Datetime; C.rate=[-4;0;-3;0;-2;0;-5;0];
C.deltaVal=-ones(8,1); C.deltaT=2*ones(8,1); C.deltaT(7)=5;
C.dErr=2*ones(8,1); C.dAErr=.5*ones(8,1);
H=detectArea(C,opts,-1,5); D=areaTable(H,true);
assert(height(D)==4 && isequal(D.GLOF,[1;0;0;0]) && isequal(D.Potential,[0;1;0;0]));
assert(isequal(D.ID,ID(1:2:7)) && all(D.Datetime==Datetime(1:2:7)));
assert(~D.C2(4) && ~D.C0c(3));
C.deltaT(1)=0; C.dAErr(3)=1; C.dErr(7)=-1;
H=detectArea(C,opts,-1,5);
assert(~H(1).passC2 && ~H(2).passC1 && ~H(4).passC0b);
C.dErr=[]; mustFail(@()detectArea(C,opts,-1,5),'Rate tiers');
opts.useDEthreshA=false; opts.gapModeA='hours'; C.dtCol(3)=NaT;
mustFail(@()detectArea(C,opts,-1,5),'Time gaps');
opts.gapModeA='rows'; C.rate(2)=-7;
H=detectArea(C,opts,-1,5);
assert(numel(H)==3 && H(1).idx==2);
checkAreaInputs();
M=compute_mad([0;0;4;NaN;5;0;0],3,1,true,1);
assert(M.nUpperDecl==2);
[body,tail]=splitTable(T,'Rate','negative',2);
assert(height(tail)==1 && height(body)==7 && tail.ID==125);
assert(gpSurvival(4,-.5,2)==0 && abs(gpSurvival(2,0,2)-exp(-1))<1e-12);
% Exercise long-to-short workbook replacement, including optional columns.
tmp=[tempname '.xlsx']; clean=onCleanup(@()removeTestFile(tmp));
saveResults([B;B],tmp);
saveResults(A,tmp);
R=readtable(tmp,'VariableNamingRule','preserve');
assert(height(R)==1 && width(R)==width(A) && R.Interval_End==126 && R.Max_Level_ID==103);
assert(~any(strcmp('Max_Raw_Level',R.Properties.VariableNames)));
assert(isequal(parseDatetimeCol(R.Max_XCorr_Datetime),Datetime(5)));
fprintf('PASS  GLOFITOS 7.5.3 core and Excel regression tests. GUI review is separate.\n');
end

function checkAreaInputs()
hShort=areaColumns(["Area (KM²)","dA","dT_h","dAdT (KM²/h)"]);
assert(hShort.step=="dT_h" && hShort.rate=="dAdT (KM²/h)");
ts=datetime(2024,1,1)+days([0;1;3;7]);
for h=["Area (KM2)","Area (Km²)","Area [km^2]","Area_km"]
    U=areaDisplayUnits([h,"dA (Km2)","dAdT (Km2/d)","dT (days)"],[0;1;2;4],ts);
    assert(strcmp(U.area,'km²') && strcmp(U.rate,'km²/day') && ~U.conflict);
end
U=areaDisplayUnits(["Area (m²)","dA","dA/dT","dT"],[0;24;48;96],ts);
assert(strcmp(U.rate,'m²/h') && strcmp(U.time,'hours') && ~U.conflict);
U=areaDisplayUnits(["Area (m2)","dA","dAdT (km2/h)","dT (days)"],[0;1;2;4],ts);
assert(U.conflict && strcmp(U.area,'m²') && strcmp(U.rate,'km²/h'));
U=areaDisplayUnits(["Area","dA","dA/dT","dT"],[],[]);
assert(strcmp(U.area,'?') && strcmp(U.time,'?'));
U=areaDisplayUnits(["Area (km²)","dA","dA/dT","dT (h)"],[0;1;2;4],ts);
assert(U.conflict && strcmp(U.time,'hours'));
h=areaColumns(["ID","Date (dd-mm-yyyy)","dT (days)","Area (Km2)","dA (Km2)", ...
    "dA_%","2X_dA/dT_ERROR","dAdT (Km2/d)","dA_ERROR","2X_dA_ERROR","dA/dT_ERROR","C_dA/dT>u*"]);
assert(h.area=="Area (Km2)" && h.rate=="dAdT (Km2/d)" && h.step=="dT (days)");
assert(h.change=="dA (Km2)" && h.areaError=="2X_dA_ERROR" && h.rateError=="2X_dA/dT_ERROR");
for field=["DA / DT","dA_per_dT","dA (km2) / dT (days)","DA_DT","ΔA/ΔT"]
    h=areaColumns(["ID","Date","Area error","Lake Area [km2]","dA/dT_Error",field]);
    assert(h.area=="Lake Area [km2]" && h.rate==field);
end
h=areaColumns(["ID","Date","dA_Error","Area A","Area B","dA/dT_Error"]);
assert(h.area=="(none)" && h.rate=="(none)");
tmp=[tempname '.xlsx']; cleanupFile=onCleanup(@()removeTestFile(tmp));
writecell({'ID','Area','dAdT';0,1,0;1,.5,-.5;'subtotal',99,12},tmp);
T=readObservationTable(tmp);
assert(height(T)==2 && T.dAdT(2)==-.5,'A subtotal was treated as an observation.');
% Sparse summary with a label outside the ID column and numeric counters.
tmp2=[tempname '.xlsx']; cleanupSecond=onCleanup(@()removeTestFile(tmp2));
cells={'ID','Date','Area','dAdT','Info','Count'; ...
    0,datetime(2024,1,1),5,0,'A',0; ...
    1,datetime(2024,1,2),3,-2,'B',1; ...
    2,datetime(2024,1,4),0,-1.5,'C',1; ...
    '','','','','Subtotal',2};
writecell(cells,tmp2);
[U,excluded]=readObservationTable(tmp2);
assert(excluded && height(U)==3 && U.ID(end)==2);
V=struct('n',3,'rate',U.dAdT,'idTime',U.ID,'dtCol',U.Date);
settings=struct('mergeRunsA',false,'gapModeA','days','gapTimeA',2,'gapSamples',1);
for mode={'days','hours','ID units','rows'}
    settings.gapModeA=mode{1};
    if strcmp(mode{1},'hours'), settings.gapTimeA=48; end
    if strcmp(mode{1},'ID units'), settings.gapTimeA=1; end
    assert(isequal(areaCandidates(V,settings,-1),2));
end
assert(isSubtotalRow({NaN,NaT,' Sub-total: ',6}));
assert(~isSubtotalRow({2,NaT,'subtotal',6}) && ~isSubtotalRow({NaN,NaT,6}));
V.dtCol=parseDatetimeCol(V.dtCol); V.dtCol(3)=NaT;
settings.gapModeA='days';
[~,~,err]=areaCandidates(V,settings,-1);
assert(contains(err,'source row 3'));
D=struct('uVec',[1;2],'nExc',[10;6],'xi',[.1;-1], ...
    'fitNotice',["";"Boundary point"],'iBest',1,'uBest',1);
lines=appendFitNotices({},D,true);
assert(contains(lines{1},'No gpfit warning') && contains(lines{end},'n = 6'));
D.iBest=2; D.uBest=2; lines=appendFitNotices({},D,false);
assert(contains(lines{1},'WARNING at selected'));

C=struct('n',5,'idTime',[10;11;50;60;80],'rate',[-3;0;-5;0;-4], ...
    'dtCol',datetime(2024,1,1)+hours([0;1;24;25;49]));
o=struct('gapModeA','rows','gapSamples',2,'gapTimeA',24,'mergeRunsA',true);
assert(isequal(areaCandidates(C,o,-1),3));
o.gapModeA='ID units'; assert(isequal(areaCandidates(C,o,-1),[1;3;5]));
o.gapTimeA=30; assert(isequal(areaCandidates(C,o,-1),[1;3]));
o.gapModeA='hours'; o.gapTimeA=24;
assert(isequal(areaCandidates(C,o,-1),[3;5]));
o.gapModeA='days'; o.gapTimeA=1;
assert(isequal(areaCandidates(C,o,-1),[3;5]));
o.gapTimeA=0; C.rate(2)=-5;
assert(isequal(areaCandidates(C,o,-1),[2;5]));
o.mergeRunsA=false; assert(isequal(areaCandidates(C,o,-1),[1;2;3;5]));
C.dtCol(3)=C.dtCol(2); [idx,~,reason]=areaCandidates(C,o,-1);
assert(isempty(idx) && contains(reason,'row 3'));
o.gapModeA='ID units'; C.idTime(4)=NaN;
[idx,~,reason]=areaCandidates(C,o,-1);
assert(isempty(idx) && contains(reason,'row 4'));

% One lake drainage observed over consecutive one-day and two-day intervals.
Q=struct('n',3,'idTime',[1;2;3],'rate',[0;-2;-3], ...
    'dtCol',datetime(2024,1,1)+days([0;1;3]),'deltaT',[0;1;2], ...
    'areaLevel',[12;10;4],'deltaVal',[0;-2;-6], ...
    'dAErr',[0;.1;.1],'dErr',[0;.1;.05]);
o=struct('gapModeA','days','gapTimeA',2,'mergeRunsA',false,'useDEthreshA',true);
H=detectArea(Q,o,-1,3);
assert(isscalar(H) && H.idx==3 && H.dT==2 && H.isGLOF);
H=detectArea(Q,o,-1,2);
assert(isscalar(H) && H.idx==3 && ~H.passC2 && ~H.isGLOF);
o.gapTimeA=1;
assert(numel(detectArea(Q,o,-1,3))==2);
o.mergeRunsA=true;
H=detectArea(Q,o,-1,3);
assert(isscalar(H) && H.idx==3 && H.isGLOF);
end

function mustFail(f,fragment)
try
    f();
catch ME
    assert(contains(ME.message,fragment),ME.message);
    return;
end
error('Expected validation to reject the input.');
end

function removeTestFile(path)
if isfile(path), delete(path); end
end

function shadeInterval(axH,x,y,varargin)
if any(ismissing(x)), return; end
if isdatetime(x), x=ruler2num(x,axH.XAxis); end
patch(axH,x,y,varargin{:});
end
