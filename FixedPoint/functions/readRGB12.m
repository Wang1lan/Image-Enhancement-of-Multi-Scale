function X12 = readRGB12(imgPath)
%READRGB12 uint8 按满量程扩位。uint16 限定为不左移的原生 RGB12。
[raw,map,alpha] = imread(imgPath);
assert(isempty(map) && isempty(alpha) && ndims(raw)==3 && size(raw,3)==3, ...
    'RGBV2:ImageType','请输入无透明通道的 RGB 图像。');
if isa(raw,'uint8')
    num = uint32(raw).*uint32(4095)+uint32(127);         % u20, <=1044352
    X12 = uint16(idivide(num,uint32(255),'floor'));      % u12, RN(4095*RGB8/255)
else
    validateattributes(raw,{'uint16'},{'nonempty','<=',4095},mfilename,'raw');
    X12 = raw;
end
end
