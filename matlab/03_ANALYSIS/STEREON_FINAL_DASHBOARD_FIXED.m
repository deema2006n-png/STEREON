function D = STEREON_FINAL_DASHBOARD_FIXED(varargin)
%STEREON_FINAL_DASHBOARD_FIXED Polished ECE270 dashboard with corrected export (separate copy).
%  D = STEREON_FINAL_DASHBOARD_FIXED() uses REAL stereo WAV clips collected by
%  the ESP32-S3 INMP441 prototype, not generated audio.
%
%  Optional:
%     D = STEREON_FINAL_DASHBOARD_FIXED('Clip','fan-center.wav');
%     D = STEREON_FINAL_DASHBOARD_FIXED('SaveToDrive',true);
%
%  Requirements: MATLAB R2023b+ (tested design for MATLAB Online R2026b),
%  Signal Processing Toolbox; original ACOUSTIC_SENTINEL_Reviewed_Handoff
%  unmodified, and RUN_ECE270.m on MATLAB path. No Simulink run required.
%  No firmware, SD, source, WAV, original .slx, or Phase 5 backup is edited.
%  Simulation agreement was separately verified in PHASE 5 (not rerun here).
%
%  IMPORTANT SCIENTIFIC LIMITATIONS:
%    - Drone recording = phone playback RECORDED BY REAL ESP32 stereo mics.
%      NOT an airborne drone or independent field-validation dataset.
%    - Pilot high-band PSD heuristic is NOT TinyML / drone identification.
%      A 4500 Hz non-drone tone can also trigger it (Phase 4 counterexample).
%    - Original v2 uses a DIFFERENT detector and filtering passband.
%    - Direction gives projected 2-mic azimuth, not full 3D location;
%      true source angles were not independently measured.
%    - Simulink Phase 5 receives MATLAB-computed PSD/RMS features and
%      executes threshold + 3-window persistence. No FFT/TDOA inside model.

ip = inputParser;
addParameter(ip,'Clip','drone-playback-center.wav', ...
    @(s) ischar(s) || (isstring(s) && isscalar(s)));
addParameter(ip,'SaveToDrive',false, ...
    @(x) islogical(x) && isscalar(x));
parse(ip,varargin{:});
selected = char(ip.Results.Clip);

core = fileparts(which('RUN_ECE270'));
assert(~isempty(core),'STEREON:Path', ...
    'Add original 01_CORE_v2_ORIGINAL to path, then run again.');
root = fileparts(core);
audioDir = fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
assert(isfolder(audioDir),'STEREON:MissingWAV', ...
    'Missing source recording directory: %s',audioDir);
addpath(core,'-begin');

files = {'drone-playback-center.wav';'fan-center.wav';'room-background.wav'};
labels = {'DRONE AUDIO - PHONE PLAYBACK';'FAN';'ROOM BACKGROUND'};
assert(any(strcmp(selected,files)),'STEREON:Clip', ...
    'Clip must be drone-playback-center.wav, fan-center.wav, or room-background.wav.');
chosen = find(strcmp(selected,files),1);

outDir = fullfile(tempdir,'STEREON_FINAL_DASHBOARD');
if ~isfolder(outDir), mkdir(outDir); end
cfg = sentinel_config();
fsExpected = 16000;
frameSec = 0.5;
threshold = 15;                  % From original pilot recordings; NOT validated.
persist = 3;                    % Three consecutive 0.5-s windows.
rmsFloor = cfg.rmsFloor;

