function [metrics,errorLSB,worst] = compareRGBV2(fx,fl,p)
%COMPARERGBV2 在各级物理量相同的单位下比较。误差方向为定点减浮点。
% 仅用于验证。浮点图像量均为归一化值，表中按 12 位码值标度比较。
bg = double(p.GScale);
sm = double(p.S(1));
sf = double(p.S(2));
tables = {
    stage("Y","LSB",double(fx.Y625)./625-4095.*fl.Y)
    stage("P","normalized",double(fx.P)./bg-(fl.Gx+fl.Gy))
    stage("Q","normalized",double(fx.Q)./bg-(fl.Gx-fl.Gy))
    stage("G","normalized",double(fx.J)./bg-fl.G)
    stage("W0","weight",1-49.*double(fx.U0)./2^20-fl.W0)
    stage("W_before_F15","weight",1-double(fx.S49)./2^20-fl.W)
    stage("W","weight",double(fx.Wq)./32768-fl.W)
    stage("AccMid","LSB",double(fx.AccMid)./sm-4095.*fl.MidLayer)
    stage("AccFine","LSB",double(fx.AccFine)./sf-4095.*fl.FineLayer)
    stage("MidIndex","LSB",double(fx.MidIndex).*(16384/sm)-4095.*fl.MidLayer)
    stage("FineIndex","LSB",double(fx.FineIndex).*(2048/sf)-4095.*fl.FineLayer)
    stage("MidD","LSB",double(fx.MidD_q7)./128-4095.*fl.MidD)
    stage("FineD","LSB",double(fx.FineD_q7)./128-4095.*fl.FineD)
    stage("PM","LSB",double(fx.PM)./256-4095.*fl.MidD_enh)
    stage("PF","LSB",double(fx.PF)./256-4095.*fl.Fine_enh_temp)
    stage("FT","LSB",double(fx.FT)./32-4095.*fl.Fine_enh_temp)
    stage("Pweight","LSB",double(fx.Pweight)./2^20-4095.*fl.Fine_enh)
    stage("Base8","LSB",double(fx.Base8)./256-4095.*(fl.img+fl.MidD_enh))
    stage("Pre20","LSB",double(fx.Pre20)./2^20-4095.*fl.RGB_pre)
    stage("Clip20","LSB",double(fx.Clip20)./2^20-4095.*fl.EnhRGB)
};
errorLSB = double(fx.out12)-4095.*fl.EnhRGB;
metrics = vertcat(tables{:},stage("out12","LSB",errorLSB));
[mx,index] = max(abs(errorLSB(:)));
[r,c,ch] = ind2sub(size(errorLSB),index);
worst = struct('maxAbs',mx,'row',r,'column',c,'channel',ch, ...
    'out12',fx.out12(index),'ref12',4095.*fl.EnhRGB(index),'errorLSB',errorLSB(index), ...
    'fixed',snapshotRGBV2(r,c,ch,fx),'float',snapshotRGBV2(r,c,ch,fl));
end

function t = stage(name,unit,e)
n = size(e,3);
channels = ["R";"G";"B"];
if n==1
    channels = "Shared";
end
v = reshape(e,[],n);
[maxAbs,idx] = max(abs(v),[],1);
[rr,cc] = ind2sub([size(e,1) size(e,2)],idx);
t = table(repmat(name,n,1),channels,repmat(unit,n,1),maxAbs.',mean(abs(v),1).', ...
    sqrt(mean(v.^2,1)).',mean(v,1).',rr.',cc.', ...
    'VariableNames',{'Stage','Channel','Unit','MaxAbs','MAE','RMSE','Bias','PixelRow','PixelColumn'});
end
