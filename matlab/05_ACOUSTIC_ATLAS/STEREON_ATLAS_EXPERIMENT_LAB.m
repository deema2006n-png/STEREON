function out=STEREON_ATLAS_EXPERIMENT_LAB(root)
%STEREON_ATLAS_EXPERIMENT_LAB ECE270 controlled studies with six original WAV files.
% Produces six explanatory figures, 4 reproducible tables, and NO classifier accuracy claims.
if nargin<1||isempty(root),root=stereon_wow_locate_root();end
[trials,pilot,summary,orbit]=atlas_research_engine(root,true);
out=struct('trials',trials,'pilot',pilot,'summary',summary,'orbit',orbit);
outDir=fullfile(tempdir,'STEREON_ATLAS_V3_RESEARCH');
if ~isfolder(outDir),mkdir(outDir);end
writetable(trials,fullfile(outDir,'01_SYNTHETIC_SNR_TRIALS.csv'));
writetable(summary,fullfile(outDir,'02_SYNTHETIC_SNR_SUMMARY.csv'));
writetable(orbit,fullfile(outDir,'03_ORBIT_PROJECTED_BEARING.csv'));
writetable(pilot,fullfile(outDir,'04_REAL_WAV_05SEC_PILOT_EVIDENCE.csv'));
% Fixed palette; all plotted axes retain dark background on MATLAB Online.
P.bg=[.018 .028 .052];P.panel=[.055 .078 .113];P.grid=[.21 .28 .37];
P.txt=[.94 .96 1];P.sub=[.60 .73 .82];
P.aqua=[.21 .94 .81];P.blue=[.32 .67 1];P.gold=[1 .73 .37];P.pink=[1 .35 .49];
F=figure('Name','STEREON  /  SCIENTIFIC EXPERIMENT LAB V3',...
    'Color',P.bg,'NumberTitle','off','Position',[65 45 1580 980]);
lab([.035 .946 .89 .04],'STEREON   /   SCIENTIFIC EXPERIMENT LAB',23,P.txt,'bold');
lab([.035 .915 .91 .025],'ECE270  |  SIMULATED SIGNAL-TO-NOISE STUDY   +   RECORDED INMP441 EVIDENCE',10,P.sub,'normal');
lab([.035 .864 .90 .033],['PHYSICS LAB: TWO MICROPHONES  /  14 cm  /  16 kHz  /  343 m/s' ...
    '        •        7 AZIMUTHS × 6 SNR LEVELS × 4 NOISE TRIALS = 168 SIMULATED TRIALS'],10,P.aqua,'bold');
rows=2;cols=3;
xpos=[.060 .382 .704];ypos=[.540 .208];width=.266;height=.256;
axs=gobjects(6,1);
for r=1:rows
    for col=1:cols
        k=(r-1)*cols+col;
        axs(k)=axes('Parent',F,'Units','normalized','Position',[xpos(col) ypos(r) width height]);
        hold(axs(k),'on');paint(axs(k));
    end
end
% 01: TRUE projected bearing (not true 360° position) vs estimate.
ax=axs(1);
plot(ax,orbit.Time_s,orbit.FarFieldProjected_deg,'Color',P.gold,'LineWidth',2);
plot(ax,orbit.Time_s,orbit.EstimatedProjected_deg,'o-',...
    'Color',P.aqua,'MarkerSize',3,'LineWidth',1);
xlim(ax,[0 30]);ylim(ax,[-95 95]);
title(ax,'01  ORBIT: PROJECTED TRUTH vs TDOA','Color',P.txt,'FontSize',10);
xlabel(ax,'Simulation time (s)');ylabel(ax,'Projected bearing (deg)');
legend(ax,{'Geometric far-field projection','xcorr estimated (valid)'},...
    'TextColor',P.txt,'Color',P.panel,'EdgeColor',P.grid,'Location','southoutside','FontSize',7);
% 02: Geometry means truth azimuth differs from unique projected bearing.
ax=axs(2);
plot(ax,orbit.Time_s,orbit.TrueAzimuth_deg,'Color',P.blue,'LineWidth',1.3);
plot(ax,orbit.Time_s,orbit.FarFieldProjected_deg,'Color',P.gold,'LineWidth',1.8);
xlim(ax,[0 30]);ylim(ax,[-190 190]);
title(ax,'02  FRONT / BACK: INVERSE AMBIGUITY','Color',P.txt,'FontSize',10);
xlabel(ax,'Simulation time (s)');ylabel(ax,'Degrees');
legend(ax,{'Known simulated azimuth','Two-mic projected bearing'},...
    'TextColor',P.txt,'Color',P.panel,'EdgeColor',P.grid,'Location','southoutside','FontSize',7);
