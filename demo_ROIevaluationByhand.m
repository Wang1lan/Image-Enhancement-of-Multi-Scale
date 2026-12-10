% =========================================================================
% 交互式ROI框选与特征统计 (适配 MATLAB 2025b)
% 功能：手动框选3个平坦区、3个纹理区，计算Y通道高频残差RMS和梯度RMS。
% 特性：支持ROI坐标复用开关。
% =========================================================================

% clc; 
clearvars -except cached_rois;
close all;

%% --- 1. 用户配置区 ---

% 【复用开关】：设为 true 时，若当前工作区存在上一次的坐标，则直接复用；
%               设为 false 时，每次运行都会强制重新框选。
REUSE_ROI = true; 

% 图像路径 (请替换为你的图片)
projectDir = fileparts(mfilename('fullpath'));
imgPath = fullfile(projectDir, 'result/main', 'OlymTestImg_1_enh_20261209_144522_136.png');

if ~isfile(imgPath)
    error('找不到图像文件，请检查路径是否正确！');
end
img = imread(imgPath);
img_double = double(img); 
imageSizeXY = [size(img, 2), size(img, 1)];

%% --- 2. 获取 ROI 坐标 (手动框选 或 复用) ---

roi_types = {'平坦', '平坦', '平坦', '纹理', '纹理', '纹理'};
roi_names = {'平坦-1', '平坦-2', '平坦-3', '纹理-1', '纹理-2', '纹理-3'};
if REUSE_ROI && exist('cached_rois', 'var') && validCachedRois(cached_rois, roi_types, imageSizeXY)
    disp('【提示】直接使用上次框选的 6 个 ROI。');
else
    disp('【提示】请依次框选 6 个区域，调整后双击框内确认。');
    
    % 创建交互窗口
    fig_sel = figure('Name', '手动标定 ROI', 'NumberTitle', 'off', 'WindowState', 'maximized');
    imshow(img);
    
    % 全部确认后再更新缓存，中途取消时保留上一次完整框选。
    selected_rois = struct('name', {}, 'pos', {}, 'type', {});
    
    i = 1;
    while i <= numel(roi_types)
        % 设置窗口标题提示用户
        title(sprintf('请框选第 %d/6 个区域：【%s】，调整后双击确认', i, roi_names{i}), 'FontSize', 14, 'Color', 'black');
        
        % 根据类别设置默认框选颜色
        if strcmp(roi_types{i}, '平坦')
            rect_color = 'b'; % 蓝
        else
            rect_color = 'r'; % 红
        end
        
        % 交互式画框 (等待用户画完并双击确认)
        h_rect = drawrectangle('Color', rect_color, 'LineWidth', 2, ...
            'DrawingArea', [0.5 0.5 imageSizeXY]);
        if isvalid(h_rect) && ~isempty(h_rect.Position)
            wait(h_rect);
        end
        if ~isvalid(h_rect) || isempty(h_rect.Position)
            if isgraphics(fig_sel), close(fig_sel); end
            disp('【提示】已取消本次框选。');
            return;
        end
        pos = h_rect.Position;
        delete(h_rect);

        % 取左闭右开、上闭下开范围内的像素中心，宽高以像素个数计。
        first = max([1 1], ceil(pos(1:2)));
        last = min(imageSizeXY, ceil(pos(1:2) + pos(3:4)) - 1);
        if any(last < first)
            disp('【提示】框内没有像素中心，请重新框选当前区域。');
            continue;
        end
        selected_rois(i) = struct('name', roi_names{i}, ...
            'pos', [first, last - first + 1], 'type', roi_types{i});
        i = i + 1;
    end
    cached_rois = selected_rois;
    close(fig_sel); % 关闭交互窗口
    disp('【提示】框选完成，开始计算...');
end

% 将历史坐标分配给当前变量以供后续使用
rois = cached_rois;

%% --- 3. 图像处理计算 ---

% 3.1 BT.709 标准转换 RGB 到 YCbCr，提取 Y 通道
Y = 0.2126 * img_double(:,:,1) + 0.7152 * img_double(:,:,2) + 0.0722 * img_double(:,:,3);

