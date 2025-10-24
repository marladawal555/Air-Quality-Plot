% air_quality_plot.m
% Quick-plot script for UCI AirQualityUCI dataset
% - Place AirQualityUCI.csv in the same folder as this script
% - Runs offline, creates 'plots' folder and exports PNG and PDF

clear; close all; clc;

% Filename expected in current folder
csvFile = 'AirQualityUCI.csv';

if ~isfile(csvFile)
    error('Data file "%s" not found in current folder. See README for download instructions.', csvFile);
end

% Attempt to read table robustly (UCI CSV uses semicolons and comma decimal)
opts = detectImportOptions(csvFile,'Delimiter',';');
% Some MATLAB versions can't detect decimal separator automatically.
% Try two ways: with DecimalSeparator = ',' and default.
tbl = [];
try
    opts = setvaropts(opts, opts.VariableNames, 'WhitespaceRule', 'preserve');
    opts = setvaropts(opts, opts.VariableNames, 'EmptyFieldRule', 'auto');
    % try with comma decimal (many versions of this dataset use commas)
    opts = setvaropts(opts, opts.VariableNames, 'DecimalSeparator', ',');
    tbl = readtable(csvFile, opts);
catch
    try
        % fallback: plain readtable with semicolon delim
        tbl = readtable(csvFile, 'Delimiter', ';', 'ReadVariableNames', true);
    catch ME
        rethrow(ME);
    end
end

% Remove any empty trailing column (some copies have an extra empty column)
if any(strcmp('', tbl.Properties.VariableNames))
    tbl(:, strcmp('', tbl.Properties.VariableNames)) = [];
end

% Show available variable names (for debugging / user info)
vars = tbl.Properties.VariableNames;

% The UCI dataset has 'Date' and 'Time' columns.
if ~all(ismember({'Date','Time'}, vars))
    error('Expected "Date" and "Time" columns not found. Available columns: %s', strjoin(vars,', '));
end

% Convert Date and Time to datetime
% Date format in dataset: 'DD/MM/YYYY'
% Time format often 'HH.MM.SS' (periods) or 'HH:MM:SS'
dateStrings = string(tbl.Date);
timeStrings = string(tbl.Time);

% Replace '.' in time with ':' so datetime recognizes it
timeStrings = strrep(timeStrings, '.', ':');

% Some time values may be missing or have whitespace — trim
timeStrings = strtrim(timeStrings);
dateStrings = strtrim(dateStrings);

% Combine
dtStrings = strcat(dateStrings, {' '}, timeStrings);

% Parse — allow multiple formats for robustness
try
    dt = datetime(dtStrings, 'InputFormat', 'dd/MM/yyyy HH:mm:ss', 'Locale','en_US');
catch
    try
        dt = datetime(dtStrings, 'InputFormat', 'dd/MM/yyyy HH:mm', 'Locale','en_US');
    catch
        % Last resort: let datetime infer
        dt = datetime(dtStrings);
    end
end

% Attach to table
tbl.DateTime = dt;

% Choose two sensors/pollutants to plot.
% Common columns in this dataset: 'CO(GT)', 'C6H6(GT)', 'NOx(GT)', 'NO2(GT)',
% 'PT08.S1(CO)', 'PT08.S2(NMHC)', ...
preferred = {'NO2(GT)', 'C6H6(GT)'}; % NO2 and benzene (C6H6) ground truth sensors

available = ismember(preferred, vars);
if ~all(available)
    % fallback: pick first two numeric columns (excluding Date/Time)
    numericVars = vars(varfun(@isnumeric, tbl, 'OutputFormat', 'uniform'));
    % If none numeric (possible due to import quirks), try all except Date/Time/DateTime
    if isempty(numericVars)
        candidateVars = setdiff(vars, {'Date','Time','DateTime'});
        % pick first two that are not text-ish
        chosen = candidateVars(1:min(2,length(candidateVars)));
    else
        chosen = numericVars(1:min(2,length(numericVars)));
    end
    sensor1 = chosen{1};
    if length(chosen) >= 2
        sensor2 = chosen{2};
    else
        error('Not enough numeric sensor columns detected to plot two series.');
    end
else
    sensor1 = preferred{1};
    sensor2 = preferred{2};
end

% Convert sensor columns to numeric if they are strings (handle comma decimal)
tbl.(sensor1) = convertToNumericColumn(tbl.(sensor1));
tbl.(sensor2) = convertToNumericColumn(tbl.(sensor2));

% Replace sentinel -200 with NaN (this dataset uses -200 as missing)
tbl.(sensor1)(tbl.(sensor1) == -200) = NaN;
tbl.(sensor2)(tbl.(sensor2) == -200) = NaN;

