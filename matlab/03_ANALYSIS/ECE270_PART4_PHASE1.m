function T = ECE270_PART4_PHASE1()
%ECE270_PART4_PHASE1 Non-destructive baseline of instructor-required analyses.
% Run from 01_CORE_v2_ORIGINAL with this file on the MATLAB path.
% Uses the original v2 algorithms and the three supplied real-audio clips.
% Outputs one CSV and three figures to tempdir, not MATLAB Drive.
% Requires MATLAB + Signal Processing Toolbox. Does NOT run Simulink.
%
% This is a diagnostic, NOT a detector tuning or measured accuracy test.
%
coreDir = fileparts(which('RUN_ECE270'));
if isempty(coreDir)
    error('ECE270:Path', ...
        'First cd to 01_CORE_v2_ORIGINAL (folder containing RUN_ECE270.m).');
end
rootDir = fileparts(coreDir);
audioDir = fullfile(rootDir,'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
assert(isfolder(audioDir),'ECE270:Audio', ...
    'Missing sibling folder: %s',audioDir);
assert(isfile(fullfile(coreDir,'sentinel_analyze.m')),'ECE270:Core', ...
    'Cannot find sentinel_analyze.m in core folder.');
addpath(coreDir,'-begin');
outDir = fullfile(tempdir,'ECE270_PART4_PHASE1');
if ~isfolder(outDir), mkdir(outDir); end
cfg = sentinel_config();
files = {'drone-playback-center.wav';'fan-center.wav';'room-background.wav'};
n = numel(files);
FsHz=zeros(n,1); Duration_s=zeros(n,1); Channels=zeros(n,1);
ClipPercent=zeros(n,1); LeftRMS=zeros(n,1); RightRMS=zeros(n,1);
EnvelopeMax=zeros(n,1); ActivityPct=zeros(n,1); HarmonicGateFramePct=zeros(n,1);
CandidatePct=zeros(n,1); ValidDirectionPct=zeros(n,1);
MedianAngle_deg=nan(n,1); HighBandPct_AvgChannelPower=zeros(n,1);
analyses = cell(n,1); rawPsd = cell(n,1); filtPsd = cell(n,1);
for k=1:n
    wav=fullfile(audioDir,files{k});
    assert(isfile(wav),'ECE270:Wav','Missing WAV: %s',wav);
    [x,Fs]=audioread(wav);
    assert(size(x,2)==2,'ECE270:Stereo','Expected two channels: %s',files{k});
    assert(Fs>2*6000,'ECE270:Fs','Sample rate too low for 6 kHz PSD');
    FsHz(k)=Fs;
    Duration_s(k)=size(x,1)/Fs;
    Channels(k)=size(x,2);
    ClipPercent(k)=100*mean(abs(x(:))>=.999);
    LeftRMS(k)=sqrt(mean((x(:,1)-mean(x(:,1))).^2));
    RightRMS(k)=sqrt(mean((x(:,2)-mean(x(:,2))).^2));
    src=struct('label','RECORDED WAV - PHONE PLAYBACK / ROOM OR FAN');
    a=sentinel_analyze(x,Fs,cfg,src);
    analyses{k}=a;
    EnvelopeMax(k)=max(a.envelope(:,1));
    ActivityPct(k)=100*mean(a.reference.activity);
    h=a.harmonicFrames;
    hGate=[h.valid] & ([h.score]>cfg.harmonicScoreThreshold) & ...
         ([h.count]>=cfg.minHarmonics);
    HarmonicGateFramePct(k)=100*mean(hGate);
    CandidatePct(k)=100*mean(a.reference.candidate);
    ValidDirectionPct(k)=100*mean(a.reference.direction_valid);
    MedianAngle_deg(k)=a.summary.median_valid_angle_deg;

    % Average per-channel PSD POWER, never average the waveforms first.
    % An L+R waveform average could cancel frequency-dependent content.
    w=hamming(1024,'periodic');
    [pL,f]=pwelch(x(:,1)-mean(x(:,1)),w,512,2048,Fs);
    [pR,~]=pwelch(x(:,2)-mean(x(:,2)),w,512,2048,Fs);
    pMean=(pL+pR)/2;
    refBand=f>=100 & f<=6000;
    hiBand=f>=3500 & f<=6000;
    HighBandPct_AvgChannelPower(k)=100*sum(pMean(hiBand))/max(sum(pMean(refBand)),eps);
    rawPsd{k}=struct('f',f,'left',pL,'right',pR,'mean',pMean);

    [pLf,ff]=pwelch(a.filtered(:,1),w,512,2048,Fs);
    [pRf,~]=pwelch(a.filtered(:,2),w,512,2048,Fs);
    filtPsd{k}=struct('f',ff,'left',pLf,'right',pRf);
end
T=table(string(files),FsHz,Duration_s,Channels,ClipPercent,LeftRMS,RightRMS, ...
    EnvelopeMax,ActivityPct,HarmonicGateFramePct,CandidatePct,ValidDirectionPct, ...
    MedianAngle_deg,HighBandPct_AvgChannelPower, ...
    'VariableNames',{'File','Fs_Hz','Duration_s','Channels','Clipped_pct', ...
    'LeftRMS','RightRMS','EnvelopeMax','Activity_pct','HarmonicGateFrames_pct', ...
    'Candidate_pct','DirectionValid_pct','MedianAngle_deg','HighBand3500to6000_pct'});
disp(T);
writetable(T,fullfile(outDir,'01_Part4_Baseline_Table.csv'));

% Figure 1: time-domain original vs causal bandpass and envelope, same file.
a=analyses{1}; Fs=FsHz(1);
seg = max(1,round(2.0*Fs)):min(numel(a.time),round(3.0*Fs));
fig=figure('Visible','off','Color','w','Name','ECE270 Phase1 time domain');
tiledlayout(3,1,'TileSpacing','compact');
nexttile; plot(a.time(seg),a.audio_demeaned(seg,1)); grid on;
title('Drone phone playback: left microphone before filtering');
xlabel('Time (s)'); ylabel('Amplitude (normalized)');
nexttile; plot(a.time(seg),a.filtered(seg,1)); grid on;
title(sprintf('After causal Butterworth bandpass (%.0f-%.0f Hz)',cfg.filterBand_Hz));
xlabel('Time (s)'); ylabel('Amplitude (normalized)');
nexttile; plot(a.time,a.envelope(:,1)); hold on;
yline(cfg.activityThreshold,'--','Activity threshold'); grid on;
title('Filtered-amplitude envelope and ORIGINAL v2 activity threshold');
xlabel('Time (s)'); ylabel('Envelope (normalized)');
exportgraphics(fig,fullfile(outDir,'02_Time_Domain_Raw_Filtered_Gate.png'),'Resolution',220);
close(fig);

% Figure 2: channel-aware, calibrated-frequency PSD estimates from pwelch.
fig=figure('Visible','off','Color','w','Name','ECE270 Phase1 frequency domain');
tiledlayout(2,1,'TileSpacing','compact');
p=rawPsd{1};
nexttile; plot(p.f,10*log10(p.left+eps),'LineWidth',1); hold on;
plot(p.f,10*log10(p.right+eps),'LineWidth',1); grid on;
xlim([0 6000]); title('Before filtering: PSD per microphone (phone playback)');
xlabel('Frequency (Hz)'); ylabel('PSD (dB/Hz)'); legend('Left','Right');
p=filtPsd{1};
nexttile; plot(p.f,10*log10(p.left+eps),'LineWidth',1); hold on;
plot(p.f,10*log10(p.right+eps),'LineWidth',1); grid on;
xlim([0 6000]); title('After filtering: PSD per microphone (phone playback)');
xlabel('Frequency (Hz)'); ylabel('PSD (dB/Hz)'); legend('Left','Right');
exportgraphics(fig,fullfile(outDir,'03_Frequency_Domain_Channel_PSD.png'),'Resolution',220);
close(fig);

% Figure 3: distinguish independent spectral feature experiment from core.
fig=figure('Visible','off','Color','w','Name','ECE270 Phase1 gate comparison');
tiledlayout(2,1,'TileSpacing','compact');
nexttile;
bar([ActivityPct,HarmonicGateFramePct,CandidatePct]); grid on;
xticks(1:n); xticklabels({'Phone playback','Fan','Room'});
ylabel('Fraction (%)'); title('Original v2 decision gates: NOT TinyML accuracy');
legend('Activity samples','Harmonic eligible frames','Final candidate samples');
nexttile;
bar(HighBandPct_AvgChannelPower); hold on; yline(15,'--','15% exploratory only');
grid on; xticks(1:n); xticklabels({'Phone playback','Fan','Room'});
ylabel('3500-6000 Hz / 100-6000 Hz (%)');
title('SEPARATE raw-audio feature: mean of channel powers (not v2 candidate)');
exportgraphics(fig,fullfile(outDir,'04_Gating_And_Separate_HighBand.png'),'Resolution',220);
close(fig);

fprintf('\nECE270 Phase 1 complete. Read-only source and WAVs.\n');
fprintf('Figures and table saved in: %s\n',outDir);
fprintf('Core config: activity %.4f, harmonic score > %.2f and count >= %d.\n', ...
    cfg.activityThreshold,cfg.harmonicScoreThreshold,cfg.minHarmonics);
fprintf('CAUTION: pilot clips are not independent accuracy trials; phone-played drone, not real flight.\n');
fprintf('CAUTION: PSD high-band experiment is NOT the core v2 candidate detector.\n');
end
