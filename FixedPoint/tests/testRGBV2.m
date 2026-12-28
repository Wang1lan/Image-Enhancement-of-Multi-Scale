function tests = testRGBV2
%TESTRGBV2 数学基准、位宽边界与原工程浮点参考。
tests = functiontests(localfunctions);
end

function setupOnce(t)
root = fileparts(fileparts(mfilename('fullpath')));
t.applyFixture(matlab.unittest.fixtures.PathFixture(root));
t.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root,'functions')));
t.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(fileparts(root),'functions')));
t.TestData.root = root;
t.TestData.p = prepareRGBV2Params();
end

function testParameterPackage(t)
p = t.TestData.p;
ref = load(fullfile(t.TestData.root,'输出数据','demo_mainRGB_V2_params.mat'));
verifyRGBV2Package(p,ref);
t.verifyEqual(p.regs,uint32([5 7 20074 59104 122170 1]));
t.verifyEqual(p.Qmax,uint32([516444 463679]));
t.verifyLessThanOrEqual(p.Ek,[0.013286 0.025145]);
for tag = ["mid" "fine"]
    q = double(p.(tag+"Coef"));
    g = double(p.(tag+"Groups"));
    t.verifyEqual(sum(q(:)),0);
    t.verifyEqual(g(:,4),g(:,5).*2.^g(:,6));
    t.verifyEqual(mod(g(:,5),2),ones(size(g,1),1));
    t.verifyEqual(g(:,8),1+ceil(log2(4095.*g(:,3).*abs(g(:,4))+1)));
    t.verifyEqual(q,rot90(q));
    rom = p.(tag+"ROM");
    words = p.(tag+"ROM27");
    t.verifyEqual(bitshift(words(:),-10),rom(:,1));
    t.verifyEqual(bitand(words(:),uint32(1023)),rom(:,2));
    t.verifyEqual(diff(rom(:,1)),rom(1:end-1,2));
end
end

function testRegisters(t)
pairs = [0 0.003; 0.097 0.1; 0 0.1; 0.002 0.005];
expected = uint32([0 30713 77627 0; 993038 1023750 77629 0; ...
    0 1023750 74523 5; 20475 51188 77627 0]);
for k = 1:4
    regs = rgbV2Registers(0,4,pairs(k,1),pairs(k,2));
    t.verifyEqual(regs,[uint32([0 8]) expected(k,:)]);
end
end

function testAllIntervals(t)
d = 30712:1023750;
[K,A] = rgbV2Slope(uint32(d));
a = floor(log2(d))+3;
expected = floor((17.*2.^(20+a)+490.*d)./(980.*d));
t.verifyEqual(A,uint32(a));
t.verifyEqual(K,uint32(expected));
t.verifyEqual([min(K) max(K)],uint32([72758 145517]));
num = d.*double(K)+2.^(a-1);
t.verifyLessThanOrEqual(max(num),76295251952);
u = floor(num./2.^a);
t.verifyLessThanOrEqual(max(u),18190);
t.verifyGreaterThanOrEqual(min(32768-floor((49.*u+16)./32)),4915);
end

function testBothROMsAllCodes(t)
p = t.TestData.p;
a = 0:524287;
nodes = double(p.nodeIndex);
% 用不等长区间独立生成地址和斜率，避开在线最高置位与移位方法。
address = repelem(0:479,diff(nodes));
len = nodes(address+2)-nodes(address+1);
for tag = ["mid" "fine"]
    rom = double(p.(tag+"ROM"));
    words = p.(tag+"ROM27");
    exact = rom(address+1,1).'+rom(address+1,2).'.*(a-nodes(address+1))./len;
    [y,addr] = mapRGBDetail_fx(int32(a),words);
    t.verifyEqual(addr,uint32(address));
    t.verifyEqual(y,int32(round(exact)));
    t.verifyEqual(mapRGBDetail_fx(-int32(a),words),-y);
end
end

function testAllLumaRemainders(t)
% 分块穷举 4096² 组 R/B。G 项独立且系数正好是 8 的整数倍。
for base = 0:128:4095
    [R,B] = meshgrid(uint16(0:4095),uint16(base:base+127));
    G = bitxor(R,B);
    X = cat(3,R,G,B);
    N = 1063.*double(R)+3576.*double(G)+361.*double(B);
    t.assertEqual(rgbY625_fx(X),uint32(floor((N+4)./8)));