% Read all three pilot WAVs and compute per-channel spectral POWER features.
traces = cell(3,1); waveforms = cell(3,1); coreAnalyses = cell(3,1);
winCount = zeros(3,1); positiveCount = zeros(3,1); qualifiedCount = zeros(3,1);
confirmedCount = zeros(3,1); medianBand = zeros(3,1);
firstConfirm_s = nan(3,1); v2CandidatePct = zeros(3,1);
for k = 1:3
    [x, fs] = audioread(fullfile(audioDir,files{k}));
    checkWav(x,fs,fsExpected,files{k});
    waveforms{k} = x;
    traces{k} = spectralFrames(x,fs,frameSec,threshold,rmsFloor,persist);
    winCount(k) = numel(traces{k}.t);
    positiveCount(k) = nnz(traces{k}.highOnly);
    qualifiedCount(k) = nnz(traces{k}.qualified);
    confirmedCount(k) = nnz(traces{k}.confirmed);
    medianBand(k) = median(traces{k}.highPct);
    idx = find(traces{k}.confirmed,1,'first');
    if ~isempty(idx), firstConfirm_s(k) = traces{k}.t(idx); end
    source = struct('label', [labels{k} ' / PROTOTYPE RECORDED WAV']);
    coreAnalyses{k} = sentinel_analyze(x,fs,cfg,source);
    v2CandidatePct(k) = 100*mean(coreAnalyses{k}.reference.candidate);
end

summary = table(string(files),winCount,positiveCount,qualifiedCount, ...
    confirmedCount,medianBand,firstConfirm_s,v2CandidatePct, ...
    'VariableNames',{'File','Windows','Above15pct','EnergyQualified', ...
    'After3Consecutive','MedianHighBand_pct','FirstConfirmation_s', ...
    'OriginalV2Candidate_pct'});
writetable(summary,fullfile(outDir,'STEREON_01_Pilot_Feature_Summary.csv'));

% Independent stereo cross-correlation evidence using recorded directional clips.
direction = directionEvidence(audioDir,fsExpected);
writetable(direction,fullfile(outDir,'STEREON_02_RawStereo_TDOA.csv'));

% Selected real recording for detailed engineering plots.
a = coreAnalyses{chosen}; x = waveforms{chosen}; f = traces{chosen}; fs = fsExpected;
N = size(x,1); t = (0:N-1)'/fs;
if isnan(firstConfirm_s(chosen)), t0 = 1.5;
else, t0 = max(0,firstConfirm_s(chosen)-1); end
ix = (t>=t0 & t<=min(t(end),t0+.18));
if nnz(ix)<30, ix=1:min(N,round(.18*fs)); end

% Spectrogram uses channel 1 only, clearly identified.
[spec, fSpec, tSpec] = spectrogram(x(:,1),hamming(512,'periodic'),384,1024,fs);
specDB = 20*log10(abs(spec)+eps);
% Welch PSD is a PSD estimate, not a calibrated SPL.
w = hamming(1024,'periodic');
[pL,pf] = pwelch(x(:,1)-mean(x(:,1)),w,512,2048,fs);
[pR,~] = pwelch(x(:,2)-mean(x(:,2)),w,512,2048,fs);

% Dark engineering dashboard, native MATLAB only.
bg = [0.045 0.066 0.096]; pane = [0.080 0.109 0.151];
white = [0.93 0.95 0.97]; muted = [0.65 0.71 0.78];
teal = [0.19 0.88 0.77]; blue = [0.35 0.70 1.00];
amber = [1.00 0.70 0.35]; red = [1.00 0.43 0.50];
fig = figure('Name','STEREON | FINAL ECE270 ENGINEERING DASHBOARD', ...
    'NumberTitle','off','Color',bg,'Units','pixels','Position',[20 30 1580 960]);
set(fig,'InvertHardcopy','off');
annotation(fig,'textbox',[.025 .945 .68 .04],'String','STEREON  |  SIGNALS & SYSTEMS', ...
    'Color',white,'FontSize',22,'FontWeight','bold','LineStyle','none');
annotation(fig,'textbox',[.025 .913 .72 .035], ...
    'String',sprintf('REAL STEREO PROTOTYPE WAV  /  %s  /  Fs %d Hz  /  %.1f s', ...
     selected,fs,N/fs),'Color',muted,'FontSize',11,'LineStyle','none');
annotation(fig,'textbox',[.74 .946 .235 .034], ...
    'String','EXPLORATORY SIGNAL ANALYSIS', ...
    'Color',amber,'FontSize',10,'FontWeight','bold','HorizontalAlignment','right', ...
    'LineStyle','none');
