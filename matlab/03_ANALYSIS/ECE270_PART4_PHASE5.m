function [T5,S5] = ECE270_PART4_PHASE5()
%ECE270_PART4_PHASE5 Standalone MATLAB / Simulink comparison for STEREON.
% PHASE 5: MATLAB calculates 0.5-second PSD features from two-channel
% stereo WAV recordings at 16 kHz.
% Simulink independently executes threshold, RMS gate and 3-window persistence.
% The PSD feature is supplied to Simulink; Simulink does NOT compute PSD,
% microphone TDOA or ESP32 TinyML. No original v2 sources are modified.
%
% Prerequisites: MATLAB, Signal Processing Toolbox, Simulink, original
% handoff folder on MATLAB path (RUN_ECE270.m must be discoverable).
% Outputs: T5 (pilot clip comparisons), S5 (synthetic non-drone limitation).
% WAV input unchanged; exported files are in tempdir/ECE270_PART4_PHASE5.

core = fileparts(which('RUN_ECE270'));
assert(~isempty(core),'STEREON:Path', ...
    'Add original 01_CORE_v2_ORIGINAL folder to MATLAB path.');
root = fileparts(core);
audioDir = fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
assert(isfolder(audioDir),'STEREON:Audio','Missing recordings: %s',audioDir);
addpath(core,'-begin');
load_system('simulink');

outDir = fullfile(tempdir,'ECE270_PART4_PHASE5');
if ~isfolder(outDir), mkdir(outDir); end
frameSeconds = 0.5;
featureThresholdPct = 15; % Exploratory fixed threshold selected on pilot data.
consecutiveNeeded = 3;
fsRequired = 16000;
cfg = sentinel_config();
rmsFloor = cfg.rmsFloor;
assert(consecutiveNeeded == 3 && rmsFloor>=0, ...
    'STEREON:Settings','Invalid illustrative detector settings.');

% One dedicated model, not a modification or copy of the original SLX.
model = 'STEREON_P5_PSD_Persistence';
assert(~bdIsLoaded(model),'STEREON:ModelLoaded', ...
    'The Phase 5 model is already loaded. Close that model, then rerun.');
new_system(model);
cleanup = onCleanup(@() closeIfLoaded(model)); %#ok<NASGU>
setupModel(model,frameSeconds,featureThresholdPct,rmsFloor);

fileNames = {'drone-playback-center.wav'; ...
             'fan-center.wav'; ...
             'room-background.wav'};
fileDescriptions = {'Phone playback (not flying drone)'; ...
                    'Fan';'Room background'};
clipCount = numel(fileNames);
Windows = zeros(clipCount,1);
MatlabConfirmed = zeros(clipCount,1);
SimulinkConfirmed = zeros(clipCount,1);
DecisionMismatches = zeros(clipCount,1);
PSDInputMaxError = zeros(clipCount,1);
RMSInputMaxError = zeros(clipCount,1);
FirstConfirmation_s = nan(clipCount,1);
OriginalV2Candidate_pct = zeros(clipCount,1);
features = cell(clipCount,1);
simFlags = cell(clipCount,1);

for k=1:clipCount
    wav = fullfile(audioDir,fileNames{k});
    assert(isfile(wav),'STEREON:WAV','Missing WAV: %s',wav);
    [x,fs] = audioread(wav);
    validateWav(x,fs,fsRequired);
    f = extractPsdFrames(x,fs,frameSeconds,featureThresholdPct, ...
        rmsFloor,consecutiveNeeded);
    features{k} = f;
    runLog = simulateFeatureModel(model,f,frameSeconds);
    simFlags{k} = runLog.confirmed;
    Windows(k)=numel(f.endTime);
    MatlabConfirmed(k)=sum(f.confirmed);
    SimulinkConfirmed(k)=sum(runLog.confirmed);
    DecisionMismatches(k)=nnz(xor(f.confirmed,runLog.confirmed));
    PSDInputMaxError(k)=max(abs(f.highPct-runLog.highPct));
    RMSInputMaxError(k)=max(abs(f.rms-runLog.rms));
    ind=find(f.confirmed,1,'first');
    if ~isempty(ind), FirstConfirmation_s(k)=f.endTime(ind); end
    a=sentinel_analyze(x,fs,cfg,struct('label', ...
        'STEREON PILOT RECORDING / SOURCE NOT INDEPENDENTLY VERIFIED'));
    OriginalV2Candidate_pct(k)=100*mean(a.reference.candidate);

    assert(DecisionMismatches(k)==0 && ...
        isequal(f.highOnly,runLog.highOnly) && ...
        isequal(f.energyOk,runLog.energyOk) && ...
        isequal(f.qualified,runLog.qualified) && ...
        PSDInputMaxError(k)<1e-10 && RMSInputMaxError(k)<1e-10, ...
        'STEREON:Mismatch','Simulink and MATLAB gates disagree for %s.',fileNames{k});
