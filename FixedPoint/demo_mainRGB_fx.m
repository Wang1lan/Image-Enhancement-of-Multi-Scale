function report = demo_mainRGB_fx(opts)
%DEMO_MAINRGB_FX 运行第二版定点增强，并在同一份 RGB12 上独立复算浮点参考。
% 直接运行使用下列默认参数。示例：
% report = demo_mainRGB_fx(saveIntermediates=false,showFigures=false);
% report = demo_mainRGB_fx(imgPath="D:\data\input.png",MidGain=2,FineGain=4);
arguments
    opts.imgPath (1,1) string = ""
    opts.saveResult (1,1) logical = true
    opts.saveIntermediates (1,1) logical = false
    opts.showFigures (1,1) logical = false
    opts.MidGain = 4
    opts.FineGain = 4
    opts.GLow = 0.0019607843137254902
    opts.GHigh = 0.0057733333333333308
end
root = fileparts(mfilename('fullpath'));
project = fileparts(root);
old = path;
guard = onCleanup(@() path(old));
addpath(fullfile(root,'functions'),fullfile(project,'functions'));
if strlength(opts.imgPath)==0
    opts.imgPath = fullfile(project,'testImg','texture_3_far.jpg');
end
params = prepareRGBV2Params(opts.MidGain,opts.FineGain,opts.GLow,opts.GHigh);
X12 = readRGB12(opts.imgPath);

%% 定点计算，带通、非线性映射、共享权重和最终融合
[out12,debugFx] = enhanceRGB_fx(X12,params);

%% 独立浮点计算，与定点仅共用输入和用户标定
debugFloat = rgbFloatLayers(X12);
weight = rgbFloatWeight(debugFloat.Y,params.thresholds);
[~,fusion] = rgbFloatFusion(debugFloat,weight.W,params.gains);
for part = {weight,fusion}
    names = fieldnames(part{1});
    for i = 1:numel(names)
        debugFloat.(names{i}) = part{1}.(names{i});
    end
end

%% 未取整浮点参考，使用内存中的数据验收
[metrics,errorLSB,worst] = compareRGBV2(debugFx,debugFloat,params);
identity = any(params.gains~=0) || isequal(out12,X12);
report = struct('image',opts.imgPath,'regs',params.regs,'maxAbs',worst.maxAbs, ...
    'MAE',mean(abs(errorLSB(:))),'RMSE',sqrt(mean(errorLSB(:).^2)), ...
    'overLimit',nnz(abs(errorLSB)>=1),'worst',worst,'metrics',metrics, ...
    'passed',all(isfinite(errorLSB(:))) && worst.maxAbs<1 && identity,'outputDir',"");
fprintf('RGB12 | MaxAbs %.12f  MAE %.12f  RMSE %.12f LSB  | >=1 LSB: %d\n', ...
    report.maxAbs,report.MAE,report.RMSE,report.overLimit);
channels = 'RGB';
fprintf('Worst pixel (%d,%d,%c) = %d, ref %.12f\n', ...
    worst.row,worst.column,channels(worst.channel),worst.out12,worst.ref12);
disp(metrics(metrics.Stage=="out12",:));

%% 结果按运行时间分目录保存。saveResult 为总开关。
if opts.saveResult
    [~,stem] = fileparts(opts.imgPath);
    report.outputDir = string(newRGBResultDir(stem));
    dest = report.outputDir;
    imwrite(out12,fullfile(dest,'enhanced_RGB12.png'),'BitDepth',16);
    imwrite(double(out12)./4095,fullfile(dest,'enhanced_preview.png'));
    writetable(metrics,fullfile(dest,'metrics.csv'));
    writeParameters(dest,params,opts,report,debugFx);
    if opts.saveIntermediates
        save(fullfile(dest,'intermediates.mat'),'debugFx','debugFloat','params', ...
            'errorLSB','worst','metrics','opts','-v7.3');
    end
    fprintf('Result: %s\n',dest);
end
if opts.showFigures || opts.saveResult
    showRGBV2(debugFx,debugFloat,params,errorLSB,report.outputDir,opts.showFigures);
end
assert(report.passed,'RGBV2:Accuracy','误差不满足 <1 LSB 或零增益未还原，请检查最差点。');
end

function writeParameters(folder,p,opts,r,fx)
pre = reshape(fx.Pre20,[],3);
lines = [
    string(p.version)
    "imgPath = "+opts.imgPath
    "RGB12 size [H W C] = "+mat2str(size(fx.X12))
    "RGB8 input expansion = RN(4095 * RGB8 / 255)"
    "processingDomain = RGB, weightMode = sharedY, padding = replicate"
    "bpMid = [5 0.35 0.15], bpFine = [3 0.55 0.3]"
    "C_mid = "+mat2str(p.midCurve,17)
    "C_fine = "+mat2str(p.fineCurve,17)
    "MidGain, FineGain = "+mat2str(p.gains,17)
    "GLow, GHigh = "+mat2str(p.thresholds,17)
    "Wmin = 0.15, linear, 7x7, clipMax = 8191/8192"
    "S = "+mat2str(p.S)+", F = "+mat2str(p.F)+", shift = "+mat2str(p.shift)
    "Qmax = "+mat2str(p.Qmax)+", Ek = "+mat2str(p.Ek,15)
    "ROM = Mid/Fine 480x27, y0[26:10], dy[9:0], compensated F7"
    string(p.regNames)+" = "+mat2str(p.regs)
    "belowZeroPct [R G B] = "+mat2str(100.*mean(pre<0,1),10)
    "aboveClipMaxPct [R G B] = "+mat2str(100.*mean(pre>int64(4293394560),1),10)
    "aboveOnePct [R G B] = "+mat2str(100.*mean(pre>int64(4293918720),1),10)
    "saveIntermediates = "+string(opts.saveIntermediates)
    "Error = double(out12) - 4095 * EnhRGB_float, in memory, before PNG"
    compose("MaxAbs = %.12f, MAE = %.12f, RMSE = %.12f LSB",r.maxAbs,r.MAE,r.RMSE)
    compose("NumGE1 = %d, Passed = %d",r.overLimit,r.passed)
    "Worst pixel (row, column, channel are 1-based)"
    string(jsonencode(r.worst,'PrettyPrint',true))
];
writelines(lines,fullfile(folder,'parameters.txt'),'Encoding','UTF-8');
end