end
v = reshape(uint16(0:4095),64,64);
t.verifyEqual(rgbY625_fx(repmat(v,1,1,3)),uint32(v).*uint32(625));
end

function testReachableErrorBudget(t)
% 复核文档 6.2 的数值上界。固定索引对应一个浮点输入区间，曲线单调，
% 只需取两端点。单元测试采用 double，区别于文档的有理数证明。
p = t.TestData.p;
kernelBound = [0.013286 0.025145];
rom = {p.midROM27,p.fineROM27};
curve = {p.midCurve,p.fineCurve};
peak = zeros(1,2);
for k = 1:2
    a = 0:double(p.Qmax(k));
    step = 2^double(p.shift(k))/double(p.S(k));
    lo = (a-0.5).*step-kernelBound(k);
    hi = (a+0.5).*step+kernelBound(k);
    c = num2cell(curve{k});
    low = 4095.*detailMapping(lo./4095,c{:});
    high = 4095.*detailMapping(hi./4095,c{:});
    y = double(mapRGBDetail_fx(int32(a),rom{k}));
    if k==1
        peak(k) = 4*max(max(abs(y./128-low),abs(y./128-high)));
    else
        for gain = 0:8
            v = round(y.*gain./8)./32;
            bound = max(abs(v-low.*gain./2),abs(v-high.*gain./2))+v.*0.000131;
            peak(k) = max(peak(k),max(bound));
        end
    end
end
t.verifyLessThanOrEqual(peak,[0.164 0.312]);
t.verifyLessThanOrEqual(sum(peak)+0.5,0.976);
end

function testInputAndOutputTypes(t)
p = t.TestData.p;
for i = 1:2
    [x,label] = rgbV2Cases(i,p);
    raw = imread(fullfile(fileparts(t.TestData.root),'testImg',label+".jpg"));
    t.verifyEqual(x,uint16(round(4095.*double(raw)./255)));
end
X = rgbV2Cases(17,p);
[out,s] = enhanceRGB_fx(X,p);
t.verifyClass(out,'uint16');
t.verifyTrue(all(structfun(@isinteger,s)));
t.verifyTrue(all(out(:)<=4095));
t.verifyEqual(out,enhanceRGB_fx(X,p));
end

