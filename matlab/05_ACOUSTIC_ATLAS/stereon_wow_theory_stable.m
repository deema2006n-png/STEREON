function P = stereon_wow_theory_stable(root)
%STEREON_WOW_THEORY ECE270 LTI proof on actual stereo prototype WAV.
% Uses the original v2 causal SOS Butterworth design (100-3500 Hz).
% Does NOT confuse RAW 3500-6000 Hz PSD with this filtered signal.
if nargin<1 || isempty(root), root=stereon_wow_locate_root();end
addpath(fullfile(root,'01_CORE_v2_ORIGINAL'),'-begin');
cfg=sentinel_config();Fs=16000;
assert(cfg.filterPrototypeOrder==4,'STEREON:Filter','Unexpected filter design.');
[z,p,k]=butter(cfg.filterPrototypeOrder,cfg.filterBand_Hz/(Fs/2),'bandpass');
[sos,gain]=zp2sos(z,p,k);
sos(1,1:3)=gain*sos(1,1:3);
for j=1:size(sos,1), sos(j,:)=sos(j,:)/sos(j,4); end
poles=[];H=ones(4096,1);f=(0:4095)'*Fs/(2*4096);
for j=1:size(sos,1)
    poles=[poles;roots(sos(j,4:6))]; %#ok<AGROW>
    hj=freqz(sos(j,1:3),sos(j,4:6),4096,Fs);
    H=H.*hj(:);
end
maxRadius=max(abs(poles));
file=fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff', ...
    'recordings','drone-playback-center.wav');
[x,fs]=audioread(file);
assert(fs==Fs && size(x,2)==2,'STEREON:Wav','16 kHz stereo WAV required.');
x=double(x)-mean(x,1);
start=round(2.30*Fs);N=640;
raw=x(start+(1:N),:);
imp=[1;zeros(N-1,1)];
h=cascade(imp,sos);
y1=cascade(raw(:,1),sos);
y2=cascade(raw(:,2),sos);
yConv=conv(raw(:,1),h,'full');yConv=yConv(1:N);
convErr=max(abs(y1-yConv));
linErr=max(abs(cascade(raw(:,1)+raw(:,2),sos)-y1-y2));
shift=31;
sh=[zeros(shift,1);raw(1:end-shift,1)];
ys=cascade(sh,sos);
ref=[zeros(shift,1);y1(1:end-shift)];
shiftErr=max(abs(ys-ref));
P=struct('ButterworthOrder',8,'fs',Fs,'Stable',maxRadius<1, ...
 'PoleMaxRadius',maxRadius,'ConvolutionMaxError',convErr, ...
 'LinearityMaxError',linErr,'TimeShiftMaxError',shiftErr, ...
 'MicSpacing_m',.14,'MaxTDOA_us',1e6*.14/343, ...
 'MaxLag_samples',Fs*.14/343,...
 'OneSampleCenter_deg',asind(343/(Fs*.14)));
assert(P.Stable && convErr<1e-9 && linErr<1e-9 && shiftErr<1e-9, ...
    'STEREON:LTI','Linear causal Butterworth must pass LTI proof.');
clr=[.035 .053 .084]; txt=[.91 .95 1];teal=[.24 .95 .8];
F=figure('Name','STEREON | ECE270 LTI THEORY LAB', 'Color',clr, ...
  'NumberTitle','off','Position',[85 75 1350 780]);
t=tiledlayout(F,2,3,'TileSpacing','compact','Padding','compact');

ax=nexttile(t);plot(ax,f,20*log10(max(abs(H),1e-12)), ...
    'LineWidth',1.35,'Color',teal);grid(ax,'on');xlim(ax,[0 7000]);ylim(ax,[-130 6]);
xline(ax,100,'--','Color',[1 .65 .29]); xline(ax,3500,'--','Color',[1 .65 .29]);
style(ax,'01  |H(e^{j\omega})|    /    FILTER RESPONSE');
xlabel(ax,'Frequency (Hz)');ylabel(ax,'Magnitude (dB)');

ax=nexttile(t);ww=linspace(0,2*pi,400);
plot(ax,cos(ww),sin(ww),':','Color',[.7 .8 .9]);hold(ax,'on');
plot(ax,real(poles),imag(poles),'x','Color',[1 .55 .42], ...
    'LineWidth',2,'MarkerSize',9);axis(ax,'equal');grid(ax,'on');
