function [EnhRGB,s] = rgbFloatFusion(layers,W,gains)
%RGBFLOATFUSION 运算顺序与原浮点版一致。返回 [0, 8191/8192]，不取整。
MidD_enh = gains(1).*layers.MidD;
Fine_enh_temp = gains(2).*layers.FineD;
Fine_enh = Fine_enh_temp.*W;
RGB_pre = layers.img+MidD_enh+Fine_enh;
EnhRGB = min(max(RGB_pre,0),1-2^(-13));
if nargout>1
    s = struct('MidD_enh',MidD_enh,'Fine_enh_temp',Fine_enh_temp, ...
        'Fine_enh',Fine_enh,'RGB_pre',RGB_pre,'EnhRGB',EnhRGB);
end
end
