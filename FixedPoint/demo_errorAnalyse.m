function errorLSB = demo_errorAnalyse()
%DEMO_ERRORANALYSE 按指定 V2 标定重算两张图，返回各图 H×W×3 的有符号误差。
% 在 FixedPoint 下运行 demo_errorAnalyse，结果按图名保存在 errorAnalyse 下。
root = fileparts(mfilename('fullpath'));
project = fileparts(root);
oldPath = path;
guard = onCleanup(@() path(oldPath));
addpath(fullfile(root,'functions'),fullfile(project,'functions'));

source = fullfile(root,'result','testImg_1_20261228_151918_155','parameters.txt');
cfg = readlines(source,'Encoding','UTF-8');
gains = sscanf(extractBetween(cfg(startsWith(cfg,"MidGain, FineGain")),"[","]"),'%f');
limits = sscanf(extractBetween(cfg(startsWith(cfg,"GLow, GHigh")),"[","]"),'%f');
p = prepareRGBV2Params(gains(1),gains(2),limits(1),limits(2));
% 浮点参考的核和曲线固定为 V2。核对文件和已校验的定点包，避免混用标定。
required = [
    string(p.version)
    "processingDomain = RGB, weightMode = sharedY, padding = replicate"
    "bpMid = [5 0.35 0.15], bpFine = [3 0.55 0.3]"
    "C_mid = "+mat2str(p.midCurve,17)
    "C_fine = "+mat2str(p.fineCurve,17)
    "Wmin = 0.15, linear, 7x7, clipMax = 8191/8192"
    "S = "+mat2str(p.S)+", F = "+mat2str(p.F)+", shift = "+mat2str(p.shift)
    string(p.regNames)+" = "+mat2str(p.regs)
];
assert(all(ismember(required,cfg)),'指定参数文件与 V2 参考模型或定点参数包不一致。');

names = "testImg_1";
edges = (-61:2:61)/100;  % 两图统一组距 0.02 LSB，零点位于中央柱的中心。
errorLSB = cell(size(names));
for k = 1:numel(names)
    name = names(k);
    X12 = readRGB12(fullfile(project,'testImg',name+".jpg"));
    out12 = enhanceRGB_fx(X12,p);
    layers = rgbFloatLayers(X12);
    weight = rgbFloatWeight(layers.Y,p.thresholds);
    ref = rgbFloatFusion(layers,weight.W,p.gains);
    e = double(out12)-4095.*ref;  % 浮点参考限幅后不取整，直接在内存中相减。
    errorLSB{k} = e;

    mae = mean(abs(e(:)));
    hi = max(e(:));
    lo = min(e(:));
    counts = histcounts(e(:),edges);
    assert(sum(counts)==numel(X12),'直方图未覆盖所有 RGB 样本。');
    nZero = nnz(e==0);
    dest = fullfile(root,'errorAnalyse',name);
    if ~isfolder(dest)
        mkdir(dest);
    end
    lines = [
        "图像 = "+name+".jpg"
        "尺寸 [高 宽 通道] = "+mat2str(size(X12))
        "统计范围 = 全图 RGB 三通道合并，包含零误差"
        "有符号误差 = double(out12) - 4095 * EnhRGB_float（12 位 LSB）"
        compose("MAE = %.12f LSB",mae)
        compose("最大有符号误差 (MaxSignedError) = %+.12f LSB",hi)
        compose("最小有符号误差 (MinSignedError) = %+.12f LSB",lo)
        ""
        "样本总数 = "+numel(e)
        "负误差样本数 = "+nnz(e<0)
        "零误差样本数 = "+nZero
        "正误差样本数 = "+nnz(e>0)
        "直方图边界 (LSB) = -0.61:0.02:0.61"
        "全量直方图频数（从左至右） = "+mat2str(counts)
        ""
        "参数来源 = "+source
        "MidGain, FineGain = "+mat2str(p.gains,17)
        "GLow, GHigh = "+mat2str(p.thresholds,17)
        string(p.regNames)+" = "+mat2str(p.regs)
    ];
    writelines(lines,fullfile(dest,'metrics.txt'),'Encoding','UTF-8');
    drawHistogram(dest,name,size(X12),edges,counts,nZero,mae,hi,lo);
    fprintf('%s | N = %d | MAE %.12f | min %+.12f | max %+.12f LSB\n', ...
        name,numel(e),mae,lo,hi);
