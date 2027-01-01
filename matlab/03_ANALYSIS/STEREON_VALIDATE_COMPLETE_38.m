function [Summary, Frames, Inventory] = STEREON_VALIDATE_COMPLETE_38(zipPath)
% STEREON_VALIDATE_COMPLETE_38  | ECE270 | separate MATLAB validation.
%
% USAGE (MATLAB Online):
%  [Summary,Frames,Inventory] = STEREON_VALIDATE_COMPLETE_38( ...
%      'STEREON_recordings_COMPLETE_38files_2026-11-23.zip');
%
% Objective: a reproducible comparison of TWO TDOA frequency bands across
% all 11 paired drone takes (6 REAL BetaFPV + 5 SPEAKER-PLAYBACK demos).
% The additional 9 background WAV files are audited, not assigned drone
% direction labels. Missing microphone channels from hardware issues are
% recorded, NOT fabricated or used in two-channel TDOA.
%
% Original V3, V4, Simulink, and input audio are NEVER modified.
% Requires Signal Processing Toolbox (butter, filtfilt, xcorr, freqz, zplane).
% IMPORTANT: direction-label agreement is NOT angle accuracy, drone
% detection accuracy, or a validation of embedded TinyML.

if nargin < 1 || isempty(zipPath)
    zipPath = 'STEREON_recordings_COMPLETE_38files_2026-11-23.zip';
end
assert(isfile(zipPath), 'Cannot find ZIP. Upload it to MATLAB Drive and specify its path: %s', zipPath);
[zipFolder, ~, ~] = fileparts(zipPath);
if isempty(zipFolder), zipFolder = pwd; end
out = fullfile(zipFolder, ['STEREON_MATLAB_VALIDATION_' datestr(now,'yyyymmdd_HHMMSS')]);
mkdir(out);
root = fullfile(out,'AUDIO_EXTRACTED');
unzip(zipPath,root);
droneDir = fullfile(root,'drone');
backDir  = fullfile(root,'background');
assert(isfolder(droneDir) && isfolder(backDir), ...
    'Complete archive should have drone/ and background/ folders');

Fs = 16000; d = 0.14; c = 343;
maxLag = d*Fs/c;                 % 6.5306 samples, physically admissible
lagSearch = ceil(maxLag);       % cross-correlation evaluated at -7...+7
spatialLimitHz = c/(2*d);      % 1225 Hz half-wavelength guideline
rhoThreshold = 0.35;            % exploratory window-selection threshold
bands = [100 3500; 300 1200];
winSamples = Fs/2;             % non-overlapping 0.5 second windows

%% 1. Audit EVERY WAV in complete 38-file archive.
invFile = strings(0,1); invLabel = strings(0,1);
invSource = strings(0,1); invRole = strings(0,1);
invPair = strings(0,1); invTest = false(0,1);
invDuration = zeros(0,1); invFs = zeros(0,1);
for folderIndex = 1:2
    if folderIndex == 1
        folderPath = droneDir; category = "drone";
    else
        folderPath = backDir;  category = "background";
    end
    entries = dir(fullfile(folderPath,'*.wav'));
    for ii=1:numel(entries)
        name = string(entries(ii).name);
        inf = audioinfo(fullfile(folderPath,entries(ii).name));
        assert(inf.SampleRate == Fs && inf.NumChannels == 1, ...
            'Expected mono 16 kHz audio: %s', entries(ii).name);
        if contains(name,'_micL')
            opposite = replace(name,'_micL','_micR'); role = "L";
        elseif contains(name,'_micR')
            opposite = replace(name,'_micR','_micL'); role = "R";
        else
            opposite = ""; role = "UNKNOWN";
        end
        if opposite ~= "" && isfile(fullfile(folderPath,char(opposite)))
            pairStatus = "PAIR_AVAILABLE";
        else
            pairStatus = "SINGLE_MIC_RECORDING";
        end
        if contains(name,'BetaFPV')
            src = "REAL_BETAFPV";
        elseif contains(name,'demo-clip')
            src = "SPEAKER_PLAYBACK";
        elseif category == "background"
            src = "BACKGROUND";
        else
            src = "PHONE_OR_OTHER";
        end
        invFile(end+1,1)=category+"/"+name; %#ok<AGROW>
        invLabel(end+1,1)=category; %#ok<AGROW>
        invSource(end+1,1)=src; %#ok<AGROW>
        invRole(end+1,1)=role; %#ok<AGROW>
        invPair(end+1,1)=pairStatus; %#ok<AGROW>
        invTest(end+1,1)=contains(name,'_TEST'); %#ok<AGROW>
        invDuration(end+1,1)=inf.Duration; %#ok<AGROW>
        invFs(end+1,1)=inf.SampleRate; %#ok<AGROW>
    end