end
T5 = table(string(fileNames),Windows,MatlabConfirmed,SimulinkConfirmed, ...
    DecisionMismatches,PSDInputMaxError,RMSInputMaxError, ...
    OriginalV2Candidate_pct,FirstConfirmation_s, ...
    'VariableNames',{'File','Windows','MATLAB_Confirmed', ...
    'Simulink_Confirmed','Decision_Mismatches', ...
    'PSD_Input_MaxError','RMS_Input_MaxError', ...
    'OriginalV2Candidate_pct','FirstConfirmation_s'});
disp(T5);
writetable(T5,fullfile(outDir,'01_MATLAB_vs_Simulink_Verification.csv'));

% A deliberate non-drone limitation check: 4500-Hz tone should trigger
% the simple PSD heuristic even though it is NOT a drone.
t=(0:fsRequired*2-1)'/fsRequired;
synthNames={'Silence';'400Hz tone';'4500Hz tone'};
synthSignals={zeros(numel(t),2); ...
    repmat(0.08*sin(2*pi*400*t),1,2); ...
    repmat(0.08*sin(2*pi*4500*t),1,2)};
MatlabConfirmed=zeros(3,1); SimulinkConfirmed=zeros(3,1);
DecisionMismatches=zeros(3,1); MedianHighBand_pct=zeros(3,1);
for k=1:3
    f=extractPsdFrames(synthSignals{k},fsRequired,frameSeconds, ...
        featureThresholdPct,rmsFloor,consecutiveNeeded);
    s=simulateFeatureModel(model,f,frameSeconds);
    MatlabConfirmed(k)=sum(f.confirmed);
    SimulinkConfirmed(k)=sum(s.confirmed);
    DecisionMismatches(k)=nnz(xor(f.confirmed,s.confirmed));
    MedianHighBand_pct(k)=median(f.highPct);
    assert(DecisionMismatches(k)==0,'STEREON:SyntheticMismatch', ...
        'Synthetic check mismatch: %s',synthNames{k});
end
S5=table(string(synthNames),MedianHighBand_pct,MatlabConfirmed, ...
    SimulinkConfirmed,DecisionMismatches,'VariableNames',{ ...
    'SyntheticInput','MedianHighBand_pct','MATLAB_Confirmed', ...
    'Simulink_Confirmed','Decision_Mismatches'});
disp(S5);
writetable(S5,fullfile(outDir,'02_Synthetic_Limitation_Verification.csv'));
assert(S5.MATLAB_Confirmed(1)==0 && ...
    S5.MATLAB_Confirmed(2)==0 && S5.MATLAB_Confirmed(3)>0, ...
    'STEREON:Limitation','Unexpected spectral limitation behavior.');

% Save a portable standalone model with INPUTS FOR THE FIRST PILOT WAV in
% its MODEL WORKSPACE, rather than relying on MATLAB's base workspace.
setInputs(model,features{1},frameSeconds);
modelFile=fullfile(outDir,[model '.slx']);
save_system(model,modelFile);

fig=figure('Visible','off','Color','w', ...
    'Name','STEREON Phase 5 MATLAB vs Simulink');
tiledlayout(3,2,'TileSpacing','compact','Padding','compact');
for k=1:clipCount
    f=features{k};
    nexttile;
    plot(f.endTime,f.highPct,'o-','LineWidth',1.2); hold on;
    yline(featureThresholdPct,'--','15% exploratory threshold');
    grid on; xlabel('Completed window time (s)');
    ylabel('3500-6000 Hz power (%)');
    title(fileDescriptions{k});
    ylim([0 max(45,max(f.highPct)+8)]);
    nexttile;
    stairs(f.endTime,double(f.confirmed),'LineWidth',2); hold on;
    stairs(f.endTime,double(simFlags{k}),'--','LineWidth',1.4);
    grid on; xlabel('Completed window time (s)');
    ylabel('Confirmed (0/1)'); ylim([-0.1 1.15]);
    yticks([0 1]); title('Independent logic: MATLAB vs Simulink');
    if k==1
        legend({'MATLAB','Simulink'},'Location','best');
    end
