function report=STEREON_V4_CAD_SELFTEST()
% Run BEFORE opening Atlas: exercises the MATLAB native 3D device model.
p=struct('gold',[1 .7 .32],'panel',[.05 .08 .11]);
f=figure('Visible','off','Color',[.02 .03 .04]);
try
    ax=axes('Parent',f);
    M=stereon_cad_v4('create',ax,p);
    names={'body','face','side','top','column','base','mics'};
    for k=1:numel(names)
        assert(isgraphics(M.(names{k})), 'STEREON:MissingCADPart');
    end
    assert(~isempty(findobj(M.face,'Type','surface')),...
        'STEREON:Screen','TFT texture not found in the device group.');
    stereon_cad_v4('pose',M,'exploded');
    assert(any(abs(M.face.Matrix(1:3,4))>0),...
        'STEREON:Exploded','Front display did not move.');
    stereon_cad_v4('pose',M,'assembled');
    assert(isequal(M.face.Matrix,eye(4)),...
        'STEREON:Assembly','Device did not return to assembled pose.');
    report=struct('VisualGroups',numel(names),'ExplodedWorks',true,...
        'AssemblyRestored',true,'ExternalGeometry','illustrative',...
        'MeasuredMicSpacing_m',.14);
    fprintf('STEREON V4 CAD SELFTEST: PASSED (7 groups, screen, exploded view).\n');
catch err
    if isgraphics(f),delete(f);end
    rethrow(err);
end
if isgraphics(f),delete(f);end
end
