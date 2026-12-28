function [K,A] = rgbV2Slope(d)
%RGBV2SLOPE 由合法整数间隔求斜率和移位量，可向量化穷举。只用于配置端。
assert(isa(d,'uint32') && ~isempty(d) && all(d(:)>=uint32(30712) & d(:)<=uint32(1023750)), ...
    'RGBV2:Interval','d 必须在 30712..1023750。');
A = repmat(uint32(17),size(d));                    % u5, floor(log2(d))+3
for n = 15:19
    A = A + uint32(d >= bitshift(uint32(1),n));    % u5, 17..22
end
d64 = uint64(d);
scaled = bitshift(uint64(17),int32(A)+int32(20)); % u47, <=74766790688768
bias = uint64(490).*d64;                           % u29, <=501637500
num = scaled + bias;                               % u47, <=74767292326268
den = uint64(980).*d64;                            % u30, <=1003275000
K = uint32(idivide(num,den,'floor'));              % u18, 72758..145517
end
