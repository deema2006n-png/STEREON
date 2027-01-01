function M = stereon_cad_v4(command,varargin)
% STEREON CAD-STYLED MODEL (visual approximation from provided reference images).
% Drawn natively with MATLAB patch/surf/line, NO third-party assets or 3D toolbox.
% Only microphone spacing of 0.14 m is measured. Other visible proportions are illustrative.
% Usage: M=stereon_cad_v4('create',axesHandle,palette);
%        stereon_cad_v4('pose',M,'assembled'|'exploded');
command=lower(char(command));
switch command
    case 'create'
        ax=varargin{1}; P=varargin{2};
        M.world=hgtransform('Parent',ax,'Matrix',makehgtform('scale',[1 1 .57]));
        M.body=hgtransform('Parent',M.world);
        M.face=hgtransform('Parent',M.world);
        M.side=hgtransform('Parent',M.world);
        M.top=hgtransform('Parent',M.world);
        M.column=hgtransform('Parent',M.world);
        M.base=hgtransform('Parent',M.world);
        M.mics=hgtransform('Parent',M.world);
        olive=[.32 .39 .22]; oliveLight=[.43 .51 .30]; oliveDark=[.18 .25 .14];
        charcoal=[.045 .060 .067]; black=[.018 .026 .036];
        metal=[.38 .43 .39]; brass=[.70 .59 .31];
        % Three-piece ribbed foot/tripod, built from independent MATLAB polygons.
        tubeZ(M.base,[0 0 .075],.145,.15,oliveDark,28);
        tubeZ(M.base,[0 0 .14],.116,.12,oliveLight,30);
        for a=(30:120:270)
            th=deg2rad(a);d=[cos(th) sin(th)];
            beam(M.base,[.36*d .068],[.72 .130 .080],th,olive,oliveLight);
            tubeZ(M.base,[.76*d .050],.135,.085,oliveLight,24);
            tubeZ(M.base,[.76*d .095],.118,.010,oliveDark,24);
            for j=1:8
                u=.18+.063*j;
                q=u*d; perp=[-d(2) d(1)];
                line('Parent',M.base,'XData',q(1)+.042*[-perp(1) perp(1)],...
                    'YData',q(2)+.042*[-perp(2) perp(2)],'ZData',[.112 .112],...
                    'Color',oliveDark,'LineWidth',1.5);
            end
        end
        % Central knurled telescope column and fastening rings.
        tubeZ(M.column,[0 0 .238],.103,.070,brass,32);
        tubeZ(M.column,[0 0 .32],.070,.42,oliveDark,32);
        for r=0:19
            a=2*pi*r/20;
            xx=.074*cos(a); yy=.074*sin(a);
            line('Parent',M.column,'XData',[xx xx],'YData',[yy yy],...
                'ZData',[.35 .72],'Color',oliveLight,'LineWidth',1.0);
        end
        for z=.35:.055:.72
            circleZ(M.column,[0 0 z],.074,oliveLight,.60);
        end
        tubeZ(M.column,[0 0 .738],.099,.04,metal,30);
        tubeZ(M.column,[0 0 .782],.154,.080,oliveDark,30);
        tubeZ(M.column,[0 0 .827],.173,.035,oliveLight,30);
        % Main housing with lid seam and corner protectors.
        solid(M.body,[0 0 1.060],[.93 .62 .44],olive);
        solid(M.body,[0 0 1.289],[.96 .65 .042],oliveLight);
        solid(M.body,[0 0 .829],[.96 .65 .036],oliveDark);
        for x=[-.462 .462]
            solid(M.body,[x -.29 1.066],[.036 .045 .43],charcoal);
        end
        for y=[-.304 .304],for x=[-.427 .427]
            boltZ(M.body,[x y 1.316],.012,metal);
        end,end
        % Air vents and small top retention clips.
        for x=[-.30 .30]
            solid(M.body,[x .028 1.332],[.16 .065 .034],charcoal);
            solid(M.body,[x .028 1.356],[.105 .038 .012],metal);
        end
        for x=[-.22 -.15 .18 .25]
            line('Parent',M.body,'XData',[x x+.035],'YData',[.310 .310],...
                'ZData',[1.195 1.195],'Color',oliveDark,'LineWidth',2.2);
        end
        % Display module: front = negative Y. Built as actual textured surface.
        solid(M.face,[-.095 -.336 1.090],[.625 .063 .350],charcoal);
        solid(M.face,[-.095 -.373 1.090],[.570 .010 .302],black);
        X=[-.356 .166;-.356 .166];
        Y=-.381*ones(2);
        Z=[1.221 1.221;.958 .958];
        imgPath=fullfile(fileparts(mfilename('fullpath')),'STEREON_TFT_V4.png');
        if isfile(imgPath)
            img=imread(imgPath);
            surface('Parent',M.face,'XData',X,'YData',Y,'ZData',Z,...
                'CData',img,'FaceColor','texturemap','EdgeColor','none',...
                'FaceLighting','none');
        else
            rectangleScreen(M.face,[-.095 -.386 1.090],[.51 .26],P);
        end
        for x=[-.373 .181],for z=[.925 1.250]
            sphereBolt(M.face,[x -.381 z],.011,metal);
        end,end
        % Small grille (functional buzzer status is deliberately NOT claimed).
        for i=0:2
            for j=0:2
                sphereBolt(M.face,[.296+(.018*i) -.329 1.000+.020*j],.006,charcoal);
            end
        end
        % Rear and side access panel, two hardware-looking ports + two indicator buttons.
        solid(M.side,[.500 .03 1.060],[.050 .49 .38],oliveLight);
        solid(M.side,[.530 -.12 1.060],[.025 .073 .405],charcoal);
        for z=[1.015 1.172]
            tubeX(M.side,[.533 .165 z],.051,.015,charcoal,24);
            tubeX(M.side,[.552 .165 z],.033,.014,metal,24);
            tubeX(M.side,[.566 .165 z],.020,.010,black,24);
        end
        tubeX(M.side,[.537 -.137 .969],.030,.020,[.75 .18 .12],22);
        tubeX(M.side,[.537 -.137 1.077],.024,.016,[.14 .69 .53],22);
        % Microphone mount: two distinct acoustic points precisely 14 cm apart.
        % Not animated as a servo: project's physical servo was cancelled.
        tubeZ(M.top,[0 0 1.347],.084,.066,charcoal,32);
        tubeZ(M.top,[0 0 1.406],.058,.055,metal,28);
        tubeZ(M.top,[0 0 1.498],.033,.172,oliveDark,24);
        tubeZ(M.top,[0 0 1.602],.049,.038,brass,24);
        solid(M.top,[0 -.005 1.665],[.205 .090 .061],oliveLight);
        for x=[-.070 .070]
            solid(M.mics,[x -.002 1.701],[.070 .088 .038],charcoal);
            tubeZ(M.mics,[x -.005 1.723],.012,.016,brass,16);
            circleZ(M.mics,[x -.005 1.733],.011,brass,1.0);
        end
        % Two visual wave-emitter indicators show physical mic positions only.
        line('Parent',M.mics,'XData',[-.07 .07],'YData',[-.005 -.005],...
            'ZData',[1.769 1.769],'Color',P.gold,'LineWidth',1.6);
        stereon_cad_v4('pose',M,'assembled');
    case 'pose'
        M=varargin{1}; mode=lower(char(varargin{2}));
        names={'body','face','side','top','column','base','mics'};
        for k=1:numel(names),set(M.(names{k}),'Matrix',eye(4));end
        if strcmp(mode,'exploded')
            set(M.body,'Matrix',makehgtform('translate',[0 .08 .27]));
            set(M.face,'Matrix',makehgtform('translate',[-.13 -.50 .27]));
            set(M.side,'Matrix',makehgtform('translate',[.41 .04 .27]));
            set(M.top,'Matrix',makehgtform('translate',[0 0 .73]));
            set(M.mics,'Matrix',makehgtform('translate',[0 0 .73]));
            set(M.column,'Matrix',makehgtform('translate',[0 0 -.06]));
        end
    otherwise
        error('STEREON:CADMode','Unknown command: %s',command);