annotation(fig,'textbox',[.745 .912 .231 .026], ...
    'String','SIMULINK: PHASE 5 VERIFIED SEPARATELY', ...
    'Color',teal,'FontSize',8.0,'FontWeight','bold', ...
    'HorizontalAlignment','right','LineStyle','none');

% Compact metric banner above the plots.
if any(f.confirmed), decision='PILOT FEATURE: PRESENT';
else, decision='PILOT FEATURE: NOT CONFIRMED'; end
metricLabels = {'PILOT HIGH BAND','CONFIRMED WINDOWS','v2 DETECTOR','TDOA VALID TIME'};
metricValues = {sprintf('%.1f%%',medianBand(chosen)), ...
    sprintf('%d / %d',confirmedCount(chosen),winCount(chosen)), ...
    sprintf('%.1f%%',v2CandidatePct(chosen)), ...
    sprintf('%.1f%%',100*mean(a.reference.direction_valid))};
metricColors = {teal,blue,red,amber};
for j=1:4
    xpos=.025+(j-1)*.2425;
    annotation(fig,'rectangle',[xpos .827 .225 .077], ...
        'FaceColor',pane,'Color',[.18 .25 .32],'LineWidth',.8);
    annotation(fig,'textbox',[xpos+.011 .870 .20 .024], ...
        'String',metricLabels{j},'Color',muted, ...
        'FontSize',8.5,'FontWeight','bold','LineStyle','none');
    annotation(fig,'textbox',[xpos+.011 .835 .20 .036], ...
        'String',metricValues{j},'Color',metricColors{j}, ...
        'FontSize',19,'FontWeight','bold','LineStyle','none');
end

panel = uipanel(fig,'Units','normalized', ...
    'Position',[.025 .080 .95 .73],'BackgroundColor',bg,'BorderType','none');
L = tiledlayout(panel,3,3,'TileSpacing','compact','Padding','compact');

% 01 / Real stereo waveforms.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
step = max(1,floor(N/3200));
plot(ax,t(1:step:end),x(1:step:end,1),'Color',blue,'LineWidth',.65);
plot(ax,t(1:step:end),x(1:step:end,2),'Color',amber,'LineWidth',.65);
title(ax,'01  ORIGINAL STEREO SIGNAL','Color',white,'FontWeight','bold');
xlabel(ax,'Time (s)'); ylabel(ax,'Amplitude');
legend(ax,{'Left INMP441','Right INMP441'},'TextColor',white,'Color',pane, ...
    'EdgeColor',[.2 .27 .34],'Location','northeast','FontSize',7);

% 02 / Explicit time-domain before and after filtering.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
plot(ax,t(ix),a.audio_demeaned(ix,1),'Color',blue,'LineWidth',.75);
plot(ax,t(ix),a.filtered(ix,1),'Color',teal,'LineWidth',.95);
title(ax,'02  CAUSAL BUTTERWORTH FILTER','Color',white,'FontWeight','bold');
xlabel(ax,'Time (s)'); ylabel(ax,'Amplitude');
legend(ax,{'Raw left','Filtered 100–3500 Hz'},'TextColor',white, ...
    'Color',pane,'EdgeColor',[.2 .27 .34],'Location','northeast','FontSize',7);

% 03 / True FFT amplitude of filtered left microphone.
% HOLD preserves the custom dark axes properties when plot() is called.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
plot(ax,a.spectrum.frequency_Hz,a.spectrum.amplitude, ...
    'Color',teal,'LineWidth',1.0); xlim(ax,[0 3500]);
title(ax,'03  FFT | FILTERED LEFT','Color',white,'FontWeight','bold');
xlabel(ax,'Frequency (Hz)'); ylabel(ax,'Amplitude');

% 04 / spectrogram (left raw WAV).
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
imagesc(ax,tSpec,fSpec,specDB); axis(ax,'xy'); ylim(ax,[0 6500]);
title(ax,'04  SPECTROGRAM | RAW LEFT','Color',white,'FontWeight','bold');
xlabel(ax,'Time (s)'); ylabel(ax,'Frequency (Hz)'); colorbar(ax);