end
exportgraphics(fig,fullfile(outDir,'03_Logic_Match_Overview.png'), ...
    'Resolution',200);
close(fig);

fprintf('\nSTEREON PHASE 5: ALL SIX DATASETS PASSED MATLAB/Simulink logic matching.\n');
fprintf('3 pilot WAVs plus 3 synthetic signals; not six independent drone trials.\n');
fprintf('Model: %s\n',modelFile);
fprintf('Outputs: %s\n',outDir);
fprintf('IMPORTANT: PSD is precomputed in MATLAB, NOT inside Simulink.\n');
fprintf('IMPORTANT: 4500-Hz non-drone tone can trigger this heuristic.\n');
fprintf('No original v2, WAV, TinyML, ESP32 firmware, or original SLX edited.\n');
end

function f=extractPsdFrames(x,fs,frameSec,highThreshold,rmsFloor,persist)
% Independent reimplementation of the Phase 4 pilot feature calculation.
frameLen=round(fs*frameSec);
n=floor(size(x,1)/frameLen);
assert(n>=persist,'STEREON:Short','Not enough complete audio frames.');
f.endTime=(1:n)'*frameLen/fs;
f.highPct=zeros(n,1); f.rms=zeros(n,1);
w=hamming(1024,'periodic');
for j=1:n
    s=x((j-1)*frameLen+(1:frameLen),:);
    s=s-mean(s,1);
    f.rms(j)=sqrt(mean(s(:).^2));
    [pL,freq]=pwelch(s(:,1),w,512,2048,fs);
    [pR,~]=pwelch(s(:,2),w,512,2048,fs);
    p=pL+pR;
    high=freq>=3500 & freq<=6000;
    reference=freq>=100 & freq<=6000;
    denominator=sum(p(reference));
    if denominator>eps
        f.highPct(j)=100*sum(p(high))/denominator;
    end
end
f.highOnly=f.highPct>=highThreshold;
f.energyOk=f.rms>=rmsFloor;
f.qualified=f.highOnly & f.energyOk;
f.confirmed=false(n,1);
for j=1:n
    if j>=persist
        f.confirmed(j)=all(f.qualified(j-persist+1:j));
    end
end
end

function validateWav(x,fs,neededFs)
assert(fs==neededFs && size(x,2)==2 && ...
    size(x,1)>=neededFs*2 && all(isfinite(x(:))), ...
    'STEREON:WAVFormat','Expected >=2 s of finite 16kHz stereo WAV.');
end

function setupModel(model,Ts,highPct,rmsFloor)
set_param(model,'SolverType','Fixed-step','Solver','FixedStepDiscrete', ...
    'FixedStep',num2str(Ts,17),'StartTime','0', ...
    'StopTime','2','ReturnWorkspaceOutputs','on');
ws=get_param(model,'ModelWorkspace');
ws.DataSource='Model File';
assignin(ws,'p5_high_threshold',highPct);
assignin(ws,'p5_rms_floor',rmsFloor);
assignin(ws,'p5_high_input',timeseries([0;0],[0;Ts]));
assignin(ws,'p5_rms_input',timeseries([0;0],[0;Ts]));
numTs=num2str(Ts,17);
add_block('simulink/Sources/From Workspace',[model '/PSD_Power_Percent'], ...
    'VariableName','p5_high_input','SampleTime',numTs, ...
    'Interpolate','off','OutputAfterFinalValue','Holding final value', ...
    'Position',[40 75 210 110]);
add_block('simulink/Sources/From Workspace',[model '/Stereo_Frame_RMS'], ...
    'VariableName','p5_rms_input','SampleTime',numTs, ...
    'Interpolate','off','OutputAfterFinalValue','Holding final value', ...
    'Position',[40 180 210 215]);
add_block('simulink/Logic and Bit Operations/Compare To Constant', ...
    [model '/High_Band_15_Percent'], ...
    'const','p5_high_threshold','relop','>=', ...
    'Position',[275 75 455 110]);
add_block('simulink/Logic and Bit Operations/Compare To Constant', ...
    [model '/RMS_Above_Floor'], ...
    'const','p5_rms_floor','relop','>=', ...
    'Position',[275 180 455 215]);
add_block('simulink/Logic and Bit Operations/Logical Operator', ...
    [model '/Energy_Qualified'],'Operator','AND','Inputs','2', ...
    'Position',[520 120 585 180]);
add_block('simulink/Discrete/Unit Delay',[model '/One_Window_Delay'], ...
    'SampleTime',numTs,'InitialCondition','0', ...
    'Position',[670 245 735 275]);
