function [T4,R4,U4] = ECE270_PART4_PHASE4()
%ECE270_PART4_PHASE4 Compare v2 against an exploratory PSD detector.
% Stays INDEPENDENT of v2, ESP32/TinyML and Simulink; no source files changed.
% Evidence = three PILOT clips (phone-played drone, fan, room background),
% synthetic tone unit checks and simulated addition of recorded room noise.
% Do NOT interpret the outputs as real drone-classifier accuracy.
%
% Requires MATLAB + Signal Processing Toolbox; the supplied v2 handoff folder
% must be on the MATLAB path. Outputs are saved under tempdir.

core = fileparts(which('RUN_ECE270'));
assert(~isempty(core),'STEREON:Path', ...
    'Add 01_CORE_v2_ORIGINAL to the MATLAB path, then run again.');
root = fileparts(core);
audioDir = fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
assert(isfolder(audioDir),'STEREON:Audio','Missing WAV folder: %s',audioDir);
addpath(core,'-begin');
out = fullfile(tempdir,'ECE270_PART4_PHASE4');
if ~isfolder(out), mkdir(out); end

% PRE-FIXED PILOT settings from Phase 2/3; no search for best threshold here.
FsRequired = 16000;
frameSec = 0.5;
thresholdPct = 15;
persistenceN = 3;
cfg = sentinel_config();
rmsFloor = cfg.rmsFloor; % frame RMS floor, NOT v2 envelope threshold.
names = {'drone-playback-center.wav';'fan-center.wav';'room-background.wav'};
labels = {'Phone-played drone';'Fan';'Room background'};
K = numel(names);
raw = cell(K,1); results = cell(K,1); original = cell(K,1);
windows = zeros(K,1); rawHigh = zeros(K,1); energyQualified = zeros(K,1);
confirmedCount = zeros(K,1); origPercent = zeros(K,1);
firstConfirm = nan(K,1); medianFeature = zeros(K,1);
frameEvidence = table();

for k = 1:K
    pathname = fullfile(audioDir,names{k});
    assert(isfile(pathname),'STEREON:WAV','Missing %s',pathname);
    [x,fs] = audioread(pathname);
    assert(fs==FsRequired && size(x,2)==2 && all(isfinite(x(:))), ...
        'STEREON:Format','Expected finite 16kHz stereo audio: %s',names{k});
    assert(size(x,1)>=fs*2,'STEREON:Duration','WAV too short.');
    raw{k}=x;
    d=extractFeature(x,fs,frameSec,thresholdPct,rmsFloor,persistenceN);
    results{k}=d;
    original{k}=sentinel_analyze(x,fs,cfg,struct('label','PILOT WAV / NOT DRONE FLIGHT'));
    origPercent(k)=100*mean(original{k}.reference.candidate);
    windows(k)=numel(d.t);
    rawHigh(k)=sum(d.highOnly);
    energyQualified(k)=sum(d.qualified);
    confirmedCount(k)=sum(d.confirmed);
    medianFeature(k)=median(d.highPct);
    j=find(d.confirmed,1,'first');
    if ~isempty(j), firstConfirm(k)=d.t(j); end
    frameEvidence=[frameEvidence; ...
        table(repmat(string(names{k}),windows(k),1),(1:windows(k))',d.t, ...
        d.rms,d.highPct,d.leftPct,d.rightPct,d.highOnly,d.energyOk,d.qualified, ...
        d.confirmed,'VariableNames',{'File','Frame','WindowEnd_s', ...
        'StereoRMS','HighBand_pct','LeftHighBand_pct','RightHighBand_pct', ...
        'Above15pct','RMSAboveFloor','HighBandAndRMS','After3Consecutive'})]; %#ok<AGROW>
end
T4=table(string(names),windows,medianFeature,rawHigh,energyQualified, ...
    confirmedCount,origPercent,firstConfirm,'VariableNames',{ ...
    'File','Windows','MedianHighBand_pct','HighBandFrames','EnergyQualifiedFrames', ...
    'After3Consecutive','OriginalV2Candidate_pct','FirstConfirmation_s'});
disp(T4);
writetable(T4,fullfile(out,'01_Pilot_Baseline_Vs_PSD.csv'));
writetable(frameEvidence,fullfile(out,'02_Window_Evidence.csv'));

