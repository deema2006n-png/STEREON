function H=STEREON_ATLAS_V4_STABLE(root)
%STEREON_ATLAS_V4 Acoustic inference + reference-inspired CAD view (ECE270).
% A 3D mathematical propagation simulation + separately identified REAL WAV evidence.
% No output claims range, full 360 localization or validated drone identification.
% No edits to original STEREON firmware, Simulink, WAV, MATLAB code.
if nargin<1||isempty(root),root=stereon_wow_locate_root();end
root=char(root);
rec=fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff','recordings');
names={'drone-playback-center.wav','fan-center.wav','room-background.wav',...
       'direction-14cm-up.wav','direction-14cm-center.wav','direction-14cm-right.wav'};
assert(all(cellfun(@(n)isfile(fullfile(rec,n)),names)),'STEREON:MissingWAV','Six WAV recordings are required.');
assert(exist('pwelch','file')~=0&&exist('xcorr','file')~=0,'STEREON:Toolbox',...
    'Signal Processing Toolbox required.');
P.bg=[.015 .025 .044];P.panel=[.047 .074 .113];P.panel2=[.070 .103 .145];
P.grid=[.16 .26 .34];P.txt=[.93 .97 1];P.sub=[.56 .68 .80];
P.aqua=[.19 .94 .80];P.blue=[.29 .69 1];P.gold=[1 .70 .32];P.pink=[1 .33 .47];
H=figure('Name','STEREON / ACOUSTIC ATLAS V4 | STABLE PRODUCT + SIGNALS',...
    'NumberTitle','off','Color',P.bg,'MenuBar','none','ToolBar','none',...
    'Position',[55 40 1590 980],'CloseRequestFcn',@closeNow);
% Product Viewer uses the same renderer successfully on MATLAB Online.
set(H,'Renderer','opengl');
header([.03 .946 .75 .046],'STEREON   /   ACOUSTIC ATLAS V4',24,P.txt,'bold');
header([.031 .911 .77 .028],...
    'MISSION CONTROL   •   PHYSICS-BASED INFERENCE   •   RECORDED EVIDENCE',10,P.sub,'normal');
header([.80 .948 .18 .028],'2 × INMP441  /  14 cm',12,P.aqua,'bold');
header([.802 .920 .18 .021],'16 kHz  |  c = 343 m/s',9,P.sub,'normal');
header([.035 .864 .49 .025],'01   3D ACOUSTIC MODEL / DEVICE + WAV EVIDENCE',10,P.txt,'bold');
header([.621 .864 .33 .025],'02   ESTIMATED OBSERVATIONS',10,P.txt,'bold');
scene=axes('Parent',H,'Units','normalized','Position',[.038 .272 .545 .575]);
style(scene);hold(scene,'on');view(scene,39,25);axis(scene,[-2.55 2.55 -2.55 2.55 -.05 2.8]);
axis(scene,'vis3d');xlabel(scene,'X (m)');ylabel(scene,'Y (m)');zlabel(scene,'Z (m)');
try,camproj(scene,'perspective');catch,end
phi=linspace(0,2*pi,140);
for z=-2.5:.5:2.5
    plot3(scene,[z z],[-2.5 2.5],[0 0],'-','Color',P.grid*.45,'LineWidth',.5);
    plot3(scene,[-2.5 2.5],[z z],[0 0],'-','Color',P.grid*.45,'LineWidth',.5);
end
for r=[.5 1 1.5 2 2.5]
    plot3(scene,r*cos(phi),r*sin(phi),.012+zeros(size(phi)),':',...
        'Color',P.aqua*.30,'LineWidth',.8);
