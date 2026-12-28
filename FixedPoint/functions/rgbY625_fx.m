function Y625 = rgbY625_fx(X12)
%RGBY625_FX u12 RGB -> u22 亮度分子。保留 RN((1063R+3576G+361B)/8)。
r = X12(:,:,1);
g = X12(:,:,2);
b = X12(:,:,3);
r8 = bitshift(r,3);                                      % u15, <=32760
r7 = r8-r;                                               % u15, <=28665
corrNum = r7+b+uint16(4);                                % u15, <=32764
corr = bitshift(corrNum,-3);                             % u12, <=4095
yr = uint32(132).*uint32(r);                             % u20, <=540540
yg = uint32(447).*uint32(g);                             % u21, <=1830465
yb = uint32(45).*uint32(b);                              % u18, <=184275
rb = yr+yb;                                              % u20, <=724815
base = rb+yg;                                            % u22, <=2555280
Y625 = base+uint32(corr);                                % u22, <=2559375
end
