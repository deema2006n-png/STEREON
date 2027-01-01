function F = RUN_STEREON_PRODUCT_VIEWER()
% RUN_STEREON_PRODUCT_VIEWER  Standalone native-MATLAB 3D engineering viewer.
% Reference-inspired geometry from STEREON CAD sketches, not manufacturing CAD.
% It neither loads nor changes the STEREON sound-processing scripts, WAVs or Simulink.
% Two mic apertures are spaced 14 cm in the model; all other dimensions illustrative.
% Needs only base MATLAB and stereon_cad_v4.m + STEREON_TFT_V4.png beside it.
assert(exist('stereon_cad_v4','file') ~= 0, 'STEREON:MissingCAD', ...
    'Keep stereon_cad_v4.m alongside RUN_STEREON_PRODUCT_VIEWER.m.');

P.bg=[.019 .029 .041];
P.panel=[.053 .071 .081];
P.txt=[.94 .96 .91];
P.muted=[.63 .71 .70];
P.cyan=[.30 .90 .77];
P.blue=[.29 .69 1];
P.gold=[1 .73 .37];
P.olive=[.49 .59 .34];

F=figure('Name','STEREON | 3D PRODUCT EXPLORER', 'NumberTitle','off', ...
    'Color',P.bg,'MenuBar','none','ToolBar','none', ...
    'Position',[55 45 1560 930]);
set(F,'Renderer','opengl');

makeText([.030 .935 .72 .050],'STEREON   /   ENGINEERING PRODUCT EXPLORER',24,P.txt,true);
makeText([.031 .904 .74 .026], ...
    'INTERACTIVE MATLAB 3D  •  DEVICE DETAILS  •  MICROPHONE GEOMETRY',10,P.muted,false);
makeText([.763 .951 .21 .030], 'ACOUSTIC MONITOR  /  ECE270',11,P.cyan,true);
makeText([.765 .919 .23 .022], 'REFERENCE-BASED 3D  |  14 cm MIC BASELINE',9,P.muted,false);

ax=axes('Parent',F,'Units','normalized','Position',[.020 .153 .714 .734], ...
    'Color',P.bg,'XColor',P.muted,'YColor',P.muted,'ZColor',P.muted, ...
    'FontSize',9,'LineWidth',.65,'Box','off');
hold(ax,'on');
set(ax,'DataAspectRatio',[1 1 1]);
view(ax,35,23);
try,camproj(ax,'perspective');catch,end
axis(ax,'vis3d');
try
    light('Parent',ax,'Position',[2 -3 4], 'Style','local', 'Color',[1 .97 .88]);
    light('Parent',ax,'Position',[-3 2 2], 'Style','local', 'Color',[.52 .68 .66]);
catch
end
set(ax,'XGrid','off','YGrid','off','ZGrid','off','Clipping','off');
xlabel(ax,'X  /  conceptual m','Color',P.muted);
ylabel(ax,'Y  /  conceptual m','Color',P.muted);
zlabel(ax,'Z  /  conceptual m','Color',P.muted);

cad=stereon_cad_v4('create',ax,P);
% Floor geometry gives visual scale without implying measured outer dimensions.
phi=linspace(0,2*pi,180);
for r=[.45 .85 1.18]
    plot3(ax,r*cos(phi),r*sin(phi),-.016+zeros(size(phi)), ':', ...
        'Color',[.15 .30 .27],'LineWidth',1.05);
end
plot3(ax,[-1.2 1.2],[0 0],[-.016 -.016],'-','Color',[.11 .19 .20]);
plot3(ax,[0 0],[-1.2 1.2],[-.016 -.016],'-','Color',[.11 .19 .20]);

makePanel([.750 .155 .231 .726]);
makeText([.766 .830 .199 .041],'DEVICE INSPECTION',14,P.txt,true);
makeText([.767 .791 .193 .032],'STATUS / 3D VIEW',11,P.cyan,true);
makeText([.765 .730 .201 .057], ...
    sprintf('TFT DISPLAY  /  front face\nESP32-S3 enclosure (conceptual)'),10,P.txt,false);
makeText([.765 .658 .202 .056], ...
    sprintf('TWO INMP441 MICROPHONES\n14 cm aperture-to-aperture'),10,P.txt,false);
makeText([.765 .589 .201 .056], ...
    sprintf('ACCESS / STATUS SIDE PANEL\nIllustrative external ports'),10,P.txt,false);
makeText([.765 .520 .201 .054], ...
    sprintf('TOP SENSOR MOUNT\nNo active servo tracking claimed'),10,P.txt,false);
makeText([.765 .452 .203 .057], ...
    sprintf('COLUMN + TRIPOD\nThree-foot mechanical stand'),10,P.txt,false);
makeText([.765 .341 .195 .078], ...
    sprintf('Orange labels: component reference\nLive WAV inference: use ATLAS V4\nDimensions other than mic spacing\nare NOT measured CAD dimensions.'),9,P.muted,false);
makeText([.765 .253 .196 .055],'VIEW ANGLE',10,P.txt,true);
angleText=makeText([.765 .220 .205 .034],'AZ 35 deg  /  EL 23 deg',10,P.cyan,false);

