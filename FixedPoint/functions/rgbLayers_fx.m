function s = rgbLayers_fx(X12,p)
%RGBLAYERS_FX 带通与映射只取决于输入及固定核表，可供不同帧配置复用。
[s.AccMid,s.AccFine] = bandpassRGB_fx(X12,p);
s.MidIndex = roundShiftRGB_fx(s.AccMid,int32(p.shift(1)));   % s20, ±516444
s.FineIndex = roundShiftRGB_fx(s.AccFine,int32(p.shift(2))); % s20, ±463679
assert(all(abs(s.MidIndex(:))<=int32(p.Qmax(1))) && ...
    all(abs(s.FineIndex(:))<=int32(p.Qmax(2))),'RGBV2:Index','带通索引越界。');
s.MidD_q7 = mapRGBDetail_fx(s.MidIndex,p.midROM27);          % s18 F7, ±89389
s.FineD_q7 = mapRGBDetail_fx(s.FineIndex,p.fineROM27);       % s18 F7, ±66676
end
