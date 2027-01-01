function R = stereon_wow_engine(mode, seconds, opt)
%STEREON_WOW_ENGINE Physically motivated stereo audio + DSP evidence.
% Simulation: propagated mathematical rotor source, known position; NOT a
% flight recording. Prototype: unmodified ESP32/INMP441 WAV; range unknown.
% Geometry: two mics at +/-0.07 m, 16 kHz, speed of sound 343 m/s.
% A TWO-MIC pair only identifies a projected bearing: front/back ambiguous.
if nargin < 3, opt = struct(); end
Fs = getOpt(opt,'Fs',16000); d = 0.14; c = 343;
winSec = 0.5;
N = round(winSec*Fs);
seconds = max(winSec, seconds);
mode = lower(char(mode));
R = struct('mode',mode,'Fs',Fs,'micDistance_m',d,'soundSpeed_mps',c,...
    'isSimulation',strcmp(mode,'simulation'),'time_s',seconds,...
    'trueBearing_deg',NaN,'knownRange_m',NaN,'geometryTau_us',NaN,...
    'fileLabel','','sourceDescription','', 'raw',[], 'filtered',[],...
    'lag_samples',NaN,'tdoa_us',NaN,'angle_deg',NaN,'peakCorr',NaN,...
    'xcLags',[],'xcVals',[],'frequency_Hz',[],'psd_dBHz',[],...
    'highBand_pct',NaN,'bandGate',false,'rms',NaN,'isValidDirection',false);
if strcmp(mode,'simulation')
    range = getOpt(opt,'Range_m',1.85);
    snr = getOpt(opt,'SNR_dB',23);
    speed = getOpt(opt,'OrbitSpeed_deg_s',32);
    bearing = getOpt(opt,'FixedAngle_deg',mod(-72+speed*seconds+180,360)-180);
    R.trueBearing_deg = bearing;
    R.knownRange_m = range;
    R.sourceDescription = 'MATHEMATICAL ROTOR + PROPAGATION / NOT A FLIGHT';
    R.fileLabel='SIMULATED MOVING SOURCE';
    theta = deg2rad(bearing);
    src = [range*sin(theta), range*cos(theta), 1.45];
    micL = [-d/2, 0, 0.99]; micR=[d/2,0,0.99];
    distL=norm(src-micL); distR=norm(src-micR);
    R.geometryTau_us = 1e6*(distL-distR)/c;
    % Common complex rotor signature with deterministic broadband variation.
    % Independent synthetic mic noise yields a controllable channel SNR.
    t = seconds - winSec + (0:N-1)'/Fs;
    sL = sourceWave(t-distL/c)/distL;
    sR = sourceWave(t-distR/c)/distR;
    clean = [sL sR];
    signalPower = mean(clean(:).^2);
    noiseRMS = sqrt(signalPower/(10^(snr/10)));
    nL = noiseWave(t,1); nR = noiseWave(t,2);
    nL = nL/max(std(nL),eps); nR=nR/max(std(nR),eps);
    R.raw = clean + noiseRMS*[nL nR];
else
    x = getOpt(opt,'Audio',[]);
    assert(~isempty(x),'STEREON:MissingAudio', 'Prototype mode needs opts.Audio.');
    assert(size(x,2)==2 && Fs==16000,'STEREON:WAV', ...
        'Prototype WAV must be 16 kHz stereo.');
    last = min(size(x,1),max(N,round(seconds*Fs)));
    first=max(1,last-N+1);
    R.raw=double(x(first:last,:));
    if size(R.raw,1)<N, R.raw=[zeros(N-size(R.raw,1),2);R.raw]; end
    R.fileLabel=getOpt(opt,'Label','RECORDED PROTOTYPE WAV');
    R.sourceDescription='ESP32-S3 INMP441 WAV / RANGE NOT OBSERVED';
end
% Physical causality: filter is applied FORWARD, not filtfilt.
% This is display bandpass for stereo timing/FFT, not the RAW high-band
% spectral feature below. Exact v2 SOS is packaged separately.
[b,a] = butter(4,[100 3500]/(Fs/2),'bandpass');
R.filtered = [filter(b,a,R.raw(:,1)) filter(b,a,R.raw(:,2))];
% Signed normalised cross correlation on differentiated bandpass signals.
L=diff(R.filtered(:,1)); Q=diff(R.filtered(:,2));
maxLag=ceil(Fs*d/c);
if std(L)>1e-9 && std(Q)>1e-9
    [v,lags]=xcorr(L-mean(L),Q-mean(Q),maxLag,'coeff');
    [pk,idx] = max(v);
    lag = lags(idx);
    if idx>1 && idx<numel(v)
        A=v(idx-1); B=v(idx); C=v(idx+1);
        denom=A-2*B+C;
        if abs(denom)>1e-10
            offset=0.5*(A-C)/denom;
            lag=lag+max(-0.5,min(0.5,offset));
        end
    end
    lag=max(-Fs*d/c,min(Fs*d/c,lag));
    R.lag_samples=lag;
    R.tdoa_us=1e6*lag/Fs;
    R.angle_deg=asind(max(-1,min(1,c*lag/(Fs*d))));
    R.peakCorr=pk;
    R.isValidDirection=(pk>=0.35); % preliminary confidence gate
    R.xcLags=lags;
    R.xcVals=v;
else
    R.xcLags=-maxLag:maxLag;
    R.xcVals=zeros(numel(R.xcLags),1);
    R.peakCorr=0;
end
% Welch PSD of each ORIGINAL channel. Critically, 3500-6000 Hz is outside
% the v2 filtered 100-3500 Hz band. Neither high-band ratio nor gate is
% an independently validated drone detector or ESP32 TinyML output.
px = []; fy=[];
for ch=1:2
    [p,f] = pwelch(R.raw(:,ch),hann(2048,'periodic'),1024,4096,Fs);
    if isempty(px), px=zeros(numel(f),2);fy=f; end
    px(:,ch)=p;
end
powerPsd=mean(px,2);
whole=fy>=100 & fy<=6000;
high=fy>=3500 & fy<=6000;
R.highBand_pct=100*sum(powerPsd(high))/max(sum(powerPsd(whole)),eps);
R.frequency_Hz=fy;
R.psd_dBHz=10*log10(max(px,1e-14));
R.rms=sqrt(mean(R.raw(:).^2));
R.bandGate=(R.highBand_pct>=15 && R.rms>=0.003);
end

function v=sourceWave(t)
% Smooth rotor tones plus distinct chirped broadband-like signatures.
v=0.32*sin(2*pi*173*t +0.19*sin(2*pi*0.65*t)) + ...
  0.18*sin(2*pi*346*t)+0.12*sin(2*pi*519*t)+...
  0.09*sin(2*pi*875*t+0.5*sin(2*pi*1.3*t)) + ...
  0.10*sin(2*pi*(1350*t+85*t.^2)) + ...
  0.07*sin(2*pi*(2780*t+45*t.^2)) + ...
  0.05*sin(2*pi*4217.1*t+2.2*sin(2*pi*3*t)) + ...
  0.045*sin(2*pi*5283.7*t);
v = v.*(0.84+0.16*sin(2*pi*4.8*t).^2);
end
function n=noiseWave(t,ch)
if ch==1, f=[1029.13 2717.73 3797.31 599.33 4811.17];
else, f=[1159.87 2399.11 4093.21 739.31 5119.77]; end
n=zeros(size(t));
for k=1:numel(f), n=n+sin(2*pi*f(k)*t+k^2); end
end
function v=getOpt(s,k,def)
if isfield(s,k) && ~isempty(s.(k)), v=s.(k);else, v=def;end
end
