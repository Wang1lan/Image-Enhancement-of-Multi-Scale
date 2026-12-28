function y = roundShiftRGB_fx(x,n)
%ROUNDSHIFTRGB_FX 半码远离零。调用点只传 s34/14、s31/11 或 s21/3。
% 以上三种幅值均严格小于对应容器的有符号极限，abs 不会遇到 intmin。
assert((isa(x,'int64') || isa(x,'int32')) && isscalar(n) && n>=1 && n<=14, ...
    'RGBV2:RoundInput','有符号舍入要求 int32/int64 和 1..14 位移。');
neg = x < 0;                                          % u1
mag = uint64(abs(x));                                 % u33/u30/u20
bias = bitshift(uint64(1),n-1);                       % u14/u11/u3
v = bitshift(mag+bias,-n);                            % u19/u19/u17
assert(all(v(:)<=uint64(516444)),'RGBV2:RoundRange','舍入结果越界。');
y = int32(v);                                         % s20/s20/s18
y(neg) = -y(neg);                                     % s20 F7 或 s18 F5
end
