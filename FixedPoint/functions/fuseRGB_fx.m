function [out12,s] = fuseRGB_fx(X12,MidD_q7,FineD_q7,Wq,regs)
%FUSERGB_FX 三通道共用 Wq。两路加入原图后才执行一次限幅。
PM = MidD_q7.*int32(regs(1));                           % s21 F8, ±715112
PF = FineD_q7.*int32(regs(2));                          % s21 F8, ±533408
FT = roundShiftRGB_fx(PF,3);                            % s18 F5, ±66676
Pweight = int64(FT).*int64(Wq);                         % s33 F20, ±2184839168
X8 = bitshift(int32(X12),8);                            % u20 F8, 0..1048320
Base8 = X8+PM;                                          % s22 F8, -715112..1763432
base20 = bitshift(int64(Base8),12);                     % s34 F20, -2929098752..7223017472
Pre20 = base20+Pweight;                                 % s35 F20, -5113937920..9407856640
Clip20 = uint32(min(max(Pre20,int64(0)),int64(4293394560))); % u32 F20
rounded = bitshift(Clip20+uint32(524288),-20);           % u32 <=4293918848 -> u12
out12 = uint16(min(rounded,uint32(4095)));               % u12
if nargout>1
    s = struct('PM',PM,'PF',PF,'FT',FT,'Pweight',Pweight,'Base8',Base8, ...
        'Pre20',Pre20,'Clip20',Clip20,'out12',out12);
end
end
