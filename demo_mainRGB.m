clc;
clear;
close all;

%% RGB 多尺度带通增强：逐通道提取细节，纹理共用原始 Y 权重
projectDir = fileparts(mfilename('fullpath'));
addpath(fullfile(projectDir, 'functions'));
imgPath = fullfile(projectDir, 'testImg', 'texture_2_far.jpg');
saveResult = true;  % 保存增强 PNG 和同名参数 TXT

% 与本地 demo_main.m 等参数对照。带通参数为 [半径, sigmaHighFreq, sigmaLowFreq]。
bpMid  = [5, 0.35, 0.15];
bpFine = [3, 0.55, 0.3];
bandpassPadding = 'replicate';
MidGain  = 2.5;
FineGain = 3.5;

% 映射参数为 [g0, g_inf, B, T1, T2, p]，幅值单位为归一化通道值。
% comen
C_mid  = [1,  0.1, 2.0, 0.004, 0.025, 1];
C_fine = [0.15, 0.1, 3.0, 0.003, 0.009, 2];
% Olympus
% C_mid  = [0.9, 0.05, 2.2, 0.0025, 0.015, 1];
% C_fine = [0.1, 0.05, 4.2, 0.0035, 0.005, 3];

% 原始 BT.709 Y 梯度门限（COMEN）
% testImg_1
% GLow  = 0.0019607843137254902;
% GHigh = 0.0047733333333333308;
% texture_2_far
GLow = 0.0048968627;
GHigh = 0.0107843137;

% Olympus 备用门限 OlymTestImg_1.jpg
% GLow  = 0.0029411764705882387;
% GHigh = 0.0044952941176470557;
% OlymTestImg_2.jpg
% GLow = 0.0029411764705882387;
% GHigh = 0.0044092156862744741;


Wmin = 0.15;
mappingType = 'linear';
mappingGamma = 2;  % 只在 power 模式中使用
weightSmoothSize = 7;
weightPadding = 'replicate';
clipMax = 1 - 2^(-13);  % 与 Y 版最终 RGB 输出上限相同

%% 读取 [0,1] RGB，提取权重支路使用的原始 Y
assert(isfile(imgPath), 'demo_mainRGB:ImageMissing', '找不到图像 %s。', imgPath);
[pixels, ~, alpha] = imread(imgPath);
assert(isempty(alpha), 'demo_mainRGB:AlphaChannel', '请输入无透明通道的 RGB 图像。');
img = im2double(pixels);
validateattributes(img, {'double'}, ...
    {'real','finite','nonempty','size',[NaN NaN 3],'>=',0,'<=',1}, ...
    mfilename, 'img');
validateattributes(MidGain, {'numeric'}, {'real','finite','scalar','nonnegative'});
validateattributes(FineGain, {'numeric'}, {'real','finite','scalar','nonnegative'});
Ycc = comen_rgb2ycbcr_ft(img);
Y = Ycc(:,:,1);

%% 两路 RGB 空间带通及逐通道有符号细节映射
kernelMid  = bandpassFilter_B(bpMid(1), bpMid(2), bpMid(3));
kernelFine = bandpassFilter_B(bpFine(1), bpFine(2), bpFine(3));
MidLayer  = filterShiftSum(img, kernelMid, bandpassPadding);
FineLayer = filterShiftSum(img, kernelFine, bandpassPadding);
MidD = zeros(size(img));
FineD = zeros(size(img));
MidMapGain = zeros(size(img));
FineMapGain = zeros(size(img));
for c = 1:3
    [MidD(:,:,c), MidMapGain(:,:,c)] = detailMapping(MidLayer(:,:,c), ...
        C_mid(1), C_mid(2), C_mid(3), C_mid(4), C_mid(5), C_mid(6));
    [FineD(:,:,c), FineMapGain(:,:,c)] = detailMapping(FineLayer(:,:,c), ...
        C_fine(1), C_fine(2), C_fine(3), C_fine(4), C_fine(5), C_fine(6));
end

%% 原始 Y 梯度映射后平滑一次，三个纹理通道共用二维 W
opts = struct('inputMax', 1, 'GLow', GLow, 'GHigh', GHigh, ...
    'Wmin', Wmin, 'mapping', struct('type', mappingType, 'gamma', mappingGamma), ...
    'debugLevel', 'maps');
[W0, gradientDebug] = computeGradientWeight(Y, opts);
W = imboxfilt(W0, weightSmoothSize, 'Padding', weightPadding);

%% 逐通道加回原图，叠加完成后统一限幅
MidD_enh = double(MidGain) .* MidD;
Fine_enh_temp = double(FineGain) .* FineD;
Fine_enh = Fine_enh_temp .* W;
RGB_pre = img + MidD_enh + Fine_enh;
EnhRGB = min(max(RGB_pre, 0), clipMax);