function testSobelVertices(t)
% 512 个 3×3 顶点横向拼接，取各窗口中心，另核对所有图边界。
x = reshape(uint16(dec2bin(0:511,9).'-'0'),3,[]).*uint16(4095);
g = rgbGradient_fx(repmat(x,1,1,3));
Kx = [-1 0 1;-2 0 2;-1 0 1];
gx = filterShiftSum(double(g.Y625),Kx,'replicate');
gy = filterShiftSum(double(g.Y625),Kx.','replicate');
t.verifyEqual(double(g.P).*2,gx+gy);
t.verifyEqual(double(g.Q).*2,gx-gy);
t.verifyEqual(double(g.J).*2,abs(gx)+abs(gy));
t.verifyEqual(g.Jc,min(g.J,uint32(1023750)));
t.verifyEqual(max(g.J(2,2:3:end)),uint32(7678125));
end

function testGroupedConvolutionAndBoundaries(t)
p = t.TestData.p;
for index = [3 12 13 17 18 19]
    X = rgbV2Cases(index,p);
    [m,f] = bandpassRGB_fx(X,p);
    t.verifyEqual(m,directConv(X,p.midCoef));
    t.verifyEqual(int64(f),directConv(X,p.fineCoef));
    if index==12
        t.verifyEqual(m(6,6,1),int64(8461416600));
    elseif index==13
        t.verifyEqual(f(4,4,1),int32(949614120));
    elseif index>=18
        fl = rgbFloatLayers(X);
        if index==18
            delta = double(m)./double(p.S(1))-4095.*fl.MidLayer;
        else
            delta = double(f)./double(p.S(2))-4095.*fl.FineLayer;
        end
        t.verifyEqual(max(abs(delta(:))),p.Ek(index-17),'AbsTol',1e-9);
    end
end
end

function out = directConv(X,q)
[h,w,~] = size(X);
k = rot90(int64(q),2);
r = (size(q,1)-1)/2;
out = zeros(size(X),'int64');
for i = -r:r
    for j = -r:r
        area = X(max(1,min(h,(1:h)+i)),max(1,min(w,(1:w)+j)),:);
        out = out+k(i+r+1,j+r+1).*int64(area);
    end
end
end

function testEdgeAllStages(t)
p = t.TestData.p;
X = rgbV2Cases(3,p);
[out,s] = enhanceRGB_fx(X,p);
a = snapshotRGBV2(17,17,1,s);
v = [int64(a.Y625),int64(s.Y625(17,18)),int64(a.J),int64(a.Z),int64(a.U0), ...
    int64(a.S49),int64(a.Wq),a.AccMid,int64(a.AccFine), ...
    int64(abs(a.MidIndex)),int64(abs(a.FineIndex)),int64(a.MidD_q7), ...
    int64(a.FineD_q7),a.Pre20,int64(out(17,17,1))];
base = load(fullfile(t.TestData.root,'输出数据','demo_mainRGB_V2_params.mat'),'edgeR');
t.verifyEqual(v,base.edgeR);
t.verifyEqual([a.PM a.FT],int32([-175430 -19368]));
t.verifyEqual(enhanceRGB_fx(X,p),out);
fl = rgbFloatLayers(X);
fw = rgbFloatWeight(fl.Y,p.thresholds);
ref = 4095.*rgbFloatFusion(fl,fw.W,p.gains);
t.verifyEqual(ref(17,17,1),248.437167,'AbsTol',1e-6);
t.verifyLessThan(max(abs(double(out(:))-ref(:))),1);
end

function testWeightAndReplicate(t)
p = t.TestData.p;
X = rgbV2Cases(3,p);
for x = {X,X(17,:,:),permute(X(17,:,:),[2 1 3]),X(1,1,:)}
    [~,s] = enhanceRGB_fx(x{1},p);
    t.verifyEqual(double(s.S49),filterShiftSum(double(s.U0),ones(7),'replicate'));
    t.verifyEqual(double(s.Wq),32768-round(double(s.S49)./32));
    z = min(max(double(p.regs(4))-double(s.J),0),39030);
    t.verifyEqual(double(s.U0),round(z.*122170./2^18));
end
end

function testConstantAndZeroGain(t)
p = t.TestData.p;
for rgb = {[0 0 0],[4095 4095 4095],[4000 1700 27]}
    X = repmat(reshape(uint16(rgb{1}),1,1,3),13,15);
    [out,s] = enhanceRGB_fx(X,p);
    t.verifyEqual(out,X);
    t.verifyFalse(any(s.AccMid(:)) || any(s.AccFine(:)) || any(s.J(:)));
end
X = rgbV2Cases(4,p);
p.regs(1:2) = 0;
t.verifyEqual(enhanceRGB_fx(X,p),X);
end

function testTiesAndClipping(t)
for n = [3 11 14]
    x = (-3:3).*2^n;
    v = int64([x+2^(n-1) x-2^(n-1) x+2^(n-1)-1 x+2^(n-1)+1]);
    t.verifyEqual(roundShiftRGB_fx(v,n),int32(round(double(v)./2^n)));
end
[output,s] = fuseRGB_fx(uint16([0 4095]),int32([-89389 89389]), ...
    int32([-66676 66676]),uint16([32768 32768]),uint32([8 8]));
t.verifyEqual(output,uint16([0 4095]));
t.verifyEqual(s.Pre20,int64([-5113937920 9407856640]));
t.verifyEqual(s.Clip20,uint32([0 4293394560]));
end

function testInvalidConfiguration(t)
for args = {[4.5 0 0 0.01],[0 0.25 0 0.01]}
    v = num2cell(args{1});
    t.verifyError(@() rgbV2Registers(v{:}),'RGBV2:Gain');
end
for th = {[-1 0.03],[0.01 0.0129],[0.05 0.2],[0.07 0.06]}
    t.verifyError(@() rgbV2Registers(0,0,th{1}(1),th{1}(2)),'RGBV2:Threshold');
end
p = t.TestData.p;
X = zeros(3,3,3,'uint16');
for i = [1 4 5 6]
    bad = p;
    bad.regs(i) = bad.regs(i)+uint32(1);
    if i==1
        bad.regs(1) = 9;
    end
    t.verifyError(@() enhanceRGB_fx(X,bad),'RGBV2:Registers');
end
p.fineROM27(1) = p.fineROM27(1)+uint32(1);
t.verifyError(@() enhanceRGB_fx(X,p),'RGBV2:Configuration');
t.verifyError(@() rgbV2Slope(uint32(0)),'RGBV2:Interval');
t.verifyError(@() mapRGBDetail_fx(int32(524288),p.midROM27),'RGBV2:ROMInput');
end
