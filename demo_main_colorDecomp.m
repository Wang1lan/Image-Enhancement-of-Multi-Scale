clc;
clear;
close all;

% 方案 C：分别控制中频和高频负细节，再用同一像素增益缩放原始 RGB。

%% 多尺度带通增强：原始亮度并行驱动结构、纹理和梯度权重支路
projectDir = fileparts(mfilename('fullpath'));
addpath(fullfile(projectDir, 'functions'));
imgPath = fullfile(projectDir, 'testImg', 'testImg_1.jpg');
saveResult = true;  % 设为 true 时保存增强 PNG 和同名参数 TXT

% 带通参数为 [半径, sigmaHighFreq, sigmaLowFreq]。
bpMid  = [7, 0.35, 0.15];
bpFine = [4, 0.58, 0.38];
% 映射参数为 [g0, g_inf, B, T1, T2, p]，幅值单位为归一化亮度。
C_mid  = [0.9, 0.1, 2.0, 0.004, 0.025, 1];
C_fine = [0.15, 0.1, 3.0, 0.003, 0.009, 2];
MidGain  = 2;
FineGain = 4;

% 方案 C 浮点实验初始值。beta=1 时完整保留该支路的负向细节。
betaMid = 0.85;
betaFine = 0.75;
maxRGBGain = 2.0;
epsY = 1e-8;
epsRGB = 2^(-13);

% 设计文档给定的初始门限，按固定满量程归一化。
% comen
GLow  = 0.0019607843137254902;
GHigh = 0.0047733333333333308;
% olympus
% GLow  = 0.0029411764705882387;
% GHigh = 0.0044952941176470557;

Wmin = 0.15;
mappingType = 'linear';
mappingGamma = 2;  % 只在 power 模式中使用
weightSmoothSize = 7;
weightPadding = 'replicate';

%% 读取 RGB，提取 BT.709 原始亮度
assert(isfile(imgPath), 'demo_main_colorDecomp:ImageMissing', '找不到图像 %s。', imgPath);
img = im2double(imread(imgPath));
validateattributes(img, {'double'}, ...
    {'real','finite','nonempty','size',[NaN NaN 3],'>=',0,'<=',1}, ...
    mfilename, 'img');
validateattributes(MidGain, {'numeric'}, {'real','finite','scalar','nonnegative'});
validateattributes(FineGain, {'numeric'}, {'real','finite','scalar','nonnegative'});
validateattributes(betaMid, {'numeric'}, {'real','finite','scalar','>=',0,'<=',1}, mfilename, 'betaMid');
validateattributes(betaFine, {'numeric'}, {'real','finite','scalar','>=',0,'<=',1}, mfilename, 'betaFine');
validateattributes(maxRGBGain, {'numeric'}, {'real','finite','scalar','positive'}, mfilename, 'maxRGBGain');
validateattributes(epsY, {'numeric'}, {'real','finite','scalar','positive'}, mfilename, 'epsY');
validateattributes(epsRGB, {'numeric'}, {'real','finite','scalar','>',0,'<',1}, mfilename, 'epsRGB');
Ycc = comen_rgb2ycbcr_ft(img);
Y = Ycc(:,:,1);

%% 两路带通与有符号细节映射
kernelMid  = bandpassFilter_B(bpMid(1), bpMid(2), bpMid(3));
kernelFine = bandpassFilter_B(bpFine(1), bpFine(2), bpFine(3));
MidLayer  = filterShiftSum(Y, kernelMid, 'replicate');
FineLayer = filterShiftSum(Y, kernelFine, 'replicate');
[MidD, MidMapGain] = detailMapping(MidLayer, C_mid(1), C_mid(2), ...
    C_mid(3), C_mid(4), C_mid(5), C_mid(6));
[FineD, FineMapGain] = detailMapping(FineLayer, C_fine(1), C_fine(2), ...
    C_fine(3), C_fine(4), C_fine(5), C_fine(6));

%% 从原始 Y 计算梯度，先映射权重，再平滑一次
opts = struct('inputMax', 1, 'GLow', GLow, 'GHigh', GHigh, ...
    'Wmin', Wmin, 'mapping', struct('type', mappingType, 'gamma', mappingGamma), ...
    'debugLevel', 'maps');
