%% demo_inspectCurve.m
% 调用 detailMapping.m，观察低中频和中高频非线性映射曲线。
% 修改下方参数后重新运行即可，无需加载图像或 MAT 文件。
% 请将本脚本和 detailMapping.m 放在同一目录，或将函数目录加入 MATLAB 路径。

clear;
clc;

%% 1. 低中频结构映射参数（可调整）
g0_low    = 1.0;
g_inf_low = 0.1;
B_low     = 2.0;
T1_low    = 0.004;
T2_low    = 0.025;
p_low     = 1;

%% 2. 中高频纹理映射参数（可调整）
g0_high    = 0.15;
g_inf_high = 0.1;
B_high     = 3.0;
T1_high    = 0.003;
T2_high    = 0.009;
p_high     = 2;

%% 3. 曲线显示参数（可调整）
xMax = 0.05;         % 输入细节范围 [-xMax, xMax]；可改为 0.01 0.05或 0.5
numSamples = 10001;  % 采样点数，推荐奇数以包含零点
showGain = true;     % true：同时显示增益曲线；false：仅显示实际映射曲线

validateattributes(xMax, {'numeric'}, {'real','finite','scalar','positive'});
validateattributes(numSamples, {'numeric'}, {'real','finite','scalar','integer','>=',3});
x = linspace(-xMax, xMax, numSamples);

% 优先确保同目录下的函数可以被调用。
scriptDir = fileparts(mfilename('fullpath'));
addpath(fullfile(scriptDir, 'functions'));

%% 4. 直接调用映射函数（不重复编写映射公式）
[y_low, gain_low] = detailMapping( ...
    x, g0_low, g_inf_low, B_low, T1_low, T2_low, p_low);

[y_high, gain_high] = detailMapping( ...
    x, g0_high, g_inf_high, B_high, T1_high, T2_high, p_high);

%% 5. 绘制实际细节映射曲线 F(d)
figure('Name', 'Nonlinear Detail Mapping', 'NumberTitle', 'off', ...
    'Color', 'w');

if showGain
    subplot(1, 2, 1);
end

plot(x, y_low, 'b-', 'LineWidth', 1.8); hold on;
plot(x, y_high, 'r-', 'LineWidth', 1.8);
plot(x, x, 'k--', 'LineWidth', 1.2);  % y = x 参考虚线
hold off;
grid on;
box on;
axis equal;  % 横纵轴采用相同尺度，便于与 y=x 比较
xlim([-xMax, xMax]);
xlabel('Input detail d');
ylabel('Mapped detail F(d)');
title('Detail mapping curves');
legend('Low-mid frequency', 'Mid-high frequency', 'y = x', ...
    'Location', 'best');

%% 6. 绘制幅值相关增益曲线 g(|d|)（可选）
% 此处横轴为非负细节幅值，参考虚线为 g=1，而不是 y=x。
% 使用函数直接返回的 gain_map，避免在 d=0 时出现 0/0。
if showGain
    subplot(1, 2, 2);
    a = linspace(0, xMax, numSamples);
    [~, gain_low_pos] = detailMapping( ...
        a, g0_low, g_inf_low, B_low, T1_low, T2_low, p_low);
    [~, gain_high_pos] = detailMapping( ...
        a, g0_high, g_inf_high, B_high, T1_high, T2_high, p_high);

    plot(a, gain_low_pos, 'b-', 'LineWidth', 1.8); hold on;
    plot(a, gain_high_pos, 'r-', 'LineWidth', 1.8);
    plot(a, ones(size(a)), 'k--', 'LineWidth', 1.2); % 单位增益
    hold off;
    grid on;
    box on;
    xlim([0, xMax]);
    xlabel('Input detail magnitude |d|');
    ylabel('Gain g(|d|)');
    title('Gain curves');
    legend('Low-mid frequency', 'Mid-high frequency', 'g = 1', ...
        'Location', 'best');
end