end
Inventory = table(invFile,invLabel,invSource,invRole,invPair,invTest, ...
    invDuration,invFs,'VariableNames',{'File','Class','Source','Mic', ...
    'ChannelAvailability','HeldOutForTinyML','Duration_s','SampleRate_Hz'});
assert(height(Inventory)==38, 'Expected exactly 38 WAV files; got %d',height(Inventory));
assert(nnz(Inventory.Class=="drone")==29 && nnz(Inventory.Class=="background")==9, ...
    'Expected 29 drone and 9 background recordings');
writetable(Inventory,fullfile(out,'01_Complete_38WAV_Inventory.csv'));

%% 2. Estimate TDOA from ALL 11 drone L/R pairs, for two bands.
allLeftFiles = dir(fullfile(droneDir,'*_micL*.wav'));
% One earlier take (12) has micL only because of the hardware recording issue.
% Exclude that take from two-channel TDOA without treating it as a paired file.
leftFiles = allLeftFiles([]);
for q=1:numel(allLeftFiles)
    candidate = string(allLeftFiles(q).name);
    opposite = replace(candidate,'_micL','_micR');
    if isfile(fullfile(droneDir,char(opposite)))
        leftFiles(end+1,1) = allLeftFiles(q); %#ok<AGROW>
    end
end
assert(numel(leftFiles)==11,'Expected 11 matched drone L/R pairs; found %d',numel(leftFiles));

sumPair = strings(0,1); sumGroup = strings(0,1); sumLabel = strings(0,1);
sumLo = [];sumHi=[];sumMedLag=[];sumMedCorr=[];
sumTotal=[];sumSelect=[];sumMatch=[];sumCoverage=[];sumAgreement=[];
frmPair = strings(0,1);frmGroup = strings(0,1);frmLabel=strings(0,1);
frmLo=[];frmHi=[];frmIx=[];frmLag=[];frmCorr=[];frmSelected=[];frmMatch=[];

for bi=1:size(bands,1)
    band = bands(bi,:);
    [b,a] = butter(4,band/(Fs/2),'bandpass');
    for fi=1:numel(leftFiles)
        leftName = string(leftFiles(fi).name);
        rightName = replace(leftName,'_micL','_micR');
        assert(isfile(fullfile(droneDir,char(rightName))), ...
            'Missing right mic for left file: %s',char(leftName));
        [x,fsL] = audioread(fullfile(droneDir,char(leftName)));
        [y,fsR] = audioread(fullfile(droneDir,char(rightName)));
        assert(fsL==Fs && fsR==Fs && iscolumn(x) && iscolumn(y) && ...
            numel(x)==numel(y),'Invalid L/R pair: %s',char(leftName));
        if contains(lower(leftName),'_right')
            expected = "RIGHT";
        elseif contains(lower(leftName),'_left')
            expected = "LEFT";
        elseif contains(lower(leftName),'_front')
            expected = "FRONT";
        else
            error('Cannot infer filename direction label: %s',char(leftName));
        end
        if contains(leftName,'BetaFPV')
            group = "REAL_BETAFPV";
        else
            group = "SPEAKER_PLAYBACK";
        end
        pairID = replace(leftName,'_micL','_PAIR');
        nWin = floor(numel(x)/winSamples);
        allLag = nan(nWin,1); allCorr = nan(nWin,1);
        nSelect=0; nMatch=0;
        for wi=1:nWin
            idx=(wi-1)*winSamples+(1:winSamples);
            sigL = double(x(idx)); sigR = double(y(idx));
            sigL = filtfilt(b,a,sigL-mean(sigL));
            sigR = filtfilt(b,a,sigR-mean(sigR));
            if sqrt(mean(sigL.^2)) < 1e-5 || sqrt(mean(sigR.^2)) < 1e-5
                pk=NaN; lag=NaN; selected=false; match=false;
            else
                [cc,lg] = xcorr(sigL,sigR,lagSearch,'coeff');
                [pk,where] = max(cc);
                lag = lg(where);
                selected=(pk>=rhoThreshold) && (abs(lag)<=maxLag);
                if expected=="RIGHT"
                    signMatch=lag>1;
                elseif expected=="LEFT"
                    signMatch=lag < -1;
                else
                    signMatch=abs(lag)<=1;
                end
                match=selected && signMatch;
            end
            allLag(wi)=lag;allCorr(wi)=pk;
            nSelect=nSelect+double(selected);
            nMatch=nMatch+double(match);
            frmPair(end+1,1)=pairID; %#ok<AGROW>
            frmGroup(end+1,1)=group; %#ok<AGROW>
            frmLabel(end+1,1)=expected; %#ok<AGROW>
            frmLo(end+1,1)=band(1); %#ok<AGROW>
            frmHi(end+1,1)=band(2); %#ok<AGROW>
            frmIx(end+1,1)=wi; %#ok<AGROW>
            frmLag(end+1,1)=lag; %#ok<AGROW>
            frmCorr(end+1,1)=pk; %#ok<AGROW>
            frmSelected(end+1,1)=double(selected); %#ok<AGROW>
            frmMatch(end+1,1)=double(match); %#ok<AGROW>
        end
        sumPair(end+1,1)=pairID; %#ok<AGROW>
        sumGroup(end+1,1)=group; %#ok<AGROW>
        sumLabel(end+1,1)=expected; %#ok<AGROW>
        sumLo(end+1,1)=band(1); %#ok<AGROW>
        sumHi(end+1,1)=band(2); %#ok<AGROW>
        sumMedLag(end+1,1)=median(allLag,'omitnan'); %#ok<AGROW>
        sumMedCorr(end+1,1)=median(allCorr,'omitnan'); %#ok<AGROW>
        sumTotal(end+1,1)=nWin; %#ok<AGROW>
        sumSelect(end+1,1)=nSelect; %#ok<AGROW>
        sumMatch(end+1,1)=nMatch; %#ok<AGROW>
        sumCoverage(end+1,1)=100*nSelect/max(nWin,1); %#ok<AGROW>
        sumAgreement(end+1,1)=100*nMatch/max(nSelect,1); %#ok<AGROW>
    end
