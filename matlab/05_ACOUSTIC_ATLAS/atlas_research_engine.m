function [trials,pilot,summary,orbit] = atlas_research_engine(root,verbose)
%ATLAS_RESEARCH_ENGINE Reproducible simulated bearing stress + REAL pilot WAV comparison.
% Calibration/accuracy claims intentionally limited to synthetic geometry.
% Reference geometry: two mics at x=+/-0.07m, z=0.99m, Fs=16000Hz, c=343m/s.
% V3 pilot: 15% RAW high-band PSD and 3 x 0.5-s persistence, NOT TinyML.
if nargin<1 || isempty(root),root=stereon_wow_locate_root();end
if nargin<2,verbose=true;end
Fs=16000;d=.14;c=343;
rec=fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
labels={'Phone-played drone','Fan','Room background'};
files={'drone-playback-center.wav','fan-center.wav','room-background.wav'};
for j=1:3,assert(isfile(fullfile(rec,files{j})),'STEREON:MissingWAV','Missing %s',files{j});end
old=rng; cleanup=onCleanup(@()rng(old)); %#ok<NASGU>
rng(270,'twister');
angles=[-70 -45 -20 0 20 45 70];
snrs=[0 5 10 20 30 40];
rep=4; rows=numel(angles)*numel(snrs)*rep;
SNR_dB=zeros(rows,1); KnownAzimuth_deg=zeros(rows,1);KnownProjected_deg=zeros(rows,1);
Trial=zeros(rows,1);XcorrProjected_deg=nan(rows,1);GCCPHATProjected_deg=nan(rows,1);
XcorrError_deg=nan(rows,1);GCCError_deg=nan(rows,1);
XCorrPeak=zeros(rows,1);XCorrValid=false(rows,1);GCCValid=false(rows,1);
[b,a]=butter(4,[100 3500]/(Fs/2),'bandpass');
idx=0;
for ss=1:numel(snrs)
    for an=1:numel(angles)
        for rr=1:rep
            idx=idx+1;theta=angles(an);snr=snrs(ss);
            [clean,thetaProj]=makeStereo(theta,Fs,d,c);
            sigP=mean(clean(:).^2);
            n=randn(size(clean));n=n-repmat(mean(n),size(n,1),1);
            n=n/sqrt(mean(n(:).^2));
            x=clean+n*sqrt(sigP/10^(snr/10));
            filt=filter(b,a,x);
            L=diff(filt(:,1));R=diff(filt(:,2));
            mlag=ceil(Fs*d/c);
            [xc,lags]=xcorr(L-mean(L),R-mean(R),mlag,'coeff');
            [pk,~]=max(xc);
            lag=peakLag(xc,lags);
            gccLag=phatLag(L,R,mlag);
            xdeg=asind(max(-1,min(1,c*lag/(Fs*d))));
            gdeg=asind(max(-1,min(1,c*gccLag/(Fs*d))));
            SNR_dB(idx)=snr;KnownAzimuth_deg(idx)=theta;
            KnownProjected_deg(idx)=thetaProj;Trial(idx)=rr;
            XcorrProjected_deg(idx)=xdeg;GCCPHATProjected_deg(idx)=gdeg;
            XCorrPeak(idx)=pk;XCorrValid(idx)=(pk>=.35);
            GCCValid(idx)=isfinite(gdeg); % GCC-PHAT: no calibrated confidence gate
            if XCorrValid(idx),XCorrError_deg(idx)=abs(xdeg-thetaProj);end
            if GCCValid(idx),GCCError_deg(idx)=abs(gdeg-thetaProj);end
        end
    end
end
trials=table(SNR_dB,KnownAzimuth_deg,KnownProjected_deg,Trial, ...
    XcorrProjected_deg,GCCPHATProjected_deg,XCorrError_deg,GCCError_deg, ...
    XCorrPeak,XCorrValid,GCCValid);
% Summary is descriptive for synthetic controlled signals only.
MedianXcorrError_deg=nan(numel(snrs),1);MedianGCCError_deg=nan(numel(snrs),1);
XcorrCoverage_pct=zeros(numel(snrs),1);
for j=1:numel(snrs)
    hit=(SNR_dB==snrs(j));XcorrCoverage_pct(j)=100*mean(XCorrValid(hit));
    e=XCorrError_deg(hit);e=e(isfinite(e));
    if ~isempty(e),MedianXcorrError_deg(j)=median(e);end
    e=GCCError_deg(hit);e=e(isfinite(e));
    if ~isempty(e),MedianGCCError_deg(j)=median(e);end
end
summary=table(snrs(:),MedianXcorrError_deg,MedianGCCError_deg, ...
    XcorrCoverage_pct,'VariableNames',{'SNR_dB','Xcorr_MedianError_deg', ...
    'GCCPHAT_MedianError_deg','Xcorr_Valid_pct'});
