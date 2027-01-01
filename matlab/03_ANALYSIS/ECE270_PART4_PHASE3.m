function [T3,D3] = ECE270_PART4_PHASE3()
%ECE270_PART4_PHASE3 STEREON: evidence-based MATLAB time/frequency/TDOA lab.
% Companion to Phase 1 & Phase 2; READ-ONLY on WAV and original core code.
% NOT a calibrated classifier, ground-truth angular study, or live ESP32 model.
% Runs on MATLAB Online with Signal Processing Toolbox. No Simulink run here.
%
% T3 = three pilot recording classifications (window-based descriptive data).
% D3 = directional recordings' correlation and projected-angle estimates.
%
% Dependencies: RUN_ECE270.m accessible on path + supplied sibling WAV folder.
core = fileparts(which('RUN_ECE270'));
assert(~isempty(core), 'STEREON:Path', ...
    'Add 01_CORE_v2_ORIGINAL to MATLAB path first.');
root = fileparts(core);
audioDir = fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
assert(isfolder(audioDir), 'STEREON:Audio', 'Missing WAV directory: %s',audioDir);
out = fullfile(tempdir,'ECE270_PART4_PHASE3');
if ~isfolder(out), mkdir(out); end

% Explicit pilot-only settings, chosen using these recordings. No tuned accuracy.
FsRequired = 16000;
frameSec = 0.5;
bandTotal = [100 6000];
bandHigh = [3500 6000];
thresholdPct = 15;
persistN = 3;
pilotFiles = {'drone-playback-center.wav';'fan-center.wav';'room-background.wav'};
pilotLabels = {'Phone-played drone';'Fan';'Room background'};

nClips = numel(pilotFiles);
traces = cell(nClips,1);
audios = cell(nClips,1);
testFs = zeros(nClips,1);
pPositive = zeros(nClips,1); pConfirmed = zeros(nClips,1);
windowCount = zeros(nClips,1);
medianHigh = zeros(nClips,1); firstTime = nan(nClips,1);
peakLeft = zeros(nClips,1); peakRight = zeros(nClips,1);
windowTable = table();

