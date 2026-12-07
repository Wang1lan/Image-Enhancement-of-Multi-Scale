function [W0, debug] = computeGradientWeight(Y, opts)
%COMPUTEGRADIENTWEIGHT 从原始亮度计算 Sobel L1 纹理权重，返回平滑前的 W0。
% Y 为 [0,inputMax] 内的二维亮度。GLow/GHigh 使用满量程归一化单位。
% opts 包含 inputMax、GLow、GHigh、Wmin、mapping 和 debugLevel。
% debugLevel='maps' 时返回 Gx、Gy、G、t 和 W；'off' 时返回空结构体。

validateattributes(opts.inputMax, {'numeric'}, {'real','finite','scalar','positive'});
validateattributes(Y, {'numeric'}, ...
    {'real','finite','2d','nonempty','>=',0,'<=',opts.inputMax});
validateattributes(opts.GLow, {'numeric'}, {'real','finite','scalar','>=',0,'<',1});
validateattributes(opts.GHigh, {'numeric'}, {'real','finite','scalar','>',opts.GLow,'<=',1});
validateattributes(opts.Wmin, {'numeric'}, {'real','finite','scalar','>=',0,'<=',1});
debugLevel = validatestring(opts.debugLevel, {'off','maps'});

Y = double(Y) ./ double(opts.inputMax);
Kx = [-1 0 1; -2 0 2; -1 0 1] / 8;
Gx = filterShiftSum(Y, Kx, 'replicate');
Gy = filterShiftSum(Y, Kx.', 'replicate');
G = abs(Gx) + abs(Gy);
gLow = double(opts.GLow);
gHigh = double(opts.GHigh);
t = min(max((G - gLow) ./ (gHigh - gLow), 0), 1);
wMin = double(opts.Wmin);
W0 = wMin + (1 - wMin) .* mapNormalizedGradient(t, opts.mapping);

debug = struct();
if nargout > 1 && strcmp(debugLevel, 'maps')
    debug = struct('Gx', Gx, 'Gy', Gy, 'G', G, 't', t, 'W', W0);
end
end