% 3.2 平坦区：计算 3x3 均值滤波与高频残差 R
mean_filter = fspecial('average', [3 3]);
Y_mean = imfilter(Y, mean_filter, 'replicate'); 
R = Y - Y_mean; 

% 3.3 纹理区：计算 3x3 Sobel 梯度 (Gx, Gy) 及其平方和
sobel_x = [-1 0 1; -2 0 2; -1 0 1]; 
sobel_y = [-1 -2 -1; 0 0 0; 1 2 1]; 
Gx = imfilter(Y, sobel_x, 'replicate');
Gy = imfilter(Y, sobel_y, 'replicate');
G_sq = Gx.^2 + Gy.^2; 

%% --- 4. 遍历ROI进行绘制与计算 ---

figure('Name', 'ROI 标注与特征统计', 'NumberTitle', 'off');
imshow(img);
hold on;

flat_rms_list = [];
texture_rms_list = [];

for i = 1:length(rois)
    roi_pos = rois(i).pos;
    roi_type = rois(i).type;
    roi_name = rois(i).name;
    
    % 获取索引 (MATLAB y 是行，x 是列)
    x = roi_pos(1); y = roi_pos(2); w = roi_pos(3); h = roi_pos(4);
    
    rows = y : y+h-1; cols = x : x+w-1;
    
    if strcmp(roi_type, '平坦')
        color = 'b';
        R_patch = R(rows, cols);
        rms_val = sqrt(mean(R_patch(:).^2)); 
        flat_rms_list(end+1) = rms_val; %#ok<SAGROW>
    else
        color = 'r';
        G_sq_patch = G_sq(rows, cols);
        rms_val = sqrt(mean(G_sq_patch(:))); 
        texture_rms_list(end+1) = rms_val; %#ok<SAGROW>
    end
    
    % 绘制静态框
    rectangle('Position', [x-0.5, y-0.5, w, h], 'EdgeColor', color, 'LineWidth', 2);
    
    % 绘制文本标注
    text_x = x;
    text_y = y - 15; 
    if text_y < 20 
        text_y = y + 20;
    end
    label_str = sprintf('%s (%.2f)', roi_name, rms_val);
    text(text_x, text_y, label_str, 'Color', color, 'FontSize', 12, 'FontWeight', 'bold', 'VerticalAlignment', 'bottom');
end
hold off;

%% --- 5. 命令行打印统计结果 ---
fprintf('\n================ 统计结果 ================\n');
fprintf('【平坦区域】高频残差 (High-Frequency Residual) RMS:\n');
for i = 1:length(flat_rms_list)
    fprintf('  - %s: %.4f\n', rois(i).name, flat_rms_list(i));
end
fprintf('  >> 平坦区域平均 RMS: %.4f\n\n', mean(flat_rms_list));

fprintf('【纹理区域】Sobel 梯度 (Gradient) RMS:\n');
for i = 1:length(texture_rms_list)
    fprintf('  - %s: %.4f\n', rois(i+3).name, texture_rms_list(i));
end
fprintf('  >> 纹理区域平均 RMS: %.4f\n', mean(texture_rms_list));
fprintf('==========================================\n');

% 清理临时变量 (保留 cached_rois 以供下次运行复用)
clear Y Y_mean R Gx Gy G_sq img_double G_sq_patch R_patch;

function valid = validCachedRois(rois, types, imageSizeXY)
% 检查每个缓存框的类别和像素范围，避免换图后统计到空区域。
valid = isstruct(rois) && numel(rois) == numel(types) && ...
    all(isfield(rois, {'name','pos','type'})) && isequal({rois.type}, types);
if ~valid, return; end
for k = 1:numel(rois)
    pos = rois(k).pos;
    valid = isnumeric(pos) && isequal(size(pos), [1 4]) && ...
        all(pos >= 1 & pos == fix(pos)) && all(pos(1:2) + pos(3:4) - 1 <= imageSizeXY);
    if ~valid, return; end
end
end