for k = 1:nClips
    [x, fs] = audioread(fullfile(audioDir,pilotFiles{k}));
    assert(fs == FsRequired && size(x,2)==2, 'STEREON:Format', ...
        'Expected 16-kHz stereo WAV: %s',pilotFiles{k});
    assert(all(isfinite(x(:))) && size(x,1)>=round(2*fs), ...
        'STEREON:Audio','Invalid or too-short WAV: %s', pilotFiles{k});
    audios{k} = x;
    testFs(k) = fs;
    frameLen = round(frameSec*fs);
    count = floor(size(x,1)/frameLen);
    highPct = zeros(count,1);
    highL = zeros(count,1); highR = zeros(count,1);
    frameRms = zeros(count,1);
    w = hamming(1024,'periodic');
    for j = 1:count
        z = x((j-1)*frameLen+(1:frameLen),:);
        z = z-mean(z,1);
        frameRms(j) = sqrt(mean(z(:).^2));
        [pL, f] = pwelch(z(:,1),w,512,2048,fs);
        [pR, ~] = pwelch(z(:,2),w,512,2048,fs);
        hi = f>=bandHigh(1) & f<=bandHigh(2);
        ref = f>=bandTotal(1) & f<=bandTotal(2);
        % Average SPECTRAL POWER, not opposite-phase audio waveforms.
        mixP = (pL+pR)/2;
        highPct(j) = 100*sum(mixP(hi))/max(sum(mixP(ref)),eps);
        highL(j) = 100*sum(pL(hi))/max(sum(pL(ref)),eps);
        highR(j) = 100*sum(pR(hi))/max(sum(pR(ref)),eps);
    end
    positive = highPct>=thresholdPct;
    confirmed = consecutiveGate(positive,persistN);
    tEnd = ((1:count)'*frameLen)/fs;
    traces{k} = struct('t',tEnd,'pct',highPct,'leftPct',highL, ...
        'rightPct',highR,'rms',frameRms,'positive',positive, ...
        'confirmed',confirmed);
    windowCount(k)=count;
    pPositive(k)=sum(positive);
    pConfirmed(k)=sum(confirmed);
    medianHigh(k)=median(highPct);
    iFirst=find(confirmed,1,'first');
    if ~isempty(iFirst), firstTime(k)=tEnd(iFirst); end
    peakLeft(k)=median(highL); peakRight(k)=median(highR);
    r=table(repmat(string(pilotFiles{k}),count,1),(1:count)',tEnd, ...
        frameRms,highL,highR,highPct,positive,confirmed, ...
        'VariableNames',{'File','Frame','WindowEnd_s','StereoRMS', ...
        'LeftHighBand_pct','RightHighBand_pct','CombinedHighBand_pct', ...
        'AboveThreshold','ConfirmedAfter3'});
    windowTable=[windowTable;r]; %#ok<AGROW>
end
T3=table(string(pilotFiles),windowCount,medianHigh,peakLeft,peakRight, ...
    pPositive,pConfirmed,firstTime,'VariableNames',{'File','Windows', ...
    'MedianHighBand_pct','MedianLeft_pct','MedianRight_pct', ...
    'Above15pct','After3Consecutive','FirstConfirmation_s'});
disp(T3);
writetable(T3,fullfile(out,'01_Pilot_Comparison.csv'));
writetable(windowTable,fullfile(out,'02_Window_Details.csv'));

% Spectrogram: common amplitude reference across all 3 clips.
S = cell(nClips,1); ff = cell(nClips,1); tt = cell(nClips,1);
maxdB = -inf;
for k=1:nClips
    [s,f,t] = spectrogram(audios{k}(:,1),hamming(512,'periodic'),384,1024,testFs(k));
    powerDb = 10*log10(abs(s).^2+eps);
    S{k}=powerDb; ff{k}=f; tt{k}=t;
    maxdB=max(maxdB,max(powerDb(:)));
end
fig=figure('Visible','off','Color','w','Name','STEREON common-scale spectrogram');
tiledlayout(3,1,'TileSpacing','compact','Padding','compact');
for k=1:nClips
    nexttile;
    imagesc(tt{k},ff{k},S{k}); axis xy; colorbar;
    ylim([0 6500]); xlim([0 10]); clim([maxdB-65 maxdB]);
    title(sprintf('%s — left microphone (shared dB scale)',pilotLabels{k}));
    xlabel('Time (s)'); ylabel('Frequency (Hz)');
end
exportgraphics(fig,fullfile(out,'03_Comparable_Spectrograms.png'),'Resolution',200);
close(fig);

% Time-resolved evidence, no retrospective backfill of positives.
fig=figure('Visible','off','Color','w','Name','STEREON temporal detection');
tiledlayout(3,1,'TileSpacing','compact','Padding','compact');
for k=1:nClips
    z=traces{k}; nexttile;
    plot(z.t,z.leftPct,':','LineWidth',1); hold on;
    plot(z.t,z.rightPct,':','LineWidth',1);
    plot(z.t,z.pct,'o-','LineWidth',1.2);
    yline(thresholdPct,'--','15% (pilot only)');
    if any(z.confirmed)
        scatter(z.t(z.confirmed),z.pct(z.confirmed),45,'filled');
    end
    grid on; xlim([0 10]); ylim([0 max(50,max(z.pct)+10)]);
    xlabel('Window end (s)'); ylabel('High band (%)');
    title(sprintf('%s — confirmed %d/%d windows', ...
        pilotLabels{k},sum(z.confirmed),numel(z.confirmed)));
    if k==1
        legend({'Left PSD','Right PSD','Mean PSD','Pilot threshold', ...
            'Confirmed after 3'},'Location','best');
    end
end
exportgraphics(fig,fullfile(out,'04_Time_Resolved_And_Channel_Check.png'),'Resolution',200);
close(fig);

% Ablation: 1,2,3,4 consecutive windows, identical PSD and threshold.
Nlist=(1:4)';
ablation=zeros(numel(Nlist),nClips);
for nn=1:numel(Nlist)
    for k=1:nClips
        ablation(nn,k)=sum(consecutiveGate(traces{k}.positive,Nlist(nn)));
    end
end
A=table(Nlist,ablation(:,1),ablation(:,2),ablation(:,3), ...
    'VariableNames',{'ConsecutiveWindows','DronePhoneFrames','FanFrames','RoomFrames'});
writetable(A,fullfile(out,'05_Persistence_Ablation.csv'));

% Sensitivity to threshold: this is exploratory on the SAME pilot clips.
th=(5:2.5:40)';
sensitivity=zeros(numel(th),nClips);
for i=1:numel(th)
    for k=1:nClips
        sensitivity(i,k)=sum(consecutiveGate(traces{k}.pct>=th(i),persistN));
    end
end
Q=table(th,sensitivity(:,1),sensitivity(:,2),sensitivity(:,3), ...
    'VariableNames',{'Threshold_pct','DronePhoneFrames','FanFrames','RoomFrames'});
writetable(Q,fullfile(out,'06_Threshold_Sweep.csv'));
fig=figure('Visible','off','Color','w','Name','STEREON detector ablation');
tiledlayout(1,2,'TileSpacing','compact');
nexttile;
bar(Nlist,ablation); grid on;
xticks(Nlist); xlabel('Consecutive positive windows required');
ylabel('Confirmed 0.5-s frames');
title('Persistence ablation — fixed 15% pilot threshold');
legend(pilotLabels,'Location','northeast');
nexttile;
plot(th,sensitivity,'o-','LineWidth',1.4); hold on;
xline(thresholdPct,'--','Pilot threshold'); grid on;
xlabel('High-band threshold (%)'); ylabel('Confirmed 0.5-s frames');
title('Threshold sweep — same pilot clips, not test accuracy');
legend(pilotLabels,'Location','northeast');
exportgraphics(fig,fullfile(out,'07_Ablation_And_Sensitivity.png'),'Resolution',200);
close(fig);

% Direction: only known CLIP LABELS, not measured source azimuths.
% Raw stereo XC, 0.14 m spacing, c=343 m/s, 16kHz, pre-selected active
% segments from the accompanying recorder README + earlier investigations.
dfiles={'direction-14cm-up.wav';'direction-14cm-center.wav';'direction-14cm-right.wav'};
dlabels={'LEFT (file named up)';'CENTER';'RIGHT'};
active=[7.5 9.9;4.1 5.9;1.4 3.3];
lagSamples=zeros(3,1); lagUs=zeros(3,1); angles=zeros(3,1);
peakCorr=zeros(3,1); observed=cell(3,1);
allLags=cell(3,1); allRho=cell(3,1);
micDistance_m=0.14;
soundSpeed_mps=343;
for k=1:3
    [x,fs]=audioread(fullfile(audioDir,dfiles{k}));
    assert(fs==FsRequired && size(x,2)==2,'STEREON:Format', ...
        'Expected recorded stereo 16-kHz WAV');
    lo=max(1,floor(active(k,1)*fs)+1);
    hi=min(size(x,1),floor(active(k,2)*fs));
    assert(hi>lo+10,'STEREON:Segment','Missing active segment');
    left=x(lo:hi,1);right=x(lo:hi,2);
    left=left-mean(left); right=right-mean(right);
    physicalLag=fs*micDistance_m/soundSpeed_mps;
    maxLag=ceil(physicalLag); % up to 7 samples, endpoints are checked.
    [r,lags]=xcorr(left,right,maxLag,'coeff');
    [peak,idx]=max(r);
    lag=lags(idx);
    % Integer-sample estimate, NOT a fractional-sample calibrated estimator.
    angle=asind(max(-1,min(1,lag/physicalLag)));
    lagSamples(k)=lag; lagUs(k)=lag/fs*1e6;
    angles(k)=angle; peakCorr(k)=peak;
    if lag<0, observed{k}='LEFT';
    elseif lag>0, observed{k}='RIGHT';
    else, observed{k}='CENTER'; end
    allLags{k}=lags;
    allRho{k}=r;
end
D3=table(string(dfiles),string(dlabels),active(:,1),active(:,2), ...
    lagSamples,lagUs,peakCorr,angles,string(observed), ...
    'VariableNames',{'File','ExpectedLabelNotGroundTruth','Start_s','End_s', ...
    'Lag_samples','TDOA_us','PeakCorrelation','ProjectedAngle_deg', ...
    'LagSignDirection'});
disp(D3);
writetable(D3,fullfile(out,'08_TDOA_Direction_Exploration.csv'));
fig=figure('Visible','off','Color','w','Name','STEREON TDOA signatures');
tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
for k=1:3
    nexttile;
    stem(allLags{k},allRho{k},'filled','LineWidth',1.2); hold on;
    xline(0,'--'); grid on;
    title(sprintf('%s: lag %+d, angle=%+.1f deg', ...
        dlabels{k},lagSamples(k),angles(k)));
    xlabel('xcorr(L,R) lag (samples)'); ylabel('Normalized correlation');
    xlim([-7 7]);
end
exportgraphics(fig,fullfile(out,'09_TDOA_Three_Directions.png'),'Resolution',200);
close(fig);

% Self-checks: explicit invariants, not an independent drone-accuracy claim.
assert(all(isfinite(medianHigh)) && all(medianHigh>=0 & medianHigh<=100), ...
    'STEREON:Validation','Invalid high-band percentage.');
assert(all(pConfirmed<=pPositive), 'STEREON:Validation', ...
    'A persistent positive must be an above-threshold positive.');
assert(all(lagSamples>=-7 & lagSamples<=7), 'STEREON:Validation', ...
    'Direction outside physical lag range.');
assert(all(testFs==FsRequired), 'STEREON:Validation','Unexpected Fs.');

fprintf('\nSTEREON PART 4 / PHASE 3 COMPLETE.\n');
fprintf('Pilot only: phone playback, fan, background. No independent accuracy claim.\n');
fprintf('Direction = raw stereo correlation; measured source angles NOT available.\n');
fprintf('No original code/WAV/Simulink changes. Output: %s\n',out);
fprintf('Check MATLAB figures 03, 04, 07, 09 and CSV tables 01, 02, 05, 06, 08.\n');
end

function confirmed = consecutiveGate(positive,needed)
confirmed=false(size(positive));
run=0;
for j=1:numel(positive)
    if positive(j), run=run+1; else, run=0; end
    confirmed(j)=(run>=needed);
end
end
