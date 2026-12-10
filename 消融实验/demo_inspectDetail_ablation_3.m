clc;
clear;
close all;

%% 多尺度带通增强：原始亮度并行驱动结构、纹理和梯度权重支路
projectDir = fileparts(mfilename('fullpath'));
addpath(fullfile(projectDir, 'functions'));
imgPath = fullfile(projectDir, 'testImg', 'testImg_1.jpg');
% saveResult = true;  % 设为 true 时保存增强 PNG 和同名参数 TXT

savepath = fullfile(projectDir, 'result/消融实验/消融实验3');

% 带通参数为 [半径, sigmaHighFreq, sigmaLowFreq]。
bpMid  = [7, 0.35, 0.15];
bpFine = [4, 0.55, 0.30];
% 映射参数为 [g0, g_inf, B, T1, T2, p]，幅值单位为归一化亮度。
C_mid  = [0.9,  0.1, 2.0, 0.004, 0.025, 1];
C_fine = [0.15, 0.1, 3.0, 0.003, 0.009, 2];
MidGain  = 2.5;
FineGain = 4;

% 设计文档给定的初始门限，按固定满量程归一化。
GLow  = 0.0019607843137254902;
GHigh = 0.0047733333333333308;
Wmin = 0.15;
mappingType = 'linear';
mappingGamma = 2;  % 只在 power 模式中使用
weightSmoothSize = 7;
weightPadding = 'replicate';

% 消融设置
open_s_curve = false;
open_t_curve = false;
open_t_gradw = false;

%% 读取 RGB，提取 BT.709 原始亮度
assert(isfile(imgPath), 'demo_main:ImageMissing', '找不到图像 %s。', imgPath);
img = im2double(imread(imgPath));
validateattributes(img, {'double'}, ...
    {'real','finite','nonempty','size',[NaN NaN 3],'>=',0,'<=',1}, ...
    'demo_main', 'img');
validateattributes(MidGain, {'numeric'}, {'real','finite','scalar','nonnegative'});
validateattributes(FineGain, {'numeric'}, {'real','finite','scalar','nonnegative'});
Ycc = comen_rgb2ycbcr_ft(img);
Y = Ycc(:,:,1);

%% 两路带通与有符号细节映射
kernelMid  = bandpassFilter_B(bpMid(1), bpMid(2), bpMid(3));
kernelFine = bandpassFilter_B(bpFine(1), bpFine(2), bpFine(3));
MidLayer  = filterShiftSum(Y, kernelMid, 'replicate');
FineLayer = filterShiftSum(Y, kernelFine, 'replicate');

if open_s_curve
    [MidD, MidMapGain] = detailMapping(MidLayer, C_mid(1), C_mid(2), ...
    C_mid(3), C_mid(4), C_mid(5), C_mid(6));
else
    MidD = MidLayer;
end
if open_t_curve
    [FineD, FineMapGain] = detailMapping(FineLayer, C_fine(1), C_fine(2), ...
        C_fine(3), C_fine(4), C_fine(5), C_fine(6));
else
    FineD = FineLayer;
end

%% 从原始 Y 计算梯度，先映射权重，再平滑一次
opts = struct('inputMax', 1, 'GLow', GLow, 'GHigh', GHigh, ...
    'Wmin', Wmin, 'mapping', struct('type', mappingType, 'gamma', mappingGamma), ...
    'debugLevel', 'maps');
[W0, gradientDebug] = computeGradientWeight(Y, opts);
W = imboxfilt(W0, weightSmoothSize, 'Padding', weightPadding);

%% 细节融合与 RGB 重构
MidD_enh = double(MidGain) .* MidD;
Fine_enh_temp = double(FineGain) .* FineD;

if open_t_gradw
    Fine_enh = Fine_enh_temp .* W;
else
    Fine_enh = Fine_enh_temp;
end    

Y_pre = Y + MidD_enh + Fine_enh;
Y_enh = min(max(Y_pre, 0), 1);
Ycc_enh = Ycc;
Ycc_enh(:,:,1) = Y_enh;
EnhRGB = comen_ycbcr2rgb_ft(Ycc_enh);
% fprintf('限幅前 Y < 0：%.6f%%，Y > 1：%.6f%%\n', ...
%     100 * nnz(Y_pre < 0) / numel(Y_pre), 100 * nnz(Y_pre > 1) / numel(Y_pre));

%% 显示与可选保存
%{
figure('Name', '多尺度增强');
tiledlayout(1, 2, 'TileSpacing', 'compact');
nexttile; imshow(img);    title('原始 RGB');
nexttile; imshow(EnhRGB); title('增强 RGB');

% 同一支路共用以零为中心的显示范围，恒定输入时仍可显示。
midLimit = max([eps, max(abs(MidLayer(:))), max(abs(MidD(:)))]);
fineLimit = max([eps, max(abs(FineLayer(:))), max(abs(FineD(:))), max(abs(Fine_enh(:)))]);
midRange = [-midLimit midLimit];
fineRange = [-fineLimit fineLimit];
figure('Name', '结构与纹理细节');
tiledlayout(2, 3, 'TileSpacing', 'compact');
nexttile(1); imshow(MidLayer, midRange); title('结构带通');
nexttile(2); imshow(MidD, midRange);     title('结构映射后');
nexttile(4); imshow(FineLayer, fineRange); title('纹理带通');
nexttile(5); imshow(FineD, fineRange);     title('纹理映射后');
nexttile(6); imshow(Fine_enh, fineRange);  title('纹理加权后');

figure('Name', '原图梯度与纹理权重');
tiledlayout(1, 3, 'TileSpacing', 'compact');
if isfield(gradientDebug, 'G')
    nexttile(1); imshow(gradientDebug.G, []); title('Sobel L1 梯度');
end
nexttile(2); imshow(W0, [0 1]); title('映射后权重');
nexttile(3); imshow(W, [0 1]);  title('均值平滑后权重');

if saveResult
    outputDir = fullfile(projectDir, 'result', 'main'); %#ok<UNRCH>
    if ~isfolder(outputDir)
        mkdir(outputDir);
    end
    [~, imgName] = fileparts(imgPath);
    saveTime = string(datetime('now', 'Format', 'yyyyMMdd_HHmmss_SSS'));
    paramLines = [
        "imgPath = " + imgPath
        "saveTime = " + saveTime
        "% 带通参数顺序：[半径, sigmaHighFreq, sigmaLowFreq]"
        "bpMid = " + mat2str(bpMid, 17)
        "bpFine = " + mat2str(bpFine, 17)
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
    ];

    basePath = fullfile(outputDir, imgName + "_enh_" + saveTime);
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
%}

saveName = ['S-CurveM_', num2str(open_s_curve), '_', ...
            'T-CurveM_', num2str(open_t_curve), '_', ...
            'T-GradW_', num2str(open_t_gradw), '.png'];
imwrite(EnhRGB, fullfile(savepath, saveName));