% 05 / channel-wise PSD with correct units.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
plot(ax,pf,10*log10(pL+eps),'Color',blue,'LineWidth',1);
plot(ax,pf,10*log10(pR+eps),'Color',amber,'LineWidth',1);
xlim(ax,[0 6500]); xline(ax,3500,'--','Color',teal,'LineWidth',.8);
title(ax,'05  WELCH PSD | TWO CHANNELS','Color',white,'FontWeight','bold');
xlabel(ax,'Frequency (Hz)'); ylabel(ax,'PSD (dB/Hz)');
legend(ax,{'Left','Right','3500 Hz band start'},'TextColor',white, ...
    'Color',pane,'EdgeColor',[.2 .27 .34],'Location','southwest','FontSize',7);

% 06 / time-evolving pilot feature, NOT classification probability.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
plot(ax,f.t,f.leftPct,':','Color',blue,'LineWidth',.9);
plot(ax,f.t,f.rightPct,':','Color',amber,'LineWidth',.9);
plot(ax,f.t,f.highPct,'-o','Color',teal,'LineWidth',1.5,'MarkerSize',3);
yline(ax,threshold,'--','Color',red,'LineWidth',1);
xlim(ax,[0 10]);
title(ax,'06  HIGH-BAND POWER | PILOT','Color',white,'FontWeight','bold');
xlabel(ax,'Window end (s)'); ylabel(ax,'3500–6000 Hz / 100–6000 Hz (%)');
legend(ax,{'Left','Right','Combined PSD','15% pilot threshold'}, ...
    'TextColor',white,'Color',pane,'EdgeColor',[.2 .27 .34], ...
    'Location','northwest','FontSize',7);

% 07 / compare experimental persistence with ORIGINAL v2 candidate.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
stairs(ax,f.t,double(f.highOnly),'Color',muted,'LineWidth',1);
stairs(ax,f.t,double(f.confirmed),'Color',teal,'LineWidth',2);
rawCandidate=zeros(numel(f.t),1);
for ii=1:numel(f.t)
   lo=max(1,round((f.t(ii)-frameSec)*fs)+1);
   hi=min(N,round(f.t(ii)*fs));
   rawCandidate(ii)=any(a.reference.candidate(lo:hi));
end
stairs(ax,f.t,rawCandidate,'--','Color',red,'LineWidth',1.4);
xlim(ax,[0 10]); ylim(ax,[-.12 1.20]); yticks(ax,[0 1]);
title(ax,'07  DETECTOR DECISION COMPARISON','Color',white,'FontWeight','bold');
xlabel(ax,'Window end (s)'); ylabel(ax,'Flag (0 / 1)');
legend(ax,{'PSD over threshold','PSD + 3-window persistence','Original v2'}, ...
    'TextColor',white,'Color',pane,'EdgeColor',[.2 .27 .34], ...
    'Location','northwest','FontSize',7);

% 08 / real 2-mic TDOA; only valid estimates are displayed.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
frameD = a.directionFrames;
valid = [frameD.valid];
if any(valid)
   scatter(ax,[frameD(valid).end_s],[frameD(valid).angle_deg], ...
      16,amber,'filled');
else
   text(ax,.5,.55,'NO VALID DIRECTION','Units','normalized', ...
      'HorizontalAlignment','center','Color',red);
end
yline(ax,0,'--','Color',muted); ylim(ax,[-90 90]); xlim(ax,[0 10]);
title(ax,'08  PROJECTED TDOA ANGLE','Color',white,'FontWeight','bold');
xlabel(ax,'Frame end (s)'); ylabel(ax,'Angle (degrees)');