end
Summary = table(sumPair,sumGroup,sumLabel,sumLo,sumHi,sumMedLag,sumMedCorr, ...
    sumTotal,sumSelect,sumMatch,sumCoverage,sumAgreement, ...
    'VariableNames',{'PairID','SourceType','LabelFromFilename','BandLow_Hz', ...
    'BandHigh_Hz','MedianLag_samples','MedianPeakCorrelation','TotalWindows', ...
    'SelectedWindows','MatchingSelectedWindows','Selection_pct', ...
    'ConditionalDirectionAgreement_pct'});
Frames = table(frmPair,frmGroup,frmLabel,frmLo,frmHi,frmIx,frmLag,frmCorr, ...
    frmSelected,frmMatch,'VariableNames',{'PairID','SourceType','LabelFromFilename', ...
    'BandLow_Hz','BandHigh_Hz','FrameIndex','Lag_samples','PeakCorrelation', ...
    'Selected','MatchesFilenameDirection'});
writetable(Summary,fullfile(out,'02_TDOA_11Pairs_BandComparison.csv'));
writetable(Frames,fullfile(out,'03_TDOA_AllWindows_Details.csv'));

%% 3. Light-background figures: filter response / Z-plane and band comparison.
[bNew,aNew]=butter(4,[300 1200]/(Fs/2),'bandpass');
[H,Hz]=freqz(bNew,aNew,4096,Fs);
poleRadius=max(abs(roots(aNew)));
f1=figure('Color','w','Position',[80 80 1200 490],'Visible','off');
subplot(1,2,1);
plot(Hz,20*log10(max(abs(H),1e-12)),'LineWidth',1.7);
xlim([0 3000]);ylim([-90 5]);grid on;
xlabel('Frequency (Hz)');ylabel('Magnitude (dB)');
title('Butterworth bandpass | 300-1200 Hz');
subplot(1,2,2);
zplane(bNew,aNew);axis equal;grid on;
title(sprintf('Z-plane | maximum pole radius = %.5f',poleRadius));
exportgraphics(f1,fullfile(out,'04_Frequency_Response_and_Z_Plane.png'),'Resolution',230);
close(f1);