% Time-resolved comparison. Both decisions are causal. The core detector
% is displayed as ANY candidate sample in a corresponding 0.5 s window.
fig=figure('Visible','off','Color','w','Name','STEREON baseline vs PSD candidate');
tiledlayout(K,2,'TileSpacing','compact','Padding','compact');
for k=1:K
    d=results{k};
    nexttile;
    plot(d.t,d.highPct,'o-','LineWidth',1.3); hold on;
    yline(thresholdPct,'--','Pilot 15%');
    if any(d.confirmed)
        scatter(d.t(d.confirmed),d.highPct(d.confirmed),55,'filled');
    end
    ylim([0 max(45,max(d.highPct)+7)]); xlim([0 d.t(end)]); grid on;
    title(sprintf('%s: PSD and persistence',labels{k}));
    xlabel('End of 0.5-s window (s)'); ylabel('High-band power (%)');
    nexttile;
    n=numel(d.t);
    old=zeros(n,1);
    oldSamples=logical(original{k}.reference.candidate);
    len=round(frameSec*FsRequired);
    for j=1:n
        span=(j-1)*len+(1:len);
        old(j)=any(oldSamples(span));
    end
    stairs(d.t,old,'LineWidth',1.3); hold on;
    stairs(d.t,double(d.confirmed),'LineWidth',1.3);
    ylim([-0.1 1.1]); yticks([0 1]); xlim([0 d.t(end)]); grid on;
    title('Original v2 vs exploratory PSD (NOT TinyML)');
    xlabel('End of 0.5-s window (s)'); ylabel('Candidate flag');
    if k==1, legend('v2 original','PSD + RMS + 3 frames','Location','best'); end
end
exportgraphics(fig,fullfile(out,'03_Temporal_Baseline_Comparison.png'),'Resolution',180);
close(fig);

% Controlled stress test — reuse the SAME phone recording; add time-shifted
% versions of the ONE room recording at specified INPUT SNR. Simulated
% mixtures are NOT independent real-world recordings or a held-out test set.
base=raw{1}-mean(raw{1},1);
room=raw{3}-mean(raw{3},1);
assert(isequal(size(base),size(room)),'STEREON:Noise','Expected matching audio lengths.');
oldRng=rng;
restoreRng=onCleanup(@() rng(oldRng)); %#ok<NASGU>
rng(270,'twister');
snrList=[30;20;10;0];
repeats=3;
SNR_dB=zeros(numel(snrList)*repeats,1);
Trial=zeros(numel(SNR_dB),1);
InputSNR_dB=zeros(numel(SNR_dB),1);
ConfirmedFrames=zeros(numel(SNR_dB),1);
FirstConfirm_s=nan(numel(SNR_dB),1);
FeatureMedian_pct=zeros(numel(SNR_dB),1);
row=0;
for s=1:numel(snrList)
    for r=1:repeats
        row=row+1;
        shifted=circshift(room,randi(size(room,1))-1,1);
        signalPower=mean(base(:).^2);
        noisePower=mean(shifted(:).^2);
        gain=sqrt(signalPower/(max(noisePower,eps)*10^(snrList(s)/10)));
        mixed=base+gain*shifted;
        assert(max(abs(mixed(:)))<0.999,'STEREON:Clipping', ...
            'Stress-test audio clipped. Results would be invalid.');
        d=extractFeature(mixed,FsRequired,frameSec,thresholdPct,rmsFloor,persistenceN);
        SNR_dB(row)=snrList(s); Trial(row)=r;
        InputSNR_dB(row)=10*log10(signalPower/max(gain^2*noisePower,eps));
        ConfirmedFrames(row)=sum(d.confirmed);
        FeatureMedian_pct(row)=median(d.highPct);
        j=find(d.confirmed,1,'first');
        if ~isempty(j), FirstConfirm_s(row)=d.t(j); end
    end
end
R4=table(SNR_dB,Trial,InputSNR_dB,ConfirmedFrames, ...
    FirstConfirm_s,FeatureMedian_pct);
disp(R4);
writetable(R4,fullfile(out,'04_Noise_Stress_Simulated_Mixtures.csv'));

% Gain study: amplifying both channels is a simulated input gain change,
% NOT a measured change to a real microphone, and can affect the RMS floor.
scales=[0.25;0.5;1;1.5;2];
gainRows=table();
for k=1:K
    for g=1:numel(scales)
        x=raw{k}*scales(g);
        assert(max(abs(x(:)))<0.999,'STEREON:Clipping', ...
            'Gain experiment would clip the WAV signal.');
        d=extractFeature(x,FsRequired,frameSec,thresholdPct,rmsFloor,persistenceN);
        gainRows=[gainRows; table(string(names{k}),scales(g), ...
            median(d.highPct),sum(d.confirmed), ...
            'VariableNames',{'File','GainFactor','MedianHighBand_pct', ...
            'ConfirmedFrames'})]; %#ok<AGROW>
    end
end
writetable(gainRows,fullfile(out,'05_Amplitude_Gain_Sensitivity.csv'));

% Crucial LIMITATION unit tests: high frequency alone does NOT identify a
% drone. A 4.5-kHz pure tone is expected to trigger this spectral heuristic.
fs=FsRequired; t=(0:fs*2-1)'/fs;
unitNames={'Silence';'400Hz pure tone';'4500Hz pure tone'};
unitSignal={zeros(numel(t),2); ...
    repmat(0.08*sin(2*pi*400*t),1,2); ...
    repmat(0.08*sin(2*pi*4500*t),1,2)};