% 09 / matched comparison across THREE different recorded sources.
ax = nexttile(L); styleAxis(ax,pane,muted); hold(ax,'on');
b = bar(ax,medianBand,'FaceColor','flat');
b.CData=[teal;amber;blue];
yline(ax,threshold,'--','Color',red); xticks(ax,1:3);
xticklabels(ax,{'Phone drone','Fan','Room'}); xtickangle(ax,10);
title(ax,'09  REAL RECORDING COMPARISON','Color',white,'FontWeight','bold');
ylabel(ax,'Median high-band power (%)');

annotation(fig,'textbox',[.025 .025 .950 .049], ...
    'String',['SOURCE: 16 kHz synchronized stereo WAV recorded by INMP441 prototype. ' ...
    'Phone-playback drone, NOT airborne flight. Pilot rule is not TinyML or validated drone classification. ' ...
    'Phase 5: MATLAB-computed PSD/RMS supplied to Simulink decision blocks.'], ...
    'Color',muted,'FontSize',8.2,'LineStyle','none');

% Reproducible exports to TEMP rather than consuming MATLAB Drive quota.
mainPng = fullfile(outDir,'STEREON_03_FINAL_ENGINEERING_DASHBOARD.png');
% Figure contains an annotation layer AND a tiledlayout inside a UI panel.
% exportgraphics(fig,...) errors for these adjacent containers in MATLAB Online.
% exportapp captures the entire figure, including the banner, annotations and plots.
exportapp(fig,mainPng);

% Separate compact directional evidence figure (clip labels, not ground truth).
fig2=figure('Name','STEREON | THREE DIRECTIONAL WAVS', ...
    'NumberTitle','off','Color','w','Units','pixels','Position',[70 60 1280 430]);
T2=tiledlayout(fig2,1,3,'TileSpacing','compact','Padding','compact');
for kk=1:3
    ax2=nexttile(T2); hold(ax2,'on');
    fileName=char(direction.File(kk));
    [raw,fsD]=audioread(fullfile(audioDir,fileName));
    active=[7.5 9.9;4.1 5.9;1.4 3.3];
    lo=max(1,floor(active(kk,1)*fsD)+1); hi=min(size(raw,1),floor(active(kk,2)*fsD));
    v1=raw(lo:hi,1); v2=raw(lo:hi,2);
    [rho,lags]=xcorr(v1-mean(v1),v2-mean(v2), ...
        ceil(fsD*.14/343),'coeff');
    stem(ax2,lags,rho,'filled','LineWidth',1.2); grid(ax2,'on');
    xline(ax2,0,'--'); xlabel(ax2,'xcorr(L,R) lag (samples)');
    ylabel(ax2,'Normalized correlation');
    title(ax2,sprintf('%s | lag %+d | projected %.1f deg', ...
        char(direction.ExpectedLabel(kk)),direction.Lag_samples(kk), ...
        direction.ProjectedAngle_deg(kk)));
end
sgtitle(fig2,'STEREON: RAW STEREO TDOA | labels only, measured angles unavailable');
secondPng=fullfile(outDir,'STEREON_04_TDOA_DIRECTION_EVIDENCE.png');
% Export the tiled layout directly for high-resolution directional evidence.
exportgraphics(T2,secondPng,'Resolution',165);

if ip.Results.SaveToDrive
    driveDir=fullfile('/MATLAB Drive','STEREON_FINAL_RESULTS');
    if ~isfolder(driveDir), mkdir(driveDir); end
    outputs={mainPng,secondPng, ...
        fullfile(outDir,'STEREON_01_Pilot_Feature_Summary.csv'), ...
        fullfile(outDir,'STEREON_02_RawStereo_TDOA.csv')};
    for q=1:numel(outputs)
        [ok,msg]=copyfile(outputs{q},driveDir,'f');
        assert(ok,'STEREON:Export','Drive export failed: %s',msg);
    end
    fprintf('Saved 4 output files to MATLAB Drive: %s\n',driveDir);
end

D = struct('Summary',summary,'Direction',direction,'SelectedFile',selected, ...
    'DecisionLabel',decision,'OutputDirectory',outDir, ...
    'MainFigure',fig,'DirectionFigure',fig2, ...
    'CoreV2CandidateIsIndependentMethod',true, ...
    'SimulinkPhase5IsSeparateTest',true);