% Dedicated 3D interaction: fixed assembled view; no disassembly controls.
button([.031 .073 .110 .050],'FRONT',@frontView,P.panel,P.txt);
button([.153 .073 .133 .050],'ISOMETRIC',@isoView,P.panel,P.txt);
button([.297 .073 .096 .050],'LEFT',@rotateLeft,P.panel,P.txt);
button([.404 .073 .096 .050],'RIGHT',@rotateRight,P.panel,P.txt);
button([.511 .073 .108 .050],'ZOOM +',@zoomIn,P.panel,P.txt);
button([.630 .073 .099 .050],'ZOOM -',@zoomOut,P.panel,P.txt);
button([.759 .073 .210 .050],'EXPORT 3D IMAGE',@exportImage,P.gold,P.bg);
makeText([.037 .023 .70 .028], ...
    'Drag the 3D model to rotate, or use FRONT / ISOMETRIC / LEFT / RIGHT / ZOOM.',9,P.muted,false);

% Use direct controls to avoid fragile camera-property callbacks on MATLAB Online.
try
    rot = rotate3d(F); set(rot,'Enable','on');
catch
end
labels=gobjects(0);
az=35;el=23;
viewScale=1;
updateScene();

    function out=makeText(pos,str,sz,color,isBold)
        if isBold, wt='bold'; else, wt='normal'; end
        out=uicontrol('Parent',F,'Style','text','Units','normalized', ...
            'Position',pos,'String',str,'ForegroundColor',color, ...
            'BackgroundColor',P.bg,'FontSize',sz,'FontWeight',wt, ...
            'HorizontalAlignment','left');
    end
    function makePanel(pos)
        uicontrol('Parent',F,'Style','text','Units','normalized', ...
            'Position',pos,'String','', 'BackgroundColor',P.panel);
    end
    function h=button(pos,str,fn,bg,fg)
        h=uicontrol('Parent',F,'Style','pushbutton','Units','normalized', ...
            'Position',pos,'String',str,'FontSize',10,'FontWeight','bold', ...
            'ForegroundColor',fg,'BackgroundColor',bg,'Callback',fn);
    end
    function deleteLabels()
        for ii=1:numel(labels)
            if isgraphics(labels(ii)), delete(labels(ii));end
        end
        labels=gobjects(0);
    end
    function addPartLabel(x,y,z,str,col)
        h=text(ax,x,y,z,str,'Color',col,'FontSize',9, ...
            'FontWeight','bold','Interpreter','none', ...
            'BackgroundColor',P.bg,'Margin',2,'Clipping','off');
        labels(end+1)=h;
    end
    function updateScene()
        if ~isgraphics(F),return;end
        % The device stays assembled in all views.
        stereon_cad_v4('pose',cad,'assembled');
        lim=[-1.10 1.10 -1.12 1.08 -.06 1.25];
        cx=(lim(1)+lim(2))/2;cy=(lim(3)+lim(4))/2;cz=(lim(5)+lim(6))/2;
        lim(1:2)=cx+(lim(1:2)-cx)*viewScale;
        lim(3:4)=cy+(lim(3:4)-cy)*viewScale;
        lim(5:6)=cz+(lim(5:6)-cz)*viewScale;
        axis(ax,lim);axis(ax,'vis3d');
        view(ax,az,el);
        set(angleText,'String',sprintf('AZ %+.0f deg  /  EL %+.0f deg',az,el));
        deleteLabels();
        addPartLabel(-.54,-.51,.59,'TFT / FRONT',P.gold);
        addPartLabel(.16,.32,.99,'2 x INMP441 / 14 cm',P.gold);
        addPartLabel(.48,.32,.46,'SIDE PANEL',P.gold);
        drawnow limitrate;
    end
    function frontView(~,~)
        az=0;el=12;updateScene();
    end
    function isoView(~,~)
        az=35;el=23;updateScene();
    end
    function rotateLeft(~,~)
        az=mod(az-30+180,360)-180;updateScene();
    end
    function rotateRight(~,~)
        az=mod(az+30+180,360)-180;updateScene();
    end
    function zoomIn(~,~)
        viewScale=max(.70,viewScale*.84);updateScene();
    end
    function zoomOut(~,~)
        viewScale=min(2,viewScale*1.19);updateScene();
    end
    function exportImage(~,~)
        folder='/MATLAB Drive/STEREON_PRODUCT_VIEWER_RESULTS';
        if ~isfolder(folder)
            try,mkdir(folder);catch,folder=tempdir;end
        end
        outfile=fullfile(folder,['STEREON_PRODUCT_' datestr(now,'yyyymmdd_HHMMSS') '.png']);
        try
            exportapp(F,outfile);
        catch E
            try
                outfile=fullfile(tempdir,['STEREON_PRODUCT_' datestr(now,'yyyymmdd_HHMMSS') '.png']);
                exportapp(F,outfile);
            catch
                errordlg(E.message,'Export Error');return;
            end
        end
        msgbox(['STEREON image saved:' newline outfile],'STEREON Product Viewer');
    end
end
