function s = rgbGradient_fx(X12)
%RGBGRADIENT_FX 对每一帧原图只计算一次 Y625 和未映射梯度。
s.Y625 = rgbY625_fx(X12);                                % u22, 0..2559375
y = int32(padarray(s.Y625,[1 1],'replicate','both'));    % 转有符号后再相减
r = 2:size(y,1)-1;
c = 2:size(y,2)-1;
dx = y(r,c-1)-y(r,c+1);                                 % s23, ±2559375
dy = y(r-1,c)-y(r+1,c);                                 % s23, ±2559375
d1 = y(r-1,c-1)-y(r+1,c+1);                             % s23
d2 = y(r+1,c-1)-y(r-1,c+1);                             % s23
s.P = (dx+dy)+d1;                                       % s24, ±5118750 -> ±7678125
s.Q = (dx-dy)+d2;                                       % s24, ±5118750 -> ±7678125
s.J = uint32(max(abs(s.P),abs(s.Q)));                   % u23, <=7678125
s.Jc = min(s.J,uint32(1023750));                        % u20, 先比较再饱和
end
