clc;
clear;
close all;

projectDir = fileparts(mfilename('fullpath'));
addpath(fullfile(projectDir, 'functions'));
savepath = fullfile(projectDir, 'result/inspectDetail');

imgPath = fullfile(projectDir, 'testImg/testImg_1.jpg');

img = im2double(imread(imgPath));
Ycc = comen_rgb2ycbcr_ft(img);
Y = Ycc(:,:,1);

bp = [4, 0.55, 0.3];
kernel = bandpassFilter_B(bp(1), bp(2), bp(3));

Y_detail = filterShiftSum(Y, kernel, 'replicate');

% C_p = [1.0, 0.1, 2.0, 0.004, 0.025, 1]; % 低频结构轮廓
C_p = [0.15,0.1, 3.0, 0.003, 0.009, 2]; % 高频细节纹理
[Y_detail_map, ~] = detailMapping(Y_detail, C_p(1), C_p(2), C_p(3), C_p(4), C_p(5), C_p(6));

figure(1), 
subplot(121), imshow(Y_detail, []), title('Y-detail');
subplot(122), imshow(Y_detail_map, []), title('Y-detail after map');

Y_enh = Y + Y_detail_map;
figure(2), 
subplot(121), imshow(Y), title('Y');
subplot(122), imshow(Y_enh), title('Y-enh'); 

Ycc_enh = Ycc;
Ycc_enh(:,:,1) = min(max(Y_enh, 0), 1);
RGB_enh = comen_ycbcr2rgb_ft(Ycc_enh);
figure(3), 
subplot(121), imshow(img), title('img');
subplot(122), imshow(RGB_enh), title('RGB-enh'); 

%{
saveName = ['inspectDetail_', num2str(bp(1)), '_', num2str(bp(2)), '_', ...
            num2str(bp(3)), '_', num2str(C_p(1)), '_', ...
            num2str(C_p(2)), '_', num2str(C_p(3)), '_', num2str(C_p(4)), ...
            '_', num2str(C_p(5)), '_', num2str(C_p(6)), '.png'];
imwrite(RGB_enh, fullfile(savepath, saveName));
%}