end
end

function solid(parent,c,d,col)
x=d(1)/2;y=d(2)/2;z=d(3)/2;
v=[-x -y -z;x -y -z;x y -z;-x y -z;...
   -x -y z;x -y z;x y z;-x y z]+c;
f=[1 2 3 4;5 6 7 8;1 2 6 5;2 3 7 6;3 4 8 7;4 1 5 8];
patch('Parent',parent,'Vertices',v,'Faces',f,'FaceColor',col,...
    'EdgeColor',max(0,col*.38),'LineWidth',.58,'FaceLighting','gouraud');
end
function beam(parent,c,d,ang,col,cap)
q=[-.5*d(1) -.5*d(2);.5*d(1) -.5*d(2);...
   .5*d(1) .5*d(2);-.5*d(1) .5*d(2)];
R=[cos(ang) -sin(ang);sin(ang) cos(ang)];q=q*R.';
vertices=[q c(3)-d(3)/2*ones(4,1);q c(3)+d(3)/2*ones(4,1)];
vertices(:,1)=vertices(:,1)+c(1);vertices(:,2)=vertices(:,2)+c(2);
faces=[1 2 3 4;5 6 7 8;1 2 6 5;2 3 7 6;3 4 8 7;4 1 5 8];
patch('Parent',parent,'Vertices',vertices,'Faces',faces,'FaceColor',col,...
    'EdgeColor',cap*.4,'LineWidth',.5);