[W0, gradientDebug] = computeGradientWeight(Y, opts);
W = imboxfilt(W0, weightSmoothSize, 'Padding', weightPadding);

%% 映射后分别控制负向细节，梯度权重只作用于高频
MidD_new = max(MidD, 0) + double(betaMid) .* min(MidD, 0);
FineD_new = max(FineD, 0) + double(betaFine) .* min(FineD, 0);
MidD_enh = double(MidGain) .* MidD_new;
Fine_enh_temp = double(FineGain) .* FineD_new;
Fine_enh = Fine_enh_temp .* W;
Y_pre = Y + MidD_enh + Fine_enh;
Y_target = min(max(Y_pre, 0), 1);

%% RGB 统一增益：最大通道决定该像素可用的色域余量
kRaw = Y_target ./ max(Y, double(epsY));
kGain = min(kRaw, double(maxRGBGain));
RGBMax = max(img, [], 3);
kGamut = (1 - double(epsRGB)) ./ max(RGBMax, double(epsY));
k = min(kGain, kGamut);
EnhRGB = img .* k;
Y_rgb = 0.2126 .* EnhRGB(:,:,1) + 0.7152 .* EnhRGB(:,:,2) + 0.0722 .* EnhRGB(:,:,3);
Y_error = Y_rgb - Y_target;

% 整图触发比例按像素各自统计，两种增益上限可能在同一像素触发。
maskDenom = Y < epsY;
maskGain = kRaw > maxRGBGain;
maskGamut = kGain > kGamut;
statLines = [
    compose("YPreBelowZero_pct = %.17g", 100 * mean(Y_pre < 0, 'all'))
    compose("YPreAboveOne_pct = %.17g", 100 * mean(Y_pre > 1, 'all'))
    compose("denomProtection_pct = %.17g", 100 * mean(maskDenom, 'all'))
    compose("gainLimit_pct = %.17g", 100 * mean(maskGain, 'all'))
    compose("gamutLimit_pct = %.17g", 100 * mean(maskGamut, 'all'))
    compose("meanMidContribution = %.17g", mean(MidD_enh, 'all'))
    compose("meanFineContribution = %.17g", mean(Fine_enh, 'all'))
    compose("meanY = %.17g", mean(Y, 'all'))
    compose("meanYTarget = %.17g", mean(Y_target, 'all'))
    compose("meanYRGB = %.17g", mean(Y_rgb, 'all'))
    compose("meanAbsYError = %.17g", mean(abs(Y_error), 'all'))
];
fprintf('%s\n', statLines);

%% 显示与可选保存
figure('Name', '多尺度增强');
tiledlayout(1, 2, 'TileSpacing', 'compact');
nexttile; imshow(img);    title('原始 RGB');
nexttile; imshow(EnhRGB); title('增强 RGB');

% 同支路共用对称色标。蓝色为负，白色为零，红色为正。
signedColors = interp1([-1 0 1], [0.10 0.30 0.75; 1 1 1; 0.75 0.15 0.10], linspace(-1,1,257));
midLimit = max([eps, max(abs(MidLayer(:))), max(abs(MidD(:))), max(abs(MidD_enh(:)))]);
fineLimit = max([eps, max(abs(FineLayer(:))), max(abs(FineD(:))), max(abs(Fine_enh(:)))]);
figure('Name', '结构与纹理细节');
colormap(signedColors);
tiledlayout(2, 4, 'TileSpacing', 'compact');
showDetail(MidLayer, midLimit, '中频带通');
showDetail(MidD, midLimit, '中频映射后');
showDetail(MidD_new, midLimit, '中频负向控制后');
showDetail(MidD_enh, midLimit, '中频融合贡献');
showDetail(FineLayer, fineLimit, '高频带通');
showDetail(FineD, fineLimit, '高频映射后');
showDetail(FineD_new, fineLimit, '高频负向控制后');
showDetail(Fine_enh, fineLimit, '高频加权融合贡献');

