function report = demo_validate_mainRGB_fx()
%DEMO_VALIDATE_MAINRGB_FX 第二版 19×101 组数值验收，无图窗，无逐帧全图落盘。
root = fileparts(mfilename('fullpath'));
old = path;
guard = onCleanup(@() path(old));
addpath(fullfile(root,'functions'),fullfile(fileparts(root),'functions'));
p = prepareRGBV2Params();
thresholds = [p.thresholds; 0 0.003; 0.097 0.1; 0 0.1; 0.002 0.005; ...
    0.0024894783978878089 0.0071887207526713029];
[mid,fine] = ndgrid(0:0.5:4);
gains = {[mid(:) fine(:)],[4 4; 2.5 3.5; 0 4; 4 0]};
cases = cell(19,1);
peaks = cell(19,1);
for k = 1:19
    timer = tic;
    [cases{k},peaks{k}] = checkCase(k,p,thresholds,gains);
    fprintf('%2d/19 %-20s 101 configs   max %.12f LSB   %.1f s\n', ...
        k,peaks{k}.name,peaks{k}.maxAbs,toc(timer));
end
metrics = vertcat(cases{:});
assert(height(metrics)==1919 && numel(unique(metrics.Image))==19);
[peak,idx] = max(metrics.MaxAbs);
worst = peaks{metrics.Case(idx)};
count = sum(metrics.Samples);
report = struct('cases',19,'configurations',height(metrics),'samples',count, ...
    'maxAbs',peak,'MAE',sum(metrics.MAE.*metrics.Samples)/count, ...
    'RMSE',sqrt(sum(metrics.RMSE.^2.*metrics.Samples)/count), ...
    'overLimit',sum(metrics.NumGE1),'maxPreRound',max(metrics.PreRoundMax), ...
    'maxWeightError',max(metrics.Wmax),'identity',all(metrics.ZeroGainOK), ...
    'worst',worst,'outputDir',newRGBResultDir('validation'));
report.passed = all(isfinite(metrics.MaxAbs) & metrics.MaxAbs<1) && ...
    report.overLimit==0 && report.identity && report.maxWeightError<0.000131;
folder = report.outputDir;
writetable(metrics,fullfile(folder,'metrics.csv'));
save(fullfile(folder,'validation.mat'),'report','metrics','peaks');
lines = [
    "RGB12 V2 | MATLAB "+version
    "19 inputs x 101 configurations, 17 synthetic inputs reconstructed"
    compose("Samples = %d, MaxAbs = %.12f LSB, MAE = %.12f, RMSE = %.12f", ...
        count,peak,report.MAE,report.RMSE)
    compose("MaxPreRound = %.12f, MaxWeightError = %.12f",report.maxPreRound,report.maxWeightError)
    compose("NumGE1 = %d, ZeroGainOK = %d, Passed = %d",report.overLimit,report.identity,report.passed)
    "Worst pixel (1-based) and stage values"
    string(jsonencode(worst,'PrettyPrint',true))
];
writelines(lines,fullfile(folder,'summary.txt'),'Encoding','UTF-8');
fprintf('%s\n',lines(3:5));
fprintf('Result: %s\n',folder);
assert(report.passed,'RGBV2:Accuracy','存在误差越限、权重异常或零增益未还原，见 %s。',folder);
end

function [t,worst] = checkCase(k,p,thresholds,gains)
[X,name] = rgbV2Cases(k,p);
fx = rgbLayers_fx(X,p);
grad = rgbGradient_fx(X);
fl = rgbFloatLayers(X);
n = 0;
data = zeros(101,20);
worst = struct('maxAbs',-Inf);
for it = 1:size(thresholds,1)
    th = thresholds(it,:);
    g = gains{min(it,2)};
    regs = rgbV2Registers(g(1,1),g(1,2),th(1),th(2));
    [Wq,wfx] = rgbWeight_fx(grad.Jc,regs);
    wfl = rgbFloatWeight(fl.Y,th);
    ew = max(abs(double(Wq(:))./32768-wfl.W(:)));
    for j = 1:size(g,1)
        n = n+1;
        regs(1:2) = uint32(2.*g(j,:));
        [out,ofx] = fuseRGB_fx(X,fx.MidD_q7,fx.FineD_q7,Wq,regs);
        [enh,ofl] = rgbFloatFusion(fl,wfl.W,g(j,:));
        ref = 4095.*enh;
        e = double(out)-ref;
        [mx,ix] = max(abs(e(:)));
        [r,c,ch] = ind2sub(size(out),ix);
        pre = max(abs(double(ofx.Clip20(:))./1048576-ref(:)));
        identityOK = any(g(j,:)~=0) || isequal(out,X);
        data(n,:) = [k n g(j,:) th numel(e) mx mean(abs(e(:))) sqrt(mean(e(:).^2)) ...
            nnz(abs(e)>=1) pre ew identityOK r c ch double(out(ix)) ref(ix) e(ix)];
        if mx>worst.maxAbs
            worst = struct('name',name,'configuration',n,'maxAbs',mx,'row',r,'column',c, ...
                'channel',ch,'gains',g(j,:),'thresholds',th,'regs',regs, ...
                'out12',out(ix),'ref12',ref(ix),'errorLSB',e(ix), ...
                'fixed',snapshotRGBV2(r,c,ch,struct('X12',X),fx,grad,wfx,ofx), ...
                'float',snapshotRGBV2(r,c,ch,fl,wfl,ofl));
        end
        clear out ofx enh ofl ref e
    end
end
assert(n==101);
t = array2table(data,'VariableNames',{'Case','Config','MidGain','FineGain','GLow', ...
    'GHigh','Samples','MaxAbs','MAE','RMSE','NumGE1','PreRoundMax','Wmax', ...
    'ZeroGainOK','PixelRow','PixelColumn','Channel','Out12','Ref12','ErrorLSB'});
t = addvars(t,repmat(name,n,1),'Before',1,'NewVariableNames','Image');
end
