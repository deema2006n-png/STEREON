function T2 = ECE270_PART4_PHASE2()
%ECE270_PART4_PHASE2 Explore a TEMPORAL raw-stereo PSD feature (NOT core v2).
% No changes to original MATLAB, WAV files, or Simulink models.
% Pilot data only; NOT independently measured classification accuracy.
core = fileparts(which('RUN_ECE270'));
assert(~isempty(core),'ECE270:Path','Add the original 01_CORE_v2_ORIGINAL folder to the MATLAB path first.');
audioDir = fullfile(fileparts(core),'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
assert(isfolder(audioDir),'ECE270:Data','Audio folder not found: %s',audioDir);
out = fullfile(tempdir,'ECE270_PART4_PHASE2');
if ~isfolder(out), mkdir(out); end
names = {'drone-playback-center.wav';'fan-center.wav';'room-background.wav'};
shortNames = {'Phone-played drone';'Fan';'Room background'};
threshold = 15;  % Chosen with pilot data. NOT validated on unseen recordings.
consecutiveNeeded = 3;
windowSeconds = 0.5; % Nonoverlapping frames; decisions at WINDOW END.
N = numel(names);
WindowCount = zeros(N,1); PositiveFrames = zeros(N,1);
PersistentFrames = zeros(N,1); MedianRatio = zeros(N,1);
FirstConfirm_s = nan(N,1);
timeTrace = cell(N,1); ratioTrace = cell(N,1); confirmedTrace = cell(N,1);
rows = table();
for k = 1:N
    path = fullfile(audioDir,names{k});
    assert(isfile(path),'ECE270:WAV','Missing WAV file: %s',path);
    [x,fs] = audioread(path);
    assert(size(x,2)==2 && fs>12000,'ECE270:Format','Expected 2-channel, Fs>12000 WAV.');
    samplesPerFrame = round(fs*windowSeconds);
    count = floor(size(x,1)/samplesPerFrame);
    ratios = zeros(count,1); rmsValue = zeros(count,1);
    t = ((1:count)'*samplesPerFrame)/fs;
    win = hamming(1024,'periodic');
    for j=1:count
        inds = (j-1)*samplesPerFrame+(1:samplesPerFrame);
        z = x(inds,:) - mean(x(inds,:),1);
        rmsValue(j) = sqrt(mean(z(:).^2));
        [L,f] = pwelch(z(:,1),win,512,2048,fs);
        [R,~] = pwelch(z(:,2),win,512,2048,fs);
        power = (L+R)/2; % Average PSD POWER. Avoid L+R phase cancellation.
        reference = f>=100 & f<=6000;
        high = f>=3500 & f<=6000;
        ratios(j)=100*sum(power(high))/max(sum(power(reference)),eps);
    end
    above = ratios >= threshold;
    confirmed = false(count,1); runLength=0;
    for j=1:count
        if above(j), runLength=runLength+1; else, runLength=0; end
        confirmed(j) = runLength>=consecutiveNeeded;
    end
    WindowCount(k)=count; PositiveFrames(k)=sum(above);
    PersistentFrames(k)=sum(confirmed); MedianRatio(k)=median(ratios);
    first=find(confirmed,1,'first');
    if ~isempty(first), FirstConfirm_s(k)=t(first); end
    timeTrace{k}=t; ratioTrace{k}=ratios; confirmedTrace{k}=confirmed;
    tab=table(repmat(string(names{k}),count,1),(1:count)',t,rmsValue,ratios,above,confirmed, ...
        'VariableNames',{'File','Frame','WindowEnd_s','StereoRMS','HighBand_pct','Above15pct','Confirmed3Windows'});
    rows=[rows;tab]; %#ok<AGROW>
end
T2=table(string(names),WindowCount,MedianRatio,PositiveFrames,PersistentFrames,FirstConfirm_s, ...
    'VariableNames',{'File','Windows','MedianHighBand_pct','AboveThresholdFrames', ...
    'PersistentFrames','FirstConfirmation_s'});
disp(T2);
writetable(T2,fullfile(out,'01_Phase2_Summary.csv'));
writetable(rows,fullfile(out,'02_Phase2_Window_Details.csv'));

fig=figure('Visible','off','Color','w');
tiledlayout(3,1,'TileSpacing','compact');
for k=1:N
    nexttile;
    plot(timeTrace{k},ratioTrace{k},'o-','LineWidth',1); hold on;
    yline(threshold,'--','15% exploratory threshold');
    approved=confirmedTrace{k};
    if any(approved)
        plot(timeTrace{k}(approved),ratioTrace{k}(approved),'s','MarkerSize',7,'LineWidth',1.5);
        legend('PSD high-band feature','Threshold','After persistence','Location','best');
    end
    title(sprintf('%s: %d/%d confirmed frames',shortNames{k},sum(approved),numel(approved)));
    xlabel('Window end (s)'); ylabel('High-band energy (%)');
    xlim([0,10]); ylim([0,60]); grid on;
end
exportgraphics(fig,fullfile(out,'03_Phase2_Temporal_Features.png'),'Resolution',200);
close(fig);

thresholds=(5:5:40)'; sensitivity=zeros(numel(thresholds),N);
for k=1:N
    for j=1:numel(thresholds)
        yes=ratioTrace{k}>=thresholds(j); runLength=0;
        for n=1:numel(yes)
            if yes(n),runLength=runLength+1;else,runLength=0;end
            sensitivity(j,k)=sensitivity(j,k)+(runLength>=consecutiveNeeded);
        end
    end
end
W=table(thresholds,sensitivity(:,1),sensitivity(:,2),sensitivity(:,3), ...
    'VariableNames',{'Threshold_pct','DronePhoneFrames','FanFrames','RoomFrames'});
writetable(W,fullfile(out,'04_Phase2_Threshold_Sweep.csv'));
fig=figure('Visible','off','Color','w');
plot(thresholds,sensitivity,'o-','LineWidth',1.5);grid on;
xline(threshold,'--','Exploratory threshold');
xlabel('High-band threshold (%)');ylabel('Persistent-positive 0.5 s frames');
title('Threshold sensitivity on pilot recordings (NOT independent accuracy)');
legend(shortNames,'Location','best');
exportgraphics(fig,fullfile(out,'05_Phase2_Threshold_Sweep.png'),'Resolution',200);
close(fig);

fprintf('\nPHASE 2 complete. Results: %s\n',out);
fprintf('NO changes to v2, WAV files, or Simulink. Exploratory pilot clips only.\n');
fprintf('Drone = phone playback, not real flight. Do NOT report classifier accuracy.\n');
end