unitMedian=zeros(3,1); unitConfirmed=zeros(3,1);
for i=1:3
    d=extractFeature(unitSignal{i},fs,frameSec,thresholdPct,rmsFloor,persistenceN);
    unitMedian(i)=median(d.highPct);
    unitConfirmed(i)=sum(d.confirmed);
end
U4=table(string(unitNames),unitMedian,unitConfirmed, ...
    'VariableNames',{'SyntheticInput','MedianHighBand_pct','ConfirmedFrames'});
disp(U4);
writetable(U4,fullfile(out,'06_Synthetic_Feature_UnitTests.csv'));
assert(unitConfirmed(1)==0 && unitConfirmed(2)==0 && unitConfirmed(3)>0, ...
    'STEREON:Unit','The simple high-band heuristic failed its expected unit behavior.');
assert(all(confirmedCount<=energyQualified) && all(energyQualified<=rawHigh), ...
    'STEREON:Logic','Persistence/energy gates must not add frames.');

fig=figure('Visible','off','Color','w','Name','STEREON robustness and limitations');
tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
nexttile;
boxchart(categorical(R4.SNR_dB),R4.ConfirmedFrames);
ylabel('Confirmed 0.5-s windows'); xlabel('Mixed background SNR (dB)');
title('Same phone clip + shifted room noise (simulation)'); grid on;
nexttile;
for k=1:K
    ix=strcmp(string(gainRows.File),string(names{k}));
    plot(gainRows.GainFactor(ix),gainRows.ConfirmedFrames(ix),'o-','LineWidth',1.3); hold on;
end
grid on; xlabel('Both-channel gain multiplier');
ylabel('Confirmed 0.5-s windows'); title('Simulated uniform gain changes');
legend(labels,'Location','best');
nexttile;
bar(categorical(string(U4.SyntheticInput)),U4.ConfirmedFrames);
ylabel('Confirmed 0.5-s windows'); title('High-frequency non-drone also triggers'); grid on;
nexttile;
pilotPct=100*confirmedCount./windows;
bar(categorical(string(names)),[origPercent pilotPct]);
ylabel('Candidate time fraction (%)');
title('v2 samples vs PSD 0.5-s windows (pilot only)');
legend('Original v2 candidate samples (%)','Exploratory confirmed windows (%)'); grid on;
exportgraphics(fig,fullfile(out,'07_Robustness_And_Limitations.png'),'Resolution',180);
close(fig);

fprintf('\nPHASE 4 COMPLETE: %s\n',out);
fprintf('Original v2, WAV recordings, TinyML and Simulink were NOT changed.\n');
fprintf('NO independent classifier accuracy is claimed: all pilot and noise tests reuse existing clips.\n');
fprintf('High-frequency tone can also trigger: PSD alone does NOT prove drone identity.\n');
fprintf('Phase 5 can integrate the chosen algorithm into a SEPARATE Simulink copy.\n');
end

function d=extractFeature(x,fs,frameSec,thresholdPct,rmsFloor,need)
% 0.5 s nonoverlapping, decision only at end of each completed window.
frameLen=round(fs*frameSec);
n=floor(size(x,1)/frameLen);
assert(n>=need,'STEREON:Short','Audio shorter than persistence requirement.');
d.t=((1:n)'*frameLen)/fs;
d.highPct=zeros(n,1); d.leftPct=zeros(n,1); d.rightPct=zeros(n,1);
d.rms=zeros(n,1);
w=hamming(1024,'periodic');
for j=1:n
    segment=x((j-1)*frameLen+(1:frameLen),:);
    segment=segment-mean(segment,1);
    d.rms(j)=sqrt(mean(segment(:).^2));
    [pL,f]=pwelch(segment(:,1),w,512,2048,fs);
    [pR,~]=pwelch(segment(:,2),w,512,2048,fs);
    hi=f>=3500 & f<=6000;
    ref=f>=100 & f<=6000;
    d.leftPct(j)=safeRatio(pL,hi,ref);
    d.rightPct(j)=safeRatio(pR,hi,ref);
    d.highPct(j)=safeRatio(pL+pR,hi,ref);
end
d.highOnly=d.highPct>=thresholdPct;
d.energyOk=d.rms>=rmsFloor;
d.qualified=d.highOnly & d.energyOk;
d.confirmed=false(n,1);
run=0;
for j=1:n
    if d.qualified(j), run=run+1; else, run=0; end
    d.confirmed(j)=run>=need;
end
end

function pct=safeRatio(p,hi,ref)
den=sum(p(ref));
if den<=eps, pct=0; else, pct=100*sum(p(hi))/den; end
end