disp(summary);
disp(direction);
fprintf('\nSTEREON FINAL DASHBOARD completed.\n');
fprintf('Selected: %s | %s\n',selected,decision);
fprintf('Figures and CSVs: %s\n',outDir);
fprintf('Use D = STEREON_FINAL_DASHBOARD_FIXED(''SaveToDrive'',true) ONLY if Drive has space.\n');
fprintf('NOTE: Phase 5 Simulink agreement was verified separately, not rerun by this dashboard.\n');
fprintf('NOTE: feature is NOT a validated drone classifier; real flight and measured angle accuracy untested.\n');
end

function checkWav(x,fs,expected,name)
assert(fs==expected && size(x,2)==2 && size(x,1)>=2*fs && ...
    all(isfinite(x(:))),'STEREON:WAV', ...
    'Expected >=2 sec finite 16 kHz synchronized stereo WAV: %s',name);
end

function z = spectralFrames(x,fs,frameSec,threshold,rmsFloor,persistence)
len=round(frameSec*fs); count=floor(size(x,1)/len);
assert(count>=persistence,'STEREON:Duration','Not enough frames');
z.t=(1:count)'*frameSec;
z.leftPct=zeros(count,1);z.rightPct=zeros(count,1);
z.highPct=zeros(count,1);z.rms=zeros(count,1);
w=hamming(1024,'periodic');
for k=1:count
    s=x((k-1)*len+(1:len),:);
    s=s-mean(s,1);
    z.rms(k)=sqrt(mean(s(:).^2));
    [pL,f]=pwelch(s(:,1),w,512,2048,fs);
    [pR,~]=pwelch(s(:,2),w,512,2048,fs);
    high=f>=3500 & f<=6000; ref=f>=100 & f<=6000;
    z.leftPct(k)=100*sum(pL(high))/max(sum(pL(ref)),eps);
    z.rightPct(k)=100*sum(pR(high))/max(sum(pR(ref)),eps);
    power=pL+pR;
    z.highPct(k)=100*sum(power(high))/max(sum(power(ref)),eps);
end
z.highOnly=z.highPct>=threshold;
z.qualified=z.highOnly & z.rms>=rmsFloor;
z.confirmed=false(count,1);
for k=persistence:count
    z.confirmed(k)=all(z.qualified(k-persistence+1:k));
end
end

function T=directionEvidence(audioDir,fsExpected)
files={'direction-14cm-up.wav';'direction-14cm-center.wav';'direction-14cm-right.wav'};
labels={'LEFT (filename up)';'CENTER';'RIGHT'};
active=[7.5 9.9;4.1 5.9;1.4 3.3];
lag=zeros(3,1); delay=zeros(3,1); corrPeak=zeros(3,1);angle=zeros(3,1);
for k=1:3
    [x,fs]=audioread(fullfile(audioDir,files{k}));
    checkWav(x,fs,fsExpected,files{k});
    first=max(1,floor(active(k,1)*fs)+1);
    last=min(size(x,1),floor(active(k,2)*fs));
    a=x(first:last,1); b=x(first:last,2);
    maxLag=ceil(fs*.14/343);
    [corr,lags]=xcorr(a-mean(a),b-mean(b),maxLag,'coeff');
    [corrPeak(k),idx]=max(corr);
    lag(k)=lags(idx); delay(k)=lag(k)/fs*1e6;
    angle(k)=asind(max(-1,min(1,lag(k)*343/(fs*.14))));
end
T=table(string(files),string(labels),lag,delay,corrPeak,angle, ...
    'VariableNames',{'File','ExpectedLabel','Lag_samples','TDOA_us', ...
    'PeakCorrelation','ProjectedAngle_deg'});
end

function styleAxis(ax,bg,fg)
set(ax,'Color',bg,'XColor',fg,'YColor',fg,'Box','off', ...
    'FontSize',9,'LineWidth',.7,'GridColor',[.35 .43 .50], ...
    'GridAlpha',.17);
grid(ax,'on');
end
