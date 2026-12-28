function [Dq,addr] = mapRGBDetail_fx(I,words)
%MAPRGBDETAIL_FX 第二版 480×27 ROM，覆盖完整幅值域。addr 从 0 开始。
assert(isa(I,'int32') && all(I(:)>=-524287 & I(:)<=524287) && ...
    isa(words,'uint32') && numel(words)==480,'RGBV2:ROMInput','查表输入或 ROM 尺寸错误。');
a = uint32(abs(I));                                      % u19, 0..524287
k = zeros(size(I),'int32');                              % u4, 0..13
for bit = 6:18
    k = k+int32(a>=bitshift(uint32(1),bit));             % u4, 最高置位序号减 5，最小为 0
end
b = bitshift(a,-k);                                      % u6, 0..63
addr = b+bitshift(uint32(k),5);                          % u9, 0..479
offset = a-bitshift(b,k);                                % u13, 0..8191
word = reshape(words(addr+uint32(1)),size(I));           % u27, MATLAB 地址加 1
y0 = bitshift(word,-10);                                 % u17 F7, <=89353
dy = bitand(word,uint32(1023));                          % u10 F7, <=933
bias = bitshift(bitshift(uint32(1),k),-1);               % u13, k=0 时为 0
num = dy.*offset+bias;                                   % u23, <=7646299
inc = bitshift(num,-k);                                  % u10 F7, k=0 时 offset=0
Dq = int32(y0+inc);                                      % u17 F7, <=90200
Dq(I<0) = -Dq(I<0);                                      % s18 F7，实际 ±89389/±66676
end