end
end

function drawHistogram(dest,name,sz,edges,counts,nZero,mae,hi,lo)
fig = figure('Visible','off','Color','white','Position',[50 50 1100 820]);
cleanup = onCleanup(@() close(fig));
font = 'Microsoft YaHei';
ink = [0.08 0.17 0.26];
muted = [0.27 0.35 0.43];
teal = [0.02 0.48 0.49];
orange = [0.78 0.32 0.08];
centers = (edges(1:end-1)+edges(2:end))/2;
n = sum(counts);
fmt = @(v) regexprep(num2str(v),'(\d)(?=(\d{3})+$)','$1,');
label(0.055,0.947,"定点减浮点的误差分布    /    "+name+".jpg",19,ink,'bold');
label(0.055,0.895,sprintf('%d × %d 像素      RGB 三通道合并      %s 个样本      组距 0.02 LSB', ...
    sz(2),sz(1),fmt(n)),12,muted,'normal');
label(0.055,0.832,sprintf('MAE   %.6f LSB',mae),14,teal,'bold');
label(0.345,0.832,sprintf('最小有符号误差   %+.6f LSB',lo),14,ink,'bold');
label(0.662,0.832,sprintf('最大有符号误差   %+.6f LSB',hi),14,ink,'bold');

% 下图仅移除精确等于零的样本，保留中央区间中接近零的非零误差。
nonzero = counts;
nonzero(centers==0) = nonzero(centers==0)-nZero;
[ax,bars] = panel(0.508,counts,0:20:80,'全部样本');
bars.CData(centers==0,:) = orange;
text(ax,0.045,64,sprintf('中央区间 [−0.01, 0.01) LSB 共 %s 个样本',fmt(counts(centers==0))), ...
    'FontName',font,'FontSize',11,'Color',orange,'FontWeight','bold');
text(ax,0.045,51,sprintf('其中 %s 个误差为零，占全部样本的 %.2f%%',fmt(nZero),100*nZero/n), ...
    'FontName',font,'FontSize',11,'Color',muted);
ax = panel(0.10,nonzero,0:2:10,'非零误差样本');
xlabel(ax,'有符号误差（定点 − 浮点，LSB）','FontName',font,'FontSize',12,'Color',ink);
exportgraphics(fig,fullfile(dest,'error_histogram.png'),'Resolution',160, ...
    'BackgroundColor','white','Padding','figure');

    function [ax,b] = panel(bottom,freq,ticks,heading)
        ax = axes(fig,'Position',[0.101 bottom 0.851 0.24],'Color','white', ...
            'FontName',font,'FontSize',11,'XColor',muted,'YColor',muted, ...
            'Box','off','TickLength',[0 0],'NextPlot','add');
        b = bar(ax,centers,freq/1e4,0.95,'FaceColor','flat','EdgeColor','none');
        b.CData = repmat(teal,numel(freq),1);
        set(ax,'XLim',[-0.61 0.61],'XTick',(-6:6)/10,'YLim',[0 ticks(end)], ...
            'YTick',ticks,'YGrid','on','GridColor',muted,'GridAlpha',0.18);
        ylabel(ax,'样本数（万）','FontName',font,'FontSize',11);
        label(0.10,bottom+0.273,heading,13,ink,'bold');
    end

    function label(x,y,str,pt,color,weight)
        annotation(fig,'textbox',[x y-0.025 0.98-x 0.05],'String',str,'Interpreter','none', ...
            'LineStyle','none','Margin',0,'VerticalAlignment','middle','FontName',font, ...
            'FontSize',pt,'FontWeight',weight,'Color',color);
    end
end
