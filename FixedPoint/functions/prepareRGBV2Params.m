function p = prepareRGBV2Params(MidGain,FineGain,GLow,GHigh)
%PREPARERGBV2PARAMS 读取已重建参数，核对后按本帧四个参数配置寄存器。
% 无参使用第二版默认配置。浮点字段供离线验收使用。
folder = fullfile(fileparts(fileparts(mfilename('fullpath'))),'输出数据');
generated = fullfile(folder,'demo_mainRGB_V2_generated.mat');
if ~isfile(generated)
    generateRGBV2Package();
end
p = load(generated);
verifyRGBV2Package(p,load(fullfile(folder,'demo_mainRGB_V2_params.mat')));
if nargin == 0
    return
end
narginchk(4,4);
p.regs = rgbV2Registers(MidGain,FineGain,GLow,GHigh);
p.gains = [double(MidGain) double(FineGain)];
p.thresholds = [double(GLow) double(GHigh)];
end
