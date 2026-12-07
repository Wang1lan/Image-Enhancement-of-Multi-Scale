function detailOut = mapDetailS(detailIn, a, width, mode)
%MAPDETAIL 对有符号图像细节层进行 S 型或反 S 型点映射。
%
%   detailOut = mapDetail(detailIn, a, width, mode)
%
%   detailIn : 原始有符号细节层（实数数组，通常由带通滤波得到）。
%   a        : 形状参数，a > 0；越大，非线性程度越强。
%   width    : 映射区间总宽度，0 < width <= 1（沿用 mapLayer 限制）。
%   mode     : 's' 或 'inverseS'（也支持对应的 string 标量）。
%   detailOut: 映射后的细节层，double 类型，尺寸与输入一致。
%
%   仅对 abs(detailIn) < width/2 的元素进行映射，其他元素保持原值。
%   映射以 0 为中心，保留细节的正负号，不进行归一化或幅值裁剪。
%
%   示例：
%       detailS = mapDetail(detailIn, 7.6, 0.75, 's');
%       detailI = mapDetail(detailIn, 7.6, 0.75, 'inverseS');

    validateattributes(detailIn, {'numeric'}, {'real', 'finite'}, ...
        mfilename, 'detailIn', 1);
    validateattributes(a, {'numeric'}, {'scalar', 'real', 'finite', 'positive'}, ...
        mfilename, 'a', 2);
    validateattributes(width, {'numeric'}, ...
        {'scalar', 'real', 'finite', 'positive', '<=', 1}, ...
        mfilename, 'width', 3);

    if isstring(mode) && isscalar(mode)
        mode = char(mode);
    end
    if ~ischar(mode) || ~isrow(mode) || ...
            ~(strcmp(mode, 's') || strcmp(mode, 'inverseS'))
        error('mapDetail:InvalidMode', 'mode must be ''s'' or ''inverseS''.');
    end

    % 统一使用 double 浮点运算，避免整数输入引起映射结果截断。
    detailOut = double(detailIn);
    a = double(a);
    width = double(width);

    half = width / 2;
    scale = tanh(a * width / 4);

    % 非线性程度极小时，两种映射均退化为恒等映射。
    if scale <= eps
        return;
    elseif scale == 1
        warning('mapDetail:CurveSaturation', ...
            'a*width is too large; tanh has saturated in double precision.');
    end

    % 区间外（含端点）保持原始细节值。
    inside = abs(detailOut) < half;
    x = detailOut(inside);

    switch mode
        case 's'
            detailOut(inside) = half .* (tanh(a .* x ./ 2) ./ scale);

        case 'inverseS'
            argument = (x ./ half) .* scale;
            % 防止 atanh 的输入达到 +/-1，产生 Inf。
            limit = 1 - eps(1)/2;
            argument = min(max(argument, -limit), limit);
            detailOut(inside) = atanh(argument) .* (2 / a);
    end
end