channelNames = ["R", "G", "B"];
belowZeroPct = zeros(1,3);
aboveClipMaxPct = zeros(1,3);
aboveOnePct = zeros(1,3);
for c = 1:3
    channel = RGB_pre(:,:,c);
    belowZeroPct(c) = 100 * nnz(channel < 0) / numel(channel);
    aboveClipMaxPct(c) = 100 * nnz(channel > clipMax) / numel(channel);
    aboveOnePct(c) = 100 * nnz(channel > 1) / numel(channel);
    fprintf('限幅前 %s < 0：%.6f%%，> clipMax：%.6f%%，> 1：%.6f%%\n', ...
        channelNames(c), belowZeroPct(c), aboveClipMaxPct(c), aboveOnePct(c));
end

%% 显示原图、增强结果及各通道细节
figure('Name', 'RGB 多尺度增强');
tiledlayout(1, 2, 'TileSpacing', 'compact');
nexttile; imshow(img);    title('原始 RGB');
nexttile; imshow(EnhRGB); title('增强 RGB');

% 同一尺度所有通道和阶段共用对称灰度范围，零细节显示为中灰。
midLimit = max([eps, max(abs(MidLayer(:))), max(abs(MidD(:)))]);
midRange = [-midLimit midLimit];
figure('Name', 'RGB 结构细节');
tiledlayout(3, 2, 'TileSpacing', 'compact');
for c = 1:3
    nexttile; imshow(MidLayer(:,:,c), midRange); title(channelNames(c) + " 结构带通");
    nexttile; imshow(MidD(:,:,c), midRange);     title(channelNames(c) + " 结构映射后");
end

fineLimit = max([eps, max(abs(FineLayer(:))), max(abs(FineD(:))), max(abs(Fine_enh(:)))]);
fineRange = [-fineLimit fineLimit];
figure('Name', 'RGB 纹理细节');
tiledlayout(3, 3, 'TileSpacing', 'compact');
for c = 1:3
    nexttile; imshow(FineLayer(:,:,c), fineRange); title(channelNames(c) + " 纹理带通");
    nexttile; imshow(FineD(:,:,c), fineRange);     title(channelNames(c) + " 纹理映射后");
    nexttile; imshow(Fine_enh(:,:,c), fineRange);  title(channelNames(c) + " 纹理加权后");
end

figure('Name', '原始 Y 梯度与共享纹理权重');
tiledlayout(1, 3, 'TileSpacing', 'compact');
nexttile; imshow(gradientDebug.G, []); title('Sobel L1 梯度');
nexttile; imshow(W0, [0 1]); title('映射后权重');
nexttile; imshow(W, [0 1]);  title('均值平滑后权重');

%% 可选保存增强 PNG 和同名 UTF-8 参数 TXT
if saveResult
    outputDir = fullfile(projectDir, 'result', 'main_rgb');
    if ~isfolder(outputDir)
        mkdir(outputDir);
    end
    [~, imgName] = fileparts(imgPath);
    saveTime = string(datetime('now', 'Format', 'yyyyMMdd_HHmmss_SSS'));
    paramLines = [
        "imgPath = " + imgPath
        "saveTime = " + saveTime
        "processingDomain = RGB"
        "weightMode = sharedY"
        "% 带通参数顺序：[半径, sigmaHighFreq, sigmaLowFreq]"
        "bpMid = " + mat2str(bpMid, 17)
        "bpFine = " + mat2str(bpFine, 17)
        "bandpassPadding = " + bandpassPadding
        "% 映射参数顺序：[g0, g_inf, B, T1, T2, p]"
        "C_mid = " + mat2str(C_mid, 17)
        "C_fine = " + mat2str(C_fine, 17)
        compose("MidGain = %.17g", MidGain)
        compose("FineGain = %.17g", FineGain)
        compose("inputMax = %.17g", opts.inputMax)
        compose("GLow = %.17g", opts.GLow)
        compose("GHigh = %.17g", opts.GHigh)
        compose("Wmin = %.17g", opts.Wmin)
        "mappingType = " + opts.mapping.type
        compose("mappingGamma = %.17g", opts.mapping.gamma)
        compose("weightSmoothSize = %.17g", weightSmoothSize)
        "weightPadding = " + weightPadding
        compose("clipMax = %.17g", clipMax)
        "% 限幅前像素占比，单位为 %，通道顺序为 [R G B]"
        "belowZeroPct = " + mat2str(belowZeroPct, 17)
        "aboveClipMaxPct = " + mat2str(aboveClipMaxPct, 17)
        "aboveOnePct = " + mat2str(aboveOnePct, 17)
    ];

    basePath = fullfile(outputDir, imgName + "_enh_" + saveTime);
    pairPath = basePath;
    copyNumber = 1;
    % 独占创建参数文件，同一毫秒已有结果时为新的一对文件追加序号。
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