style(ax,sprintf('02  POLES  /  max |p| = %.5f < 1',maxRadius));
xlabel(ax,'Real(z)');ylabel(ax,'Imag(z)');

ax=nexttile(t);
plot(ax,(0:N-1)/Fs*1000,h,'Color',teal,'LineWidth',1.2);grid(ax,'on');
style(ax,'03  IMPULSE RESPONSE  h[n]');
xlabel(ax,'Time (ms)');ylabel(ax,'Amplitude');

ax=nexttile(t);plot(ax,(0:N-1)/Fs*1000,raw(:,1),'Color',[.35 .72 1]);hold(ax,'on');
plot(ax,(0:N-1)/Fs*1000,y1,'Color',teal);grid(ax,'on');
style(ax,'04  RECORDED INMP441 / FILTERED');
xlabel(ax,'Time (ms)');ylabel(ax,'Amplitude');
legend(ax,{'RAW WAV','causal Butterworth'},'TextColor',txt, ...
    'Color',clr,'FontSize',8);

ax=nexttile(t);plot(ax,(0:N-1)/Fs*1000,y1,'Color',teal,'LineWidth',1.3);hold(ax,'on');
plot(ax,(0:N-1)/Fs*1000,yConv,':','Color',[1 .68 .36],'LineWidth',1.5);
style(ax,sprintf('05  CONVOLUTION  /  error %.2g',convErr));
xlabel(ax,'Time (ms)');ylabel(ax,'Output');grid(ax,'on');
legend(ax,{'SOS filter','x[n]*h[n]'},'TextColor',txt,'Color',clr,'FontSize',8);

ax=nexttile(t);
lag=-6:6;ang=asind(343*lag/(Fs*.14));
stem(ax,lag,ang,'filled','Color',teal,'LineWidth',1.4);grid(ax,'on');
style(ax,sprintf('06  TDOA GRID  /  1 sample = %.2f deg near 0', ...
    P.OneSampleCenter_deg));
xlabel(ax,'Sample lag');ylabel(ax,'Projected angle (deg)');

try
    title(t,'STEREON  /  SIGNALS & SYSTEMS  /  THEORY ↔ REAL WAV', ...
        'Color',txt,'FontSize',17,'FontWeight','bold');
catch
    sgtitle('STEREON | SIGNALS AND SYSTEMS / LTI PROOF');
end
out=fullfile(tempdir,'STEREON_WOW_THEORY');
if ~isfolder(out),mkdir(out);end
P.SavedFigure=fullfile(out,'STEREON_LTI_VALIDATED.png');
P.Figure=F;
% MATLAB Online may show empty/loading tiles when exporting before first paint.
% Display all six original plots first; PNG export is on demand.
exportBtn=uicontrol('Parent',F,'Style','pushbutton','Units','normalized', ...
    'Position',[.842 .944 .142 .046],'String','EXPORT LTI PNG', ...
    'FontSize',9,'FontWeight','bold','Callback',@saveLTI); %#ok<NASGU>
drawnow;
fprintf('STEREON LTI PROOF: PASSED\n');
fprintf('Stable poles: max radius %.8f\n',maxRadius);
fprintf('Filter vs convolution: %.3g\n',convErr);
fprintf('Linearity: %.3g | time invariance: %.3g\n',linErr,shiftErr);
fprintf('Max physical TDOA: %.2f us (%.2f samples)\n',P.MaxTDOA_us,P.MaxLag_samples);
    function saveLTI(~,~)
        drawnow;
        try
            exportapp(F,P.SavedFigure);
            msgbox(['Saved LTI figure: ' P.SavedFigure],'STEREON LTI');
        catch E
            try
                exportgraphics(t,P.SavedFigure,'Resolution',170);
                msgbox(['Saved LTI plot: ' P.SavedFigure],'STEREON LTI');
            catch
                errordlg(E.message,'LTI Image Export');
            end
        end
    end
end
function y=cascade(x,sos)
y=x;
for i=1:size(sos,1)
    y=filter(sos(i,1:3),sos(i,4:6),y);
end
end
function style(ax,ttl)
set(ax,'Color',[.055 .083 .115],'XColor',[.65 .75 .8], ...
    'YColor',[.65 .75 .8],'GridColor',[.33 .40 .47], ...
    'LineWidth',.7,'FontSize',9);
title(ax,ttl,'Color',[.91 .95 1],'FontSize',10,'Interpreter','none');
end