% 03: median angular error of two estimators on the same controlled clips.
ax=axs(3);
plot(ax,summary.SNR_dB,summary.Xcorr_MedianError_deg,'o-','Color',P.aqua,'LineWidth',1.8);
plot(ax,summary.SNR_dB,summary.GCCPHAT_MedianError_deg,'s--','Color',P.gold,'LineWidth',1.8);
title(ax,'03  NOISE ROBUSTNESS / SIMULATED ONLY','Color',P.txt,'FontSize',10);
xlabel(ax,'Input SNR (dB)');ylabel(ax,'Median abs projected error (deg)');
legend(ax,{'Normalized xcorr (valid only)','GCC-PHAT (ungated)'},...
    'TextColor',P.txt,'Color',P.panel,'EdgeColor',P.grid,'Location','northeast','FontSize',7);
xlim(ax,[-2 42]);
% 04: coverage separates small error from rejection/low confidence.
ax=axs(4);
bar(ax,summary.SNR_dB,summary.Xcorr_Valid_pct,.68,'FaceColor',P.blue,'EdgeColor','none');
title(ax,'04  VALID TDOA COVERAGE / NOT DETECTION','Color',P.txt,'FontSize',10);
xlabel(ax,'Simulated SNR (dB)');ylabel(ax,'Accepted windows (%)');ylim(ax,[0 105]);xlim(ax,[-5 45]);
% 05: real clips show frequency feature over time (raw channels).
ax=axs(5); t=(.5:.5:10)';
COLS=[P.aqua;P.gold;P.blue];names={'Phone playback','Fan','Room background'};
for j=1:3
    ix=(j-1)*20+(1:20);
    plot(ax,t,pilot.HighBand_pct(ix),'o-','Color',COLS(j,:),...
        'MarkerSize',2,'LineWidth',1.25);
end
plot(ax,[0 10],[15 15],'--','Color',P.pink,'LineWidth',1.3);
title(ax,'05  PROTOTYPE WAV: RAW PSD FEATURE','Color',P.txt,'FontSize',10);
xlabel(ax,'Window end (s)');ylabel(ax,'3500–6000 / 100–6000 Hz (%)');
xlim(ax,[0 10]);ylim(ax,[0 max(45,max(pilot.HighBand_pct)+5)]);
legend(ax,[names,{'Pilot 15% only'}],'TextColor',P.txt,'Color',P.panel,...
    'EdgeColor',P.grid,'Location','northwest','FontSize',7);
% 06: no confusion between persistent hypothesis and drone identity.
ax=axs(6);
flag=reshape(double(pilot.Persistent),20,3)';
imagesc(ax,[.25 9.75],[1 3],flag);
set(ax,'YDir','normal','YTick',1:3,'YTickLabel',{'Phone playback','Fan','Room'},...
    'XColor',P.sub,'YColor',P.sub);
colormap(ax,[P.panel;P.aqua]);caxis(ax,[0 1]);
title(ax,'06  3-FRAME PERSISTENCE / PILOT ONLY','Color',P.txt,'FontSize',10);
xlabel(ax,'Window end (s)');ylabel(ax,'Recorded class label');
% Actual counts in pilot; no claims that this is drone classification accuracy.
nD=sum(pilot.Persistent(1:20));nF=sum(pilot.Persistent(21:40));nB=sum(pilot.Persistent(41:60));
lab([.060 .103 .90 .048],sprintf(['REAL WAV WINDOW COUNTS: PHONE DRONE %d/20   |   FAN %d/20   |   ROOM %d/20' ...
    '     •     4500 Hz NON-DRONE TONE ALSO TRIGGERS PILOT DETECTOR'],nD,nF,nB),9,P.gold,'bold');
lab([.060 .060 .82 .050],['INTEGRITY: SNR results use a mathematical source with added noise. ' ...
    'Real phone playback is NOT airborne flight. ' newline ...
    'Two microphones cannot uniquely recover 360° position, elevation, or range. No measured classifier accuracy.'],9,P.sub,'normal');
button=uicontrol('Parent',F,'Style','pushbutton','Units','normalized',...
    'Position',[.864 .060 .109 .049],'String','EXPORT LAB',...
    'BackgroundColor',P.aqua,'ForegroundColor',P.bg,'FontWeight','bold',...
    'Callback',@doExport);
out.figure=F;out.resultFolder=outDir;
fprintf('STEREON RESEARCH LAB: %d SIMULATED NOISE TRIALS + 60 REAL WAV WINDOWS.\n',height(trials));
fprintf('CSV evidence: %s\n',outDir);
    function h=lab(pos,str,sz,color,weight)
        h=uicontrol('Parent',F,'Style','text','Units','normalized','Position',pos,...
            'String',str,'ForegroundColor',color,'BackgroundColor',P.bg,...
            'HorizontalAlignment','left','FontWeight',weight,'FontSize',sz);
    end
    function paint(ax)
        set(ax,'Color',P.panel,'XColor',P.sub,'YColor',P.sub,...
            'GridColor',P.grid,'FontSize',8,'Box','off','LineWidth',.7);
        grid(ax,'on');
    end
    function doExport(~,~)
        path=fullfile(outDir,'05_RESEARCH_LAB_OVERVIEW.png');
        try
            exportapp(F,path);
            msgbox(['Saved full scientific figure: ' path],'STEREON Lab');
        catch E,errordlg(E.message,'Export failed');end
    end
end