% Full orbit, reuse exact physics engine displayed on screen.
t=0.5:0.5:30;n=numel(t);
TrueAzimuth_deg=zeros(n,1);TrueProjected_deg=zeros(n,1);
EstimatedProjected_deg=nan(n,1);PeakCorrelation=zeros(n,1);
for j=1:n
    opt=struct('Fs',Fs,'SNR_dB',23,'OrbitSpeed_deg_s',32);
    R=stereon_wow_engine('simulation',t(j),opt);
    TrueAzimuth_deg(j)=R.trueBearing_deg;
    TrueProjected_deg(j)=asind(max(-1,min(1,sind(R.trueBearing_deg))));
    PeakCorrelation(j)=R.peakCorr;
    if R.isValidDirection,EstimatedProjected_deg(j)=R.angle_deg;end
end
orbit=table(t(:),TrueAzimuth_deg,TrueProjected_deg,EstimatedProjected_deg, ...
    PeakCorrelation,'VariableNames',{'Time_s','TrueAzimuth_deg', ...
    'FarFieldProjected_deg','EstimatedProjected_deg','CorrPeak'});
% Frame evidence calculated independently per recorded microphone, no data leakage.
File=strings(0,1);WindowEnd_s=zeros(0,1);HighBand_pct=zeros(0,1);
StereoRMS=zeros(0,1);Qualified=false(0,1);Persistent=false(0,1);
for j=1:3
    [x,fs]=audioread(fullfile(rec,files{j}));
    assert(fs==Fs && size(x,2)==2 && size(x,1)==fs*10, ...
        'STEREON:Format','Expected 10-second 16-kHz stereo WAV');
    N=Fs/2;count=0;
    for k=1:20
        seg=double(x((k-1)*N+(1:N),:));seg=seg-mean(seg,1);
        [pL,f]=pwelch(seg(:,1),hamming(1024,'periodic'),512,2048,Fs);
        [pR,~]=pwelch(seg(:,2),hamming(1024,'periodic'),512,2048,Fs);
        p=pL+pR;den=sum(p(f>=100&f<=6000));
        high=100*sum(p(f>=3500&f<=6000))/max(den,eps);
        rms=sqrt(mean(seg(:).^2));qual=(high>=15 && rms>=.003);
        if qual,count=count+1;else,count=0;end
        File(end+1,1)=string(labels{j}); %#ok<AGROW>
        WindowEnd_s(end+1,1)=k*.5; %#ok<AGROW>
        HighBand_pct(end+1,1)=high; %#ok<AGROW>
        StereoRMS(end+1,1)=rms; %#ok<AGROW>
        Qualified(end+1,1)=qual; %#ok<AGROW>
        Persistent(end+1,1)=count>=3; %#ok<AGROW>
    end
end
pilot=table(File,WindowEnd_s,HighBand_pct,StereoRMS,Qualified,Persistent);
if verbose
    disp(summary);
    counts=[sum(Persistent(1:20)),sum(Persistent(21:40)),sum(Persistent(41:60))];
    fprintf('STEREON real pilot confirmed windows [drone fan room]: [%d %d %d]\n',counts);
    fprintf('ATTENTION: Synthetic SNR trial results are NOT measured prototype accuracy.\n');
end
end

function [x,projected]=makeStereo(theta,Fs,d,c)
N=8000;t=(0:N-1)'/Fs; radius=1.85;
src=[radius*sind(theta),radius*cosd(theta),1.55];
L=norm(src-[-d/2 0 .99]);R=norm(src-[d/2 0 .99]);
% Physically determined delay from distance to each microphone.
projected=asind(max(-1,min(1,(L-R)/d)));
x=[rotor(t-L/c)/L,rotor(t-R/c)/R];
end
function s=rotor(t)
s=.34*sin(2*pi*173*t+.19*sin(2*pi*.65*t)) ...
 + .17*sin(2*pi*346*t)+.11*sin(2*pi*519*t) ...
 + .09*sin(2*pi*875*t+.4*sin(2*pi*1.3*t)) ...
 + .10*sin(2*pi*(1350*t+85*t.^2))+.06*sin(2*pi*4217*t);
s=s.*(.84+.16*sin(2*pi*4.8*t).^2);
end
function lag=peakLag(v,lags)
[~,k]=max(v);lag=double(lags(k));
if k>1 && k<numel(v)
    aa=v(k-1);bb=v(k);cc=v(k+1);dd=aa-2*bb+cc;
    if abs(dd)>1e-12,lag=lag+max(-.5,min(.5,.5*(aa-cc)/dd));end
end
end
function lag=phatLag(L,R,mlag)
% GCC-PHAT is a comparison method, not a claim of better measured results.
N=numel(L);M=2^nextpow2(2*N-1);
A=fft(L,M);B=fft(R,M);S=A.*conj(B);
CC=real(ifft(S./max(abs(S),1e-12)));
win=[CC(end-mlag+1:end);CC(1:mlag+1)];
lag=peakLag(win,(-mlag:mlag)');
end
