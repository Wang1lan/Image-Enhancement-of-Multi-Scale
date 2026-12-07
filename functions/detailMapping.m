function [detail_out, gain_map] = detailMapping(detail, g0, g_inf, B, T1, T2, p)
%DETAILMAPPING 低中频结构/中高频纹理的统一非线性细节映射（浮点）。
%
% 调用方式：
%   [detail_out, gain_map] = detailMapping(detail, g0, g_inf, B, T1, T2, p);
%
% 输入：
%   detail - 二维有符号细节层，保留带通滤波后的原始幅值
%   g0     - 零幅值处的初始增益
%   g_inf  - 大幅值处的渐近增益
%   B      - 中等幅值细节的额外增益强度（非峰值增益）
%   T1     - 小幅值增益提升的特征阈值，与 detail 同量纲
%   T2     - 大幅值增益衰减的特征阈值，与 detail 同量纲
%   p      - 提升曲线形态参数（结构层推荐 1，纹理层推荐 2）
%
% 输出：
%   detail_out - 映射后的有符号细节层（double）
%   gain_map   - 每个像素对应的非线性增益（double，可选输出）
%
% 映射公式：
%   a = abs(detail);
%   S = a.^p ./ (a.^p + T1^p);
%   R = T2 ./ (a + T2);
%   gain_map = g_inf + (g0 - g_inf + B .* S) .* R;
%   detail_out = detail .* gain_map;
%
% 参数约束：g0 >= g_inf >= 0, B >= 0, T1 > 0, T2 > 0, p > 0。
% 在上述约束下，映射后的细节绝对值关于输入幅值单调非减。
%
% 初始参数示例（适用于此前归一化亮度提取的细节层）：
%   D_low_map  = detailMapping(D_low,  1.0, 0.1, 2.0, 0.004, 0.025, 1);
%   D_high_map = detailMapping(D_high, 0.15,0.1, 3.0, 0.003, 0.009, 2);
%
% 注意：本函数不重新归一化细节层，不进行截断，不乘全局增益或
% 自适应空间权重，也不与原图融合。上述操作由主函数负责。

    narginchk(7, 7);
    validateattributes(detail, {'numeric'}, ...
        {'real', 'finite', 'nonempty', '2d'}, mfilename, 'detail', 1);
    validateattributes(g0, {'numeric'}, ...
        {'real', 'finite', 'scalar', 'nonnegative'}, mfilename, 'g0', 2);
    validateattributes(g_inf, {'numeric'}, ...
        {'real', 'finite', 'scalar', 'nonnegative'}, mfilename, 'g_inf', 3);
    validateattributes(B, {'numeric'}, ...
        {'real', 'finite', 'scalar', 'nonnegative'}, mfilename, 'B', 4);
    validateattributes(T1, {'numeric'}, ...
        {'real', 'finite', 'scalar', 'positive'}, mfilename, 'T1', 5);
    validateattributes(T2, {'numeric'}, ...
        {'real', 'finite', 'scalar', 'positive'}, mfilename, 'T2', 6);
    validateattributes(p, {'numeric'}, ...
        {'real', 'finite', 'scalar', 'positive'}, mfilename, 'p', 7);

    % 统一采用 double 浮点计算，避免整数运算或类型混用。
    detail = double(detail);
    g0 = double(g0);
    g_inf = double(g_inf);
    B = double(B);
    T1 = double(T1);
    T2 = double(T2);
    p = double(p);

    if g0 < g_inf
        error('detailMapping:InvalidGainRange', 'g0 must be >= g_inf.');
    end

    % 1. 计算细节幅值。
    a = abs(detail);

    % 2. 小幅值提升函数 S。
    % 等价于 a.^p ./ (a.^p + T1^p)，使用不超过 1 的比值计算，
    % 降低调整 p、T1 时幂运算溢出或分子分母同时下溢的风险。
    S = zeros(size(a));
    idx = (a <= T1);
    r = (a(idx) ./ T1).^p;
    S(idx) = r ./ (1 + r);
    r = (T1 ./ a(~idx)).^p;
    S(~idx) = 1 ./ (1 + r);

    % 3. 大幅值衰减函数 R。
    R = T2 ./ (a + T2);

    % 4. 非线性增益映射。
    gain_map = g_inf + (g0 - g_inf + B .* S) .* R;

    % 5. 将增益作用于原始有符号细节，保留正负极性。
    detail_out = detail .* gain_map;
end
