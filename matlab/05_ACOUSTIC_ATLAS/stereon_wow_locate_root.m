function root=stereon_wow_locate_root()
%STEREON_WOW_LOCATE_ROOT Find the existing verified package in MATLAB Drive.
% Enables the SMALL add-on without re-uploading 3.4 MiB of WAV recordings.
persistent cachedRoot cachedZip
here=fileparts(fileparts(mfilename('fullpath')));
if isfile(fullfile(here,'02_PART4_REAL_AUDIO','MATLAB-Handoff', ...
        'recordings','drone-playback-center.wav'))
    root=here;return;
end
if ~isempty(cachedRoot) && isfolder(cachedRoot)
    root=cachedRoot;return;
end
candidates={fullfile('/MATLAB Drive','STEREON_PART4_FINAL'), ...
    fullfile(pwd,'STEREON_PART4_FINAL')};
for k=1:numel(candidates)
    if isfile(fullfile(candidates{k},'02_PART4_REAL_AUDIO', ...
            'MATLAB-Handoff','recordings','drone-playback-center.wav'))
        root=candidates{k};cachedRoot=root;return;
    end
end
z=dir('/MATLAB Drive/STEREON_PART4_FINAL*.zip');
if isempty(z)
    error('STEREON:MissingOriginal', ...
      ['The SMALL WOW addon needs your existing 20261113 original ZIP ' ...
       'in MATLAB Drive. Upload STEREON_PART4_FINAL_20261113_005700.zip ' ...
       'or use the complete WOW ZIP instead.']);
end
[~,ix]=max([z.datenum]);whichZip=fullfile(z(ix).folder,z(ix).name);
parent=fullfile(tempdir,'STEREON_WOW_BASE_FROM_ORIGINAL');
root=fullfile(parent,'STEREON_PART4_FINAL');
if ~isfile(fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff', ...
            'recordings','drone-playback-center.wav'))
    if ~isfolder(parent),mkdir(parent);end
    unzip(whichZip,parent);
end
assert(isfile(fullfile(root,'02_PART4_REAL_AUDIO','MATLAB-Handoff', ...
    'recordings','drone-playback-center.wav')), ...
    'STEREON:Zip','Expected recordings were not inside the original ZIP.');
cachedRoot=root;cachedZip=whichZip; %#ok<NASGU>
end
