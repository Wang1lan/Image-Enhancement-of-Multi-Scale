function s = rgbFloatLayers(X12)
%RGBFLOATLAYERS 独立浮点基准。按原 demo_mainRGB.m 的有效参数重算原核和映射。
% 此函数及 rgbFloatWeight、rgbFloatFusion 只用于显示和验收。
s.img = double(X12)./4095;
ycc = comen_rgb2ycbcr_ft(s.img);
s.Y = ycc(:,:,1);
s.MidLayer = filterShiftSum(s.img,bandpassFilter_B(5,0.35,0.15),'replicate');
s.FineLayer = filterShiftSum(s.img,bandpassFilter_B(3,0.55,0.3),'replicate');
s.MidD = zeros(size(s.img));
s.FineD = zeros(size(s.img));
for ch = 1:3
    s.MidD(:,:,ch) = detailMapping(s.MidLayer(:,:,ch),1,0.1,2,0.004,0.025,1);
    s.FineD(:,:,ch) = detailMapping(s.FineLayer(:,:,ch),0.15,0.1,3,0.003,0.009,2);
end
end