end
function tubeZ(parent,c,r,h,col,n)
ang=linspace(0,2*pi,n+1);
x=c(1)+r*cos(ang);y=c(2)+r*sin(ang);
X=repmat(x,2,1);Y=repmat(y,2,1);Z=[c(3)*ones(1,n+1);(c(3)+h)*ones(1,n+1)];
surf('Parent',parent,'XData',X,'YData',Y,'ZData',Z,...
    'FaceColor',col,'EdgeColor','none','FaceLighting','gouraud');
patch('Parent',parent,'XData',x,'YData',y,'ZData',Z(2,:),...
    'FaceColor',min(1,col*1.16),'EdgeColor','none');
end
function tubeX(parent,c,r,h,col,n)
a=linspace(0,2*pi,n+1);
X=[c(1)*ones(1,n+1);(c(1)+h)*ones(1,n+1)];
Y=repmat(c(2)+r*cos(a),2,1);
Z=repmat(c(3)+r*sin(a),2,1);
surf('Parent',parent,'XData',X,'YData',Y,'ZData',Z,...
    'FaceColor',col,'EdgeColor','none','FaceLighting','gouraud');
patch('Parent',parent,'XData',X(2,:),'YData',Y(2,:),...
    'ZData',Z(2,:),'FaceColor',col,'EdgeColor','none');
end
function circleZ(parent,c,r,col,alpha)
a=linspace(0,2*pi,49);
line('Parent',parent,'XData',c(1)+r*cos(a),...
    'YData',c(2)+r*sin(a),'ZData',c(3)*ones(size(a)),...
    'Color',col,'LineWidth',max(.5,alpha));
end
function boltZ(parent,c,r,col)
a=linspace(0,2*pi,16);
patch('Parent',parent,'XData',c(1)+r*cos(a),...
    'YData',c(2)+r*sin(a),'ZData',c(3)*ones(size(a)),...
    'FaceColor',col,'EdgeColor',col*.4);
end
function sphereBolt(parent,c,r,col)
[X,Y,Z]=sphere(8);
surf('Parent',parent,'XData',c(1)+r*X,'YData',c(2)+r*Y,...
    'ZData',c(3)+r*Z,'FaceColor',col,'EdgeColor','none');
end
function rectangleScreen(parent,c,d,P)
x=[c(1)-d(1)/2,c(1)+d(1)/2];z=[c(3)-d(2)/2,c(3)+d(2)/2];
patch('Parent',parent,'XData',[x(1) x(2) x(2) x(1)],...
    'YData',c(2)*ones(1,4),'ZData',[z(1) z(1) z(2) z(2)],...
    'FaceColor',P.panel,'EdgeColor',P.blue*.7);
end