end
% Reference-inspired MATLAB device model (from user's Onshape screenshots).
% Detailed body, TFT, side access, static mast, and three-legged base.
% The form is illustrative; only 14-cm microphone spacing is measured.
cad=stereon_cad_v4('create',scene,P);
% Complete first native 3D rendering before constructing signal panels.
drawnow;
% Procedural 3D quadrotor; sized to be visible. Only represents known SIM location.
drone=hgtransform('Parent',scene);
cube(drone,[0 0 .02],[.50 .25 .12],[.12 .41 .46]);
cube(drone,[0 0 .093],[.26 .15 .060],P.aqua);
prop=gobjects(4,1);rotorPos=zeros(4,2);
for k=1:4
    ang=pi/4+(k-1)*pi/2;
    p=[.38*cos(ang) .38*sin(ang)];rotorPos(k,:)=p;
    line('Parent',drone,'XData',[0 p(1)],'YData',[0 p(2)],...
        'ZData',[.015 .03],'Color',P.blue,'LineWidth',7);
    line('Parent',drone,'XData',p(1)+.135*cos(phi),...
        'YData',p(2)+.135*sin(phi),'ZData',.080+zeros(size(phi)),...
        'Color',P.gold,'LineWidth',1.5);
    prop(k)=line('Parent',drone,'XData',p(1)+[-.12 .12],...
        'YData',[p(2) p(2)],'ZData',[.086 .086],...
        'Color',P.txt,'LineWidth',3);
end
path=plot3(scene,nan,nan,nan,'--','Color',P.blue,'LineWidth',1.0);
trueRay=plot3(scene,nan,nan,nan,':','Color',P.aqua,'LineWidth',2.2);
estRay=plot3(scene,nan,nan,nan,'-','Color',P.gold,'LineWidth',3.0);
ambigRay=plot3(scene,nan,nan,nan,'--','Color',P.pink,'LineWidth',1.7);
iso=plot3(scene,nan,nan,nan,'-','Color',P.pink,'LineWidth',1.9);
wave=cell(1,3);
for k=1:3,wave{k}=plot3(scene,nan,nan,nan,':',...
    'Color',P.blue*(.20+.16*k),'LineWidth',1.0);end
% Measured vs simulated metrics remain explicitly distinct.
bearing=metric([.625 .765 .103 .071],'BEARING','--',P.gold);
delay=metric([.738 .765 .107 .071],'TDOA','--',P.blue);
quality=metric([.855 .765 .112 .071],'STATUS','--',P.aqua);
% Geometry plot, no proxy for measured distance.
rad=axes('Parent',H,'Units','normalized','Position',[.626 .517 .177 .226]);
style(rad);hold(rad,'on');axis(rad,'equal');axis(rad,[-2 2 -2 2]);
set(rad,'XTick',[],'YTick',[]);grid(rad,'off');
for r=[.5 1.0 1.5],plot(rad,r*cos(phi),r*sin(phi),':','Color',P.grid);end
plot(rad,[-2 2],[0 0],':','Color',P.grid);
plot(rad,[0 0],[-2 2],':','Color',P.grid);
plot(rad,[-.07 .07],[0 0],'s-','Color',P.gold,'MarkerFaceColor',P.gold);
text(rad,.12,1.75,'FRONT','FontSize',8,'Color',P.sub);
text(rad,.12,-1.83,'BACK','FontSize',8,'Color',P.sub);
r1=plot(rad,nan,nan,'-','Color',P.gold,'LineWidth',2.6);
r2=plot(rad,nan,nan,'--','Color',P.pink,'LineWidth',1.5);
rt=plot(rad,nan,nan,'o','MarkerSize',8,'Color',P.aqua,...
    'MarkerFaceColor',P.aqua);
% Status box states what is and is not inferred.
info=uicontrol('Parent',H,'Style','text','Units','normalized',...
    'Position',[.820 .526 .154 .216],'String','',...
    'ForegroundColor',P.txt,'BackgroundColor',P.panel2,'FontSize',9,...
    'HorizontalAlignment','left','Max',2);
header([.620 .463 .35 .027],'03   SYNCHRONIZED WAVEFORMS  /  0.5 s',10,P.txt,'bold');
axW=axes('Parent',H,'Units','normalized','Position',[.636 .329 .331 .127]);
style(axW);hold(axW,'on');
wL=plot(axW,nan,nan,'Color',P.blue,'LineWidth',.95);
wR=plot(axW,nan,nan,'Color',P.gold,'LineWidth',.95);
xlabel(axW,'Time within window (ms)');
header([.619 .298 .180 .022],'04   CROSS-CORRELATION',9,P.txt,'bold');
axC=axes('Parent',H,'Units','normalized','Position',[.638 .180 .148 .103]);
style(axC);hold(axC,'on');
cPlot=plot(axC,nan,nan,'o-','Color',P.aqua,'LineWidth',1.2,'MarkerSize',3);
xlabel(axC,'Lag (samples)');
header([.809 .298 .174 .022],'05   RAW TWO-CHANNEL PSD',9,P.txt,'bold');
axP=axes('Parent',H,'Units','normalized','Position',[.818 .180 .148 .103]);
style(axP);hold(axP,'on');
pL=plot(axP,nan,nan,'Color',P.blue,'LineWidth',1.0);
pR=plot(axP,nan,nan,'Color',P.gold,'LineWidth',1.0);
xlabel(axP,'Frequency (Hz)');
% Feature panel on footer / avoids confusing confidence with classification.
header([.035 .227 .51 .024],'SCENARIO   /   TRUTH ONLY KNOWN IN SIMULATION',10,P.sub,'bold');
labels={'SIMULATED ORBIT / KNOWN SOURCE',...
    'REAL WAV / PHONE DRONE PLAYBACK','REAL WAV / FAN',...
    'REAL WAV / ROOM BACKGROUND','REAL WAV / LEFT',...
    'REAL WAV / CENTER','REAL WAV / RIGHT'};
modeMenu=uicontrol('Parent',H,'Style','popupmenu','String',labels,...
    'Units','normalized','Position',[.038 .183 .545 .038],...
    'FontSize',10,'BackgroundColor',P.panel2,'ForegroundColor',P.txt,...
    'Callback',@changeMode);
play=uicontrol('Parent',H,'Style','pushbutton','String','▶  RUN',...
    'Units','normalized','Position',[.038 .117 .108 .052],...
    'FontWeight','bold','FontSize',11,'BackgroundColor',P.aqua,...
    'ForegroundColor',P.bg,'Callback',@playPause);
makeButton([.154 .117 .110 .052],'STEP +0.5',@stepForward);
makeButton([.272 .117 .069 .052],'RESET',@resetNow);
makeButton([.347 .117 .094 .052],'LTI LAB',@showLTI);
makeButton([.447 .117 .133 .052],'EXPERIMENT LAB',@showLab);
makeButton([.618 .117 .119 .052],'EXPORT IMAGE',@exportImage);
viewBtn=makeButton([.746 .117 .105 .052],'3D DETAIL',@toggleDetail);
makeButton([.860 .117 .108 .052],'REFRESH',@refreshNow);
header([.038 .081 .18 .020],'TIME / SOURCE',8,P.sub,'normal');
timeline=uicontrol('Parent',H,'Style','slider','Units','normalized',...
    'Position',[.038 .045 .328 .026],'Min',.5,'Max',30,'Value',.5,...
    'Callback',@scrub);
clock=header([.375 .042 .095 .029],'0.5 / 30 s',10,P.aqua,'bold');
header([.480 .080 .10 .019],'ORBIT SPEED',8,P.sub,'normal');
speed=uicontrol('Parent',H,'Style','slider','Units','normalized',...
    'Position',[.480 .045 .092 .026],'Min',12,'Max',82,'Value',32,'Callback',@sliderChanged);
header([.622 .081 .13 .020],'SIMULATED SNR (dB)',8,P.sub,'normal');
snr=uicontrol('Parent',H,'Style','slider','Units','normalized',...
    'Position',[.622 .045 .118 .026],'Min',0,'Max',40,'Value',23,'Callback',@sliderChanged);
notice=header([.761 .025 .208 .070],...
    ['MATHEMATICAL ORBIT ≠ REAL FLIGHT' newline ...
    '2 MICS → PROJECTED BEARING ONLY' newline ...
    '3D SHAPE: REFERENCE-BASED MODEL'],8,P.gold,'normal'); %#ok<NASGU>
idx=1;tt=.5;running=false;raw=[];viewState=0;
animTimer=[]; % Event-driven playback; no blocking while-loop in a UI callback.
setappdata(H,'Root',root);
render();
drawnow; % Flush complete scene, waveforms, cross-correlation and PSD now.
    function h=header(pos,str,sz,col,weight)
        h=uicontrol('Parent',H,'Style','text','Units','normalized','Position',pos,...
            'String',str,'BackgroundColor',P.bg,'ForegroundColor',col,...
            'HorizontalAlignment','left','FontSize',sz,'FontWeight',weight);
    end
    function h=metric(pos,name,val,col)
        uicontrol('Parent',H,'Style','text','Units','normalized',...
            'Position',[pos(1) pos(2)+.045 pos(3) .023],...
            'String',name,'ForegroundColor',P.sub,'BackgroundColor',P.panel2,...
            'FontWeight','bold','FontSize',8);
        h=uicontrol('Parent',H,'Style','text','Units','normalized','Position',...
            [pos(1) pos(2) pos(3) .044],'String',val,'BackgroundColor',P.panel2,...
            'ForegroundColor',col,'FontSize',13,'FontWeight','bold');
    end
    function b=makeButton(pos,str,cb)
        b=uicontrol('Parent',H,'Style','pushbutton','Units','normalized',...
            'Position',pos,'String',str,'Callback',cb,'FontSize',9,...
            'BackgroundColor',P.panel2,'ForegroundColor',P.txt);
    end
    function style(ax)
        set(ax,'Color',P.panel,'XColor',P.sub,'YColor',P.sub,...
            'ZColor',P.sub,'GridColor',P.grid,'Box','off','LineWidth',.65,'FontSize',8);
        grid(ax,'on');
    end
    function changeMode(~,~)
        stopAnimation();
        idx=get(modeMenu,'Value');tt=.5;raw=[];
        maxT=30;
        if idx>1
            [raw,fs]=audioread(fullfile(rec,names{idx-1}));
            assert(fs==16000&&size(raw,2)==2,'STEREON:WAV','Expected 16-kHz stereo');
            maxT=size(raw,1)/fs;
        end
        set(timeline,'Min',.5,'Max',maxT,'Value',.5);render();
    end
    function playPause(~,~)
        % Timer callbacks return control to MATLAB Online between frames.
        if running
            stopAnimation();
            return;
        end
        running=true;
        set(play,'String','Ⅱ  PAUSE');
        try
            if isempty(animTimer) || ~isvalid(animTimer)
                animTimer=timer('ExecutionMode','fixedSpacing', ...
                    'Period',0.75,'BusyMode','drop', ...
                    'TimerFcn',@animationTick);
            end
            start(animTimer);
        catch E
            stopAnimation();
            errordlg(E.message,'STEREON playback');
        end
    end
    function animationTick(~,~)
        if ~isgraphics(H) || ~running,return;end
        tt=min(get(timeline,'Max'),tt+.5);
        set(timeline,'Value',tt);
        try
            render();
            drawnow limitrate;
        catch E
            stopAnimation();
            fprintf(2,'STEREON V4 refresh failed: %s\n',E.message);
            errordlg(E.message,'STEREON V4 display');
            return;
        end
        if tt>=get(timeline,'Max'),stopAnimation();end
    end
    function stopAnimation()
        running=false;
        if ~isempty(animTimer) && isvalid(animTimer)
            if strcmp(animTimer.Running,'on')
                stop(animTimer);
            end
        end
        if isgraphics(play),set(play,'String','▶  RUN');end
    end
    function refreshNow(~,~)
        stopAnimation();
        render();
        drawnow;
    end
    function stepForward(~,~)
        stopAnimation();
        tt=min(get(timeline,'Max'),tt+.5);set(timeline,'Value',tt);render();
    end
    function resetNow(~,~)
        stopAnimation();
        tt=.5;set(timeline,'Value',tt);render();
    end
    function scrub(~,~)
        stopAnimation();
        tt=get(timeline,'Value');render();
    end
    function sliderChanged(~,~)
        if ~running,render();end
    end
    function showLTI(~,~)
        stopAnimation();
        try
            stereon_wow_theory_stable(root);
            drawnow;
        catch E
            errordlg(E.message,'LTI LAB');
        end
    end
    function showLab(~,~)
        stopAnimation();
        try
            set(H,'Pointer','watch');drawnow;
            STEREON_ATLAS_EXPERIMENT_LAB(root);
        catch E,errordlg(E.message,'Research LAB');end
        if isgraphics(H),set(H,'Pointer','arrow');end
    end
    function toggleDetail(~,~)
        if viewState==1,viewState=0;else,viewState=1;end
        setCameraView();render();
    end
    function setCameraView()
        if viewState==0
            stereon_cad_v4('pose',cad,'assembled');
            axis(scene,[-2.55 2.55 -2.55 2.55 -.05 2.8]);view(scene,39,25);
            set(viewBtn,'String','3D DETAIL');
        elseif viewState==1
            stereon_cad_v4('pose',cad,'assembled');
            axis(scene,[-1.18 1.18 -1.18 1.18 -.02 1.60]);view(scene,29,18);
            set(viewBtn,'String','FLIGHT VIEW');
        end
        axis(scene,'vis3d');
    end
    function exportImage(~,~)
        stopAnimation();
        drawnow;
        saveDir='/MATLAB Drive/STEREON_V4_RESULTS';
        if ~isfolder(saveDir)
            try
                [made,~]=mkdir(saveDir);
                if ~made,saveDir=tempdir;end
            catch
                saveDir=tempdir;
            end
        end
        pth=fullfile(saveDir,sprintf('STEREON_ATLAS_V4_%s.png',datestr(now,'yyyymmdd_HHMMSS')));
        try
            exportapp(H,pth);
            msgbox(['Saved:' newline pth], 'STEREON Atlas V4');
        catch E
            if strcmp(saveDir,tempdir)
                errordlg(E.message,'Image Export');
            else
                pth=fullfile(tempdir,sprintf('STEREON_ATLAS_V4_%s.png',datestr(now,'yyyymmdd_HHMMSS')));
                try
                    exportapp(H,pth);
                    msgbox(['Drive export was unavailable. Saved temporarily:' newline pth],...
                        'STEREON Atlas V4');
                catch
                    errordlg(E.message,'Image Export');
                end
            end
        end
    end
    function closeNow(~,~)
        stopAnimation();
        if ~isempty(animTimer) && isvalid(animTimer)
            delete(animTimer);
        end
        if isgraphics(H),delete(H);end
    end
    function render()
        if ~isgraphics(H),return;end
        opts=struct('Fs',16000,'OrbitSpeed_deg_s',get(speed,'Value'),...
            'SNR_dB',get(snr,'Value'));
        if idx==1
            R=stereon_wow_engine('simulation',tt,opts);
        else
            opts.Audio=raw;opts.Label=upper(names{idx-1});
            R=stereon_wow_engine('prototype',tt,opts);
        end
        set(clock,'String',sprintf('%.1f / %.0f s',tt,get(timeline,'Max')));
        if isfinite(R.angle_deg)
            set(bearing,'String',sprintf('%+.1f°',R.angle_deg));
            set(delay,'String',sprintf('%+.0f μs',R.tdoa_us));
        else
            set(bearing,'String','NO BEARING');set(delay,'String','--');
        end
        if ~R.isValidDirection,stat='LOW CORR';
        elseif idx==1,stat='SIM TDOA OK';else,stat='TDOA OK';end
        set(quality,'String',stat);
        if idx==1
            angle=deg2rad(R.trueBearing_deg);
            dx=R.knownRange_m*sin(angle);dy=R.knownRange_m*cos(angle);dz=1.57;
            set(drone,'Visible','on','Matrix',makehgtform('translate',[dx dy dz],...
                'zrotate',tt*.75,'scale',[1.33 1.33 1.33]));
            for j=1:4
                p=rotorPos(j,:);q=42*tt+j*pi/4;
                set(prop(j),'XData',p(1)+[-.12 .12]*cos(q),...
                    'YData',p(2)+[-.12 .12]*sin(q));
            end
            set(trueRay,'XData',[0 dx],'YData',[0 dy],'ZData',[1.04 dz]);
            tline=linspace(max(0,tt-14),tt,120);
            al=deg2rad(-72+get(speed,'Value')*tline);
            set(path,'XData',R.knownRange_m*sin(al),...
                'YData',R.knownRange_m*cos(al),'ZData',dz+zeros(size(al)));
            set(rt,'Visible','on','XData',1.7*sin(angle),'YData',1.7*cos(angle));
            for j=1:3
                radius=.15+mod(.8*tt+j*.28,1.7);
                set(wave{j},'XData',dx+radius*cos(phi),...
                    'YData',dy+radius*sin(phi),'ZData',dz+zeros(size(phi)));
            end
        else
            set(drone,'Visible','off');
            set(trueRay,'XData',nan,'YData',nan,'ZData',nan);
            set(path,'XData',nan,'YData',nan,'ZData',nan);
            set(rt,'Visible','off');
            for j=1:3,set(wave{j},'XData',nan,'YData',nan,'ZData',nan);end
        end
        % The product close-up is not a location measurement; no drone shown.
        if viewState~=0
            set(drone,'Visible','off');
            set(path,'Visible','off');set(trueRay,'Visible','off');
            for j=1:3,set(wave{j},'Visible','off');end
        else
            if idx==1,set(drone,'Visible','on');end
            set(path,'Visible','on');set(trueRay,'Visible','on');
            for j=1:3,set(wave{j},'Visible','on');end
        end
        if R.isValidDirection && isfinite(R.angle_deg)
            a1=deg2rad(R.angle_deg);a2=pi-a1;
            X1=1.7*sin(a1);Y1=1.7*cos(a1);
            X2=1.7*sin(a2);Y2=1.7*cos(a2);
            set(r1,'XData',[0 X1],'YData',[0 Y1]);
            set(r2,'XData',[0 X2],'YData',[0 Y2]);
            set(estRay,'XData',[0 X1],'YData',[0 Y1],'ZData',[1.01 1.1]);
            set(ambigRay,'XData',[0 X2],'YData',[0 Y2],'ZData',[1.01 1.1]);
            % Iso-delay hyperbola: physically possible points on microphone plane.
            % It is an illustrative 2D slice, NOT a measured 3D position.
            taudist=R.tdoa_us*1e-6*343;aa=.07;
            if abs(taudist)<1e-6
                hy=linspace(-2.4,2.4,130);hx=zeros(size(hy));
            else
                ah=min(aa*.999,abs(taudist)/2);
                bh=sqrt(max(aa^2-ah^2,1e-10));
                hy=linspace(-2.4,2.4,130);
                hx=sign(taudist)*ah*sqrt(1+(hy/bh).^2);
                hx(abs(hx)>2.5)=nan;
            end
            set(iso,'XData',hx,'YData',hy,'ZData',1.008+zeros(size(hy)));
        else
            set(r1,'XData',nan,'YData',nan);set(r2,'XData',nan,'YData',nan);
            set(estRay,'XData',nan,'YData',nan,'ZData',nan);
            set(ambigRay,'XData',nan,'YData',nan,'ZData',nan);
            set(iso,'XData',nan,'YData',nan,'ZData',nan);
        end
        if viewState~=0
            set(estRay,'Visible','off');set(ambigRay,'Visible','off');
            set(iso,'Visible','off');
        else
            set(estRay,'Visible','on');set(ambigRay,'Visible','on');
            set(iso,'Visible','on');
        end
        if idx==1
            srcType='SIMULATION  /  KNOWN SOURCE';
            geometry=sprintf('Known azimuth: %+.1f deg',R.trueBearing_deg);
            projected=sprintf('Projected truth: %+.1f deg', ...
                asind(max(-1,min(1,sind(R.trueBearing_deg)))));
        else
            srcType='REAL WAV  /  ESP32-S3 INMP441';
            geometry='True 3D source: UNKNOWN';
            projected='Range / elevation: UNKNOWN';
        end
        if R.isValidDirection,direction='TDOA direction: VALID';
        else,direction='TDOA direction: LOW CONFIDENCE';end
        if R.bandGate,pilot='PILOT PSD gate: ABOVE';
        else,pilot='PILOT PSD gate: BELOW';end
        stats={srcType;geometry;projected;...
            sprintf('Corr peak  %.2f / .35',R.peakCorr);...
            sprintf('High band  %.1f%% / 15%%',R.highBand_pct);...
            direction;pilot;'Gold: FRONT solution';...
            'Pink: REAR mirror';...
            'Pilot PSD ≠ drone identity'};
        set(info,'String',stats);
        x=(0:size(R.raw,1)-1)/R.Fs*1000;j=1:12:numel(x);
        set(wL,'XData',x(j),'YData',R.raw(j,1));
        set(wR,'XData',x(j),'YData',R.raw(j,2));
        pk=max(.009,1.12*max(abs(R.raw(:))));
        xlim(axW,[0 500]);ylim(axW,[-pk pk]);
        set(cPlot,'XData',R.xcLags,'YData',R.xcVals);
        xlim(axC,[-7 7]);ylim(axC,[-.75 1]);
        set(pL,'XData',R.frequency_Hz,'YData',R.psd_dBHz(:,1));
        set(pR,'XData',R.frequency_Hz,'YData',R.psd_dBHz(:,2));
        xlim(axP,[100 6000]);ylim(axP,[-145 -30]);
        set(axW,'Color',P.panel);set(axC,'Color',P.panel);set(axP,'Color',P.panel);
    end
end

function cube(parent,p,d,col)
x=d(1)/2;y=d(2)/2;z=d(3)/2;
v=[-x -y -z;x -y -z;x y -z;-x y -z;...
   -x -y z;x -y z;x y z;-x y z]+p;
f=[1 2 3 4;5 6 7 8;1 2 6 5;2 3 7 6;3 4 8 7;4 1 5 8];
patch('Parent',parent,'Vertices',v,'Faces',f,'FaceColor',col,...
    'EdgeColor',[.14 .32 .40],'LineWidth',.6);
end