f2=figure('Color','w','Position',[80 80 1150 520],'Visible','off');
comparisonGroups=["REAL_BETAFPV","SPEAKER_PLAYBACK"];
coverage=zeros(2,2);agreement=nan(2,2);
for gi=1:2
    for bi=1:2
        active=Summary.SourceType==comparisonGroups(gi) & ...
            Summary.BandLow_Hz==bands(bi,1);
        countAll=sum(Summary.TotalWindows(active));
        countSelect=sum(Summary.SelectedWindows(active));
        countMatch=sum(Summary.MatchingSelectedWindows(active));
        coverage(gi,bi)=100*countSelect/max(countAll,1);
        if countSelect>0, agreement(gi,bi)=100*countMatch/countSelect; end
    end
end
subplot(1,2,1);
bar(coverage);grid on;ylim([0 100]);
set(gca,'XTickLabel',{'Real BetaFPV','Speaker playback'});
ylabel('Selected windows (%)');title('Correlation-gated coverage');
legend({'100-3500 Hz','300-1200 Hz'},'Location','best');
subplot(1,2,2);
bar(agreement);grid on;ylim([0 100]);
set(gca,'XTickLabel',{'Real BetaFPV','Speaker playback'});
ylabel('Agreement among selected windows (%)');
title('Direction-label agreement (not accuracy)');
legend({'100-3500 Hz','300-1200 Hz'},'Location','best');
exportgraphics(f2,fullfile(out,'05_TDOA_Band_Comparison_PrintFriendly.png'),'Resolution',230);
close(f2);

%% 4. Plain-text reporting summary, including explicit limitations.
reportFile=fullfile(out,'00_READ_ME_FIRST_RESULTS.txt');
fid=fopen(reportFile,'w');
assert(fid~=-1,'Cannot write %s',reportFile);
fprintf(fid,'STEREON ECE270 | COMPLETE 38-WAV MATLAB TDOA VALIDATION\n');
fprintf(fid,'Source: %s\n\n',zipPath);
fprintf(fid,'Dataset: 38 WAV = 29 drone + 9 background.\n');
fprintf(fid,'Drone dual-mic pairs: 11 = 6 real BetaFPV + 5 speaker-playback.\n');
fprintf(fid,'Hardware-issue mono files excluded from 2-mic TDOA: 7 drone files.\n');
fprintf(fid,'Background files audited, but not treated as drone-detection negatives here.\n');
fprintf(fid,'Window length: 0.5 sec; Fs: 16000 Hz; mic spacing: 0.14 m.\n');
fprintf(fid,'Max propagation lag: %.3f samples. Half-wavelength guideline: %.1f Hz.\n',maxLag,spatialLimitHz);
fprintf(fid,'300-1200Hz filter: max pole radius %.6f; discrete-time stable: %s\n\n', ...
    poleRadius,mat2str(poleRadius<1));
for bi=1:2
    for gi=1:2
        active=Summary.BandLow_Hz==bands(bi,1) & Summary.SourceType==comparisonGroups(gi);
        n=sum(Summary.TotalWindows(active));s=sum(Summary.SelectedWindows(active));
        m=sum(Summary.MatchingSelectedWindows(active));
        fprintf(fid,'%d-%d Hz | %s | total %d | selected %d | matching %d | selection %.2f%% | agreement %.2f%%\n', ...
            bands(bi,1),bands(bi,2),comparisonGroups(gi),n,s,m,100*s/max(n,1),100*m/max(s,1));
    end
end
fprintf(fid,'\nSCIENTIFIC LIMITATIONS\n');
fprintf(fid,'- This is direction-label comparison, NOT measured angle error or TinyML classification accuracy.\n');
fprintf(fid,'- 300-1200 Hz is compared, not assumed to outperform 100-3500 Hz.\n');
fprintf(fid,'- Filename L/R/front labels are nominal. Front/back and elevation remain ambiguous.\n');
fprintf(fid,'- Dataset documentation says micL and micR were recorded simultaneously;\n');
fprintf(fid,'  verify shared I2S clock/sample ordering from the acquisition source code.\n');
fprintf(fid,'- Existing V3 dashboard, V4 display, and Phase 5 Simulink are unmodified.\n');
fclose(fid);

fprintf('\nSTEREON COMPLETE 38-WAV VALIDATION FINISHED.\n');
fprintf('Audited %d WAVs. Tested %d dual-mic drone pairs over TWO frequency bands.\n', ...
    height(Inventory),numel(leftFiles));
fprintf('MATLAB artifacts: 3 CSV, 2 PNG, 1 TXT.\n');
fprintf('Results folder: %s\n',out);
fprintf('Keep legacy V3 and V4 untouched.\n');
end
