function p = generateRGBV2Package()
%GENERATERGBV2PACKAGE 离线计算。S 固定为第二版两个最优尺度，不在帧内搜索。
root = fileparts(fileparts(mfilename('fullpath')));
data = fullfile(fileparts(root),'试验相关数据文件');
out = fullfile(root,'输出数据');
m = load(fullfile(data,'kernel_5_0.35_0.15.mat'),'kernelMid');
f = load(fullfile(data,'kernel_3_0.55_0.3.mat'),'kernelFine');
h = {rot90(m.kernelMid,2),rot90(f.kernelFine,2)};
p.version = 'demo_mainRGB V2 / 2026-12-17 / RGB12';
p.bandNames = 'Mid Fine';
p.S = uint32([2066281 231896]);
p.F = uint8([21 18]);
p.shift = p.F - uint8(7);
p.midCurve = [1 0.1 2 0.004 0.025 1];
p.fineCurve = [0.15 0.1 3 0.003 0.009 2];
p.gains = [2.5 3.5];
p.thresholds = [0.0019607843137254902 0.0057733333333333308];
p.Wmin = 0.15;
p.GScale = uint32(10237500);
p.GCap = uint32(1023750);
p.weightScale = uint32(32768);
p.regNames = 'MidGain2 FineGain2 L H K shiftCode';
p.regs = rgbV2Registers(p.gains(1),p.gains(2),p.thresholds(1),p.thresholds(2));
p.groupColumns = 'i j multiplicity q signedOdd leftShift Tbits productBits';
p.romColumns = 'y0 (17 bits) dy (10 bits)';
p.rom27Format = 'bits 26..10 = y0, 9..0 = dy; first row = address 0';
% 0..63 每段 1 码，此后每翻倍划分 32 段。末节点只作终点。
nodes = [0 cumsum([ones(1,64) repelem(2.^(1:13),32)])];
assert(numel(nodes)==481 && nodes(end)==524288);
p.nodeIndex = uint32(nodes);
tags = {'mid','fine'};
p.Qmax = zeros(1,2,'uint32');
p.Ek = zeros(1,2);
for n = 1:2
    tag = tags{n};
    S = double(p.S(n));
    r = double(p.shift(n));
    [q,groups] = quantizeKernel(h{n},S);
    p.([tag 'Coef']) = int32(q);
    p.([tag 'Groups']) = int32(groups);
    e = q./S - h{n};
    p.Ek(n) = 4095*max(sum(max(e(:),0)),sum(max(-e(:),0)));
    p.Qmax(n) = uint32(round(4095*sum(q(q>0))/2^r));
    % 把 2^F/S 补偿并入查表横坐标。输出为有符号细节的非负半轴 F7。
    c = p.([tag 'Curve']);
    x = nodes(:).*2^r./S;
    u = 4095*c(4);
    v = 4095*c(5);
    s = x.^c(6)./(x.^c(6)+u^c(6));
    y = round(128.*x.*(c(2)+(c(1)-c(2)+c(3).*s).*v./(x+v)));
    assert(y(1)==0 && max(y)<2^17 && all(diff(y)>=0 & diff(y)<2^10));
    rom = uint32([y(1:end-1) diff(y)]);
    p.([tag 'ROM']) = rom;
    p.([tag 'ROM27']) = bitor(bitshift(rom(:,1),10),rom(:,2)).';
end
assert(all(p.Ek<=[0.013286 0.025145]),'RGBV2:KernelError','原核量化误差超过第二版预算。');
reference = load(fullfile(out,'demo_mainRGB_V2_params.mat'));
verifyRGBV2Package(p,reference);
% 仅在全部数值校验成功后保存，原始基准包保留。
save(fullfile(out,'demo_mainRGB_V2_generated.mat'),'-struct','p');
end

function [q,g] = quantizeKernel(h,S)
radius = (size(h,1)-1)/2;
[x,y] = meshgrid(-radius:radius);
outer = max(abs(x),abs(y));
inner = min(abs(x),abs(y));
q = zeros(size(h));
g = zeros(radius*(radius+3)/2,8);
row = 0;
for i = 1:radius
    for j = 0:i
        mask = outer==i & inner==j;
        m = nnz(mask);
        c = round(S*mean(h(mask)));
        assert(c~=0 && (m==4 || m==8));
        q(mask) = c;
        odd = c;
        t = 0;
        while mod(odd,2)==0
            odd = odd/2;
            t = t+1;
        end
        row = row+1;
        bits = 1+ceil(log2(4095*m.*[1 abs(c)]+1));
        g(row,:) = [i j m c odd t bits];
    end
end
q(radius+1,radius+1) = -sum(q(:));
assert(sum(q(:))==0 && isequal(q,rot90(q)) && all(g(:,4)==g(:,5).*2.^g(:,6)));
end