add_block('simulink/Discrete/Unit Delay',[model '/Two_Window_Delay'], ...
    'SampleTime',numTs,'InitialCondition','0', ...
    'Position',[820 245 885 275]);
add_block('simulink/Logic and Bit Operations/Logical Operator', ...
    [model '/Three_Consecutive_Windows'], ...
    'Operator','AND','Inputs','3', ...
    'Position',[960 110 1020 225]);
add_line(model,'PSD_Power_Percent/1','High_Band_15_Percent/1','autorouting','on');
add_line(model,'Stereo_Frame_RMS/1','RMS_Above_Floor/1','autorouting','on');
add_line(model,'High_Band_15_Percent/1','Energy_Qualified/1','autorouting','on');
add_line(model,'RMS_Above_Floor/1','Energy_Qualified/2','autorouting','on');
add_line(model,'Energy_Qualified/1','One_Window_Delay/1','autorouting','on');
add_line(model,'One_Window_Delay/1','Two_Window_Delay/1','autorouting','on');
add_line(model,'Energy_Qualified/1','Three_Consecutive_Windows/1','autorouting','on');
add_line(model,'One_Window_Delay/1','Three_Consecutive_Windows/2','autorouting','on');
add_line(model,'Two_Window_Delay/1','Three_Consecutive_Windows/3','autorouting','on');
addSink(model,'High_Band_Flag','p5_sim_high_flag','High_Band_15_Percent/1', ...
    [530 25 690 55]);
addSink(model,'Energy_Flag','p5_sim_energy_flag','RMS_Above_Floor/1', ...
    [530 295 690 325]);
addSink(model,'Qualified_Flag','p5_sim_qualified','Energy_Qualified/1', ...
    [690 75 850 105]);
addSink(model,'Persistence_Flag','p5_sim_confirmed', ...
    'Three_Consecutive_Windows/1',[1110 145 1280 180]);
addSink(model,'PSD_Feature_Log','p5_sim_high_input','PSD_Power_Percent/1', ...
    [270 15 445 45]);
addSink(model,'RMS_Feature_Log','p5_sim_rms_input','Stereo_Frame_RMS/1', ...
    [270 245 445 275]);
end

function addSink(model,name,var,source,pos)
add_block('simulink/Sinks/To Workspace',[model '/' name], ...
    'VariableName',var,'SaveFormat','Timeseries', ...
    'MaxDataPoints','inf','SampleTime','-1', ...
    'Decimation','1','Position',pos);
add_line(model,source,[name '/1'],'autorouting','on');
end

function setInputs(model,f,Ts)
% Anchor the first output at t=0 with zero; actual frame decisions start t=Ts.
ws=get_param(model,'ModelWorkspace');
assignin(ws,'p5_high_input',timeseries([0;f.highPct],[0;f.endTime]));
assignin(ws,'p5_rms_input',timeseries([0;f.rms],[0;f.endTime]));
set_param(model,'StopTime',num2str(f.endTime(end),17));
assert(all(abs(diff([0;f.endTime])-Ts)<1e-9), ...
    'STEREON:Time','Window-end times do not match model sample time.');
end

function r=simulateFeatureModel(model,f,Ts)
setInputs(model,f,Ts);
simOutput=sim(model,'ReturnWorkspaceOutputs','on');
expectedTime=[0;f.endTime];
r.highPct=readLog(simOutput,'p5_sim_high_input',expectedTime);
r.rms=readLog(simOutput,'p5_sim_rms_input',expectedTime);
r.highOnly=readLog(simOutput,'p5_sim_high_flag',expectedTime)>0;
r.energyOk=readLog(simOutput,'p5_sim_energy_flag',expectedTime)>0;
r.qualified=readLog(simOutput,'p5_sim_qualified',expectedTime)>0;
r.confirmed=readLog(simOutput,'p5_sim_confirmed',expectedTime)>0;
end

function data=readLog(output,var,tExpected)
ts=output.get(var);
assert(isa(ts,'timeseries'),'STEREON:Log','Missing Simulink log %s.',var);
time=double(ts.Time(:)); values=double(ts.Data(:));
assert(numel(time)==numel(tExpected) && ...
    max(abs(time-tExpected))<1e-8, ...
    'STEREON:Grid','Unexpected Simulink timestamps in log %s.',var);
data=values(2:end); % Skip t=0 initialization; outputs are window-end aligned.
end

function closeIfLoaded(model)
if bdIsLoaded(model)
    close_system(model,0);
end
end
