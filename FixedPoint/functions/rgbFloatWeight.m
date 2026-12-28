function s = rgbFloatWeight(Y,thresholds)
%RGBFLOATWEIGHT 始终使用未取整的浮点 Y 和原始门限，独立计算原算法权重。
opts = struct('inputMax',1,'GLow',thresholds(1),'GHigh',thresholds(2), ...
    'Wmin',0.15,'mapping',struct('type','linear','gamma',2),'debugLevel','maps');
[W0,debug] = computeGradientWeight(Y,opts);
s = struct('Gx',debug.Gx,'Gy',debug.Gy,'G',debug.G,'W0',W0, ...
    'W',imboxfilt(W0,7,'Padding','replicate'));
end
