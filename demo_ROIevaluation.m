% clc;
clear;
close all;


% =========================================================================
% 读取RGB图像，绘制ROI，并计算平坦区的高频残差RMS与纹理区的梯度RMS
% =========================================================================

% 1. 读取图像 (请将 'your_image.jpg' 替换为你的实际图片路径)

projectDir = fileparts(mfilename('fullpath'));
imgPath = fullfile(projectDir, 'result/main', 'testImg_1_enh_20261209_110718_835.png');

if ~isfile(imgPath)
    error('找不到图像文件，请检查路径是否正确！');
end
img = imread(imgPath);
img_double = double(img); % 转为double防止计算溢出

% 2. BT.709 标准转换 RGB 到 YCbCr，提取 Y 通道
% Y = 0.2126 * R + 0.7152 * G + 0.0722 * B
Y = 0.2126 * img_double(:,:,1) + 0.7152 * img_double(:,:,2) + 0.0722 * img_double(:,:,3);

% 3. 预计算全局特征图
% 3.1 平坦区：计算 3x3 均值滤波与高频残差 R
mean_filter = fspecial('average', [3 3]);
Y_mean = imfilter(Y, mean_filter, 'replicate'); % 边界填充防止边缘效应
R = Y - Y_mean; % 高频残差

% 3.2 纹理区：计算 3x3 Sobel 梯度 (Gx, Gy) 及其平方和
sobel_x = [-1 0 1; -2 0 2; -1 0 1]; % 水平方向梯度算子
sobel_y = [-1 -2 -1; 0 0 0; 1 2 1]; % 垂直方向梯度算子
Gx = imfilter(Y, sobel_x, 'replicate');
Gy = imfilter(Y, sobel_y, 'replicate');
G_sq = Gx.^2 + Gy.^2; % 预先计算 Gx^2 + Gy^2，避免在循环中重复计算

% 4. 定义ROI数据 [x, y, width, height]
rois = [
    struct('name', '平坦-1', 'pos', [190, 235, 72, 72], 'type', '平坦');
    struct('name', '平坦-2', 'pos', [1110, 820, 85, 75], 'type', '平坦');
    struct('name', '平坦-3', 'pos', [368, 900, 72, 55], 'type', '平坦');
    struct('name', '平坦-4', 'pos', [1215, 755, 70, 65], 'type', '平坦');
    struct('name', '纹理-1', 'pos', [950, 366, 115, 105], 'type', '纹理');
    struct('name', '纹理-2', 'pos', [1065, 96, 100, 120], 'type', '纹理');
    struct('name', '纹理-3', 'pos', [610, 420, 80, 100], 'type', '纹理')
];

% 5. 创建图形窗口并显示图像
figure('Name', 'ROI 标注与特征统计', 'NumberTitle', 'off');
imshow(img);
hold on;

% 初始化用于存储统计值的数组
flat_rms_list = [];
texture_rms_list = [];

% 6. 遍历ROI进行绘制与计算
for i = 1:length(rois)
    roi_pos = rois(i).pos;
    roi_type = rois(i).type;
    roi_name = rois(i).name;
    
    % 获取ROI对应的矩阵索引 (MATLAB中 y 是行，x 是列)
    x = roi_pos(1);
    y = roi_pos(2);
    w = roi_pos(3);
    h = roi_pos(4);
    
    % 提取对应区域的矩阵块
    rows = y : y+h-1;
    cols = x : x+w-1;
    
    % --- 计算部分 ---
    if strcmp(roi_type, '平坦')
        color = 'b'; % 蓝色
        R_patch = R(rows, cols); % 提取高频残差块
        % 公式：sqrt( mean( R^2 ) )
        rms_val = sqrt(mean(R_patch(:).^2)); 
        flat_rms_list(end+1) = rms_val;
    else
        color = 'r'; % 红色
        G_sq_patch = G_sq(rows, cols); % 提取梯度平方和块
        % 公式：sqrt( mean( Gx^2 + Gy^2 ) )
        rms_val = sqrt(mean(G_sq_patch(:))); 
        texture_rms_list(end+1) = rms_val;
    end
    
    % --- 绘制部分 ---
    % 绘制矩形框
    rectangle('Position', roi_pos, 'EdgeColor', color, 'LineWidth', 2);
    
    % 计算文本标注位置
    text_x = x;
    text_y = y - 15; 
    if text_y < 20 % 防止太靠上被截断
        text_y = y + 20;
    end
    
    % 绘制文本 (将计算出的RMS值直接显示在图上，方便直观查看)
    label_str = sprintf('%s (%.1f)', roi_name, rms_val);
    text(text_x, text_y, label_str, 'Color', color, 'FontSize', 12, 'FontWeight', 'bold', 'VerticalAlignment', 'bottom');
end
hold off;

% 7. 命令行打印统计结果
fprintf('\n================ 统计结果 ================\n');
fprintf('结构支路g0=0.9\n');
fprintf('【平坦区域】高频残差 (High-Frequency Residual) RMS:\n');
for i = 1:length(flat_rms_list)
    fprintf('  - %s: %.4f\n', rois(i).name, flat_rms_list(i));
end
avg_flat_rms = mean(flat_rms_list);
fprintf('  >> 平坦区域平均 RMS: %.4f\n\n', avg_flat_rms);

fprintf('【纹理区域】Sobel 梯度 (Gradient) RMS:\n');
for i = 1:length(texture_rms_list)
    % 由于前4个是平坦区，纹理区的名字索引偏移了4
    fprintf('  - %s: %.4f\n', rois(i+4).name, texture_rms_list(i));
end
avg_texture_rms = mean(texture_rms_list);
fprintf('  >> 纹理区域平均 RMS: %.4f\n', avg_texture_rms);
fprintf('==========================================\n');