figure('Name', '亮度变化与 RGB 统一增益');
colormap(signedColors);
tiledlayout(2, 2, 'TileSpacing', 'compact');
targetDelta = Y_target - Y;
actualDelta = Y_rgb - Y;
deltaLimit = max([eps, max(abs(targetDelta(:))), max(abs(actualDelta(:)))]);
showDetail(targetDelta, deltaLimit, '目标亮度变化');
showDetail(actualDelta, deltaLimit, '实际亮度变化');
showDetail(Y_error, max(eps, max(abs(Y_error(:)))), '实际亮度 - 目标亮度');
nexttile;
gainSpan = max(0.01, max(abs(k(:) - 1)));
imagesc(k, [1-gainSpan 1+gainSpan]); axis image off;
colorbar('Ticks', [1-gainSpan 1 1+gainSpan]);
title('统一增益 k（白色 = 1）');

figure('Name', '原图梯度与纹理权重');
tiledlayout(1, 3, 'TileSpacing', 'compact');
if isfield(gradientDebug, 'G')
    nexttile(1); imshow(gradientDebug.G, []); title('Sobel L1 梯度');
end
nexttile(2); imshow(W0, [0 1]); title('映射后权重');
nexttile(3); imshow(W, [0 1]);  title('均值平滑后权重');

if saveResult
    outputDir = fullfile(projectDir, 'result', 'main_Color_Decomp');
    if ~isfolder(outputDir)
        mkdir(outputDir);
    end
    [~, imgName] = fileparts(imgPath);
    saveTime = string(datetime('now', 'Format', 'yyyyMMdd_HHmmss_SSS'));
    % 按实际 beta 标记组别，手动调参时标签随之更新。
    groupNames = ["initial"; "B"; "C1"; "C2"; "C3"];
    [knownGroup, groupIndex] = ismember([double(betaMid) double(betaFine)], ...
        [0.85 0.75; 1 1; 1 0.75; 0.75 1; 0.75 0.75], 'rows');
    groupName = "custom";
    if knownGroup
        groupName = groupNames(groupIndex);
    end
    paramLines = [
        "imgPath = " + imgPath
        "saveTime = " + saveTime
        "group = " + groupName
        "% 带通参数顺序：[半径, sigmaHighFreq, sigmaLowFreq]"
        "bpMid = " + mat2str(bpMid, 17)
        "bpFine = " + mat2str(bpFine, 17)
        "% 映射参数顺序：[g0, g_inf, B, T1, T2, p]"
        "C_mid = " + mat2str(C_mid, 17)
        "C_fine = " + mat2str(C_fine, 17)
        compose("MidGain = %.17g", MidGain)
        compose("FineGain = %.17g", FineGain)
        compose("betaMid = %.17g", betaMid)
        compose("betaFine = %.17g", betaFine)
        compose("maxRGBGain = %.17g", maxRGBGain)
        compose("epsY = %.17g", epsY)
        compose("epsRGB = %.17g", epsRGB)
        compose("inputMax = %.17g", opts.inputMax)
        compose("GLow = %.17g", opts.GLow)
        compose("GHigh = %.17g", opts.GHigh)
        compose("Wmin = %.17g", opts.Wmin)
        "mappingType = " + opts.mapping.type
        compose("mappingGamma = %.17g", opts.mapping.gamma)
        compose("weightSmoothSize = %.17g", weightSmoothSize)
        "weightPadding = " + weightPadding
        statLines
    ];

    basePath = fullfile(outputDir, imgName + "_enh_" + groupName + "_" + saveTime);
    pairPath = basePath;
    copyNumber = 1;
    % 独占创建参数文件；同一毫秒已有结果时，为新的一对文件追加序号。
    while isfile(pairPath + ".png") || ~java.io.File(char(pairPath + ".txt")).createNewFile()
        copyNumber = copyNumber + 1;
        pairPath = basePath + "_" + copyNumber;
    end
    try
        writelines(paramLines, pairPath + ".txt", 'Encoding', 'UTF-8');
        imwrite(EnhRGB, pairPath + ".png");
    catch saveError
        if isfile(pairPath + ".png")
            delete(pairPath + ".png");
        end
        delete(pairPath + ".txt");
        rethrow(saveError);
    end
end

function showDetail(data, limit, label)
% 在下一个图块中显示有符号的二维图，零点始终在色标中央。
nexttile;
imagesc(data, [-limit limit]); axis image off;
colorbar;
title(label);
end