% Sort by DateTime just in case
[~, idxSort] = sort(tbl.DateTime);
tbl = tbl(idxSort, :);

% Select a 6-month window: take from first timestamp to +180 days
startDT = tbl.DateTime(find(~isnat(tbl.DateTime),1,'first'));
if isempty(startDT) || isnat(startDT)
    error('No valid DateTime values found.');
end
endDT = startDT + days(180);

mask = tbl.DateTime >= startDT & tbl.DateTime <= endDT;
if sum(mask) < 10
    warning('Less than 10 samples found in the first 6 months window. Using all data available.');
    mask = true(height(tbl),1);
end

t = tbl.DateTime(mask);
y1 = tbl.(sensor1)(mask);
y2 = tbl.(sensor2)(mask);

% Create plots directory
plotsDir = fullfile(pwd,'plots');
if ~isfolder(plotsDir)
    mkdir(plotsDir);
end

% Basic plot
figure('Visible','off','Units','normalized','Position',[0.1 0.1 0.7 0.5]);
plot(t, y1, '-','LineWidth',1.2);
hold on;
plot(t, y2, '-','LineWidth',1.2);
hold off;
grid on;
xlabel('Date');
ylabel('Concentration (dataset units)');
legend(sensor1, sensor2, 'Location','best');
title(sprintf('Time series of %s and %s\n(%s to %s)', sensor1, sensor2, datestr(min(t)), datestr(max(t))));
datetick('x','keeplimits'); % keep nice date labels if MATLAB supports it

% Improve x-axis tick density if too crowded
try
    ax = gca;
    ax.XTickLabelRotation = 15;
catch
    % ignore if older MATLAB
end

% Export PNG and PDF
baseName = sprintf('%s_vs_%s_%s_to_%s', sanitizeFilename(sensor1), sanitizeFilename(sensor2), datestr(min(t),'yyyymmdd'), datestr(max(t),'yyyymmdd'));
pngFile = fullfile(plotsDir, [baseName, '.png']);
pdfFile = fullfile(plotsDir, [baseName, '.pdf']);

% Use exportgraphics if available (better quality), otherwise saveas
try
    exportgraphics(gcf, pngFile, 'Resolution',300);
    exportgraphics(gcf, pdfFile);
catch
    % fallback
    saveas(gcf, pngFile);
    print(gcf, pdfFile, '-dpdf');
end

fprintf('Plots saved to:\n  %s\n  %s\n', pngFile, pdfFile);

% Also create a second plot with smoothed rolling average (optional)
fig2 = figure('Visible','off','Units','normalized','Position',[0.1 0.1 0.7 0.5]);
% simple moving average (window = 24 hours if hourly data)
window = 24;
y1s = movmean(y1, window, 'omitnan');
y2s = movmean(y2, window, 'omitnan');
plot(t, y1s, '-','LineWidth',1.5); hold on;
plot(t, y2s, '-','LineWidth',1.5); hold off;
grid on;
xlabel('Date');
ylabel('Smoothed concentration (moving avg)');
legend([sensor1 ' (MA)'], [sensor2 ' (MA)'], 'Location','best');
title(sprintf('24-hr moving average: %s and %s', sensor1, sensor2));
datetick('x','keeplimits');

baseName2 = [baseName, '_movmean24'];
pngFile2 = fullfile(plotsDir, [baseName2, '.png']);
pdfFile2 = fullfile(plotsDir, [baseName2, '.pdf']);
try
    exportgraphics(fig2, pngFile2, 'Resolution',300);
    exportgraphics(fig2, pdfFile2);
catch
    saveas(fig2, pngFile2);
    print(fig2, pdfFile2, '-dpdf');
end

fprintf('Smoothed plots saved to:\n  %s\n  %s\n', pngFile2, pdfFile2);


%% Helper functions

function colNum = convertToNumericColumn(col)
% Convert a table column (possibly cell/char/string) into numeric vector robustly
    if isnumeric(col)
        colNum = col;
        return;
    end
    if iscell(col)
        col = string(col);
    else
        col = string(col);
    end

    % Remove spaces
    col = strtrim(col);
    % Replace comma decimal with dot
    col = strrep(col, ',', '.');
    % Replace empty strings with NaN
    col(col == "") = "NaN";
    % Convert to double
    colNum = str2double(col);
end

function s = sanitizeFilename(name)
% Replace characters that are invalid/unfriendly in filenames
    s = name;
    invalid = {'/','\','(',')',' ','%','.'};
    for k = 1:length(invalid)
        s = strrep(s, invalid{k}, '_');
    end
end
