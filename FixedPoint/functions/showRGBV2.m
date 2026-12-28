function showRGBV2(fx,fl,p,errorLSB,dest,showFigures)
%SHOWRGBV2 仅在显示端转浮点。误差图每个像素取 RGB 三通道最大绝对误差。
font = 'Microsoft YaHei';
fg = [0.10 0.18 0.25];
if showFigures
    visibility = 'on';
else
    visibility = 'off';
end
fig = figure('Name','RGB12 多尺度增强 | 浮点与定点对比','NumberTitle','off', ...
    'Color','w','Visible',visibility,'Position',[60 60 1140 940]);
if ~showFigures
    guard = onCleanup(@() close(fig));
end
tiles = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
title(tiles,sprintf('RGB12 多尺度增强    |    Mid %.1f    Fine %.1f    |    最大误差 %.6f LSB', ...
    p.gains(1),p.gains(2),max(abs(errorLSB(:)))), ...
    'FontName',font,'FontSize',16,'Color',fg);
images = {fl.img,fl.EnhRGB,double(fx.out12)./4095};
labels = ["原始 RGB","浮点增强","第二版定点增强"];
for i = 1:3
    ax = nexttile(tiles);
    imshow(im2uint8(images{i}),'Parent',ax);
    title(ax,labels(i),'FontName',font,'Color',fg,'FontSize',12);
end
ax = nexttile(tiles);
imagesc(ax,max(abs(errorLSB),[],3),[0 1]);
axis(ax,'image','off');
colormap(ax,turbo(256));
cb = colorbar(ax);
cb.Ticks = 0:0.2:1;
cb.Color = fg;
title(ax,'RGB 最大绝对误差（LSB）','FontName',font,'Color',fg,'FontSize',12);
if strlength(dest)>0
    exportgraphics(fig,fullfile(dest,'comparison.png'),'Resolution',150,'BackgroundColor','white');
end
if ~showFigures
    return
end
% 按真实码值反标度，结构和纹理各自在全部阶段、全部通道共用一个灰度范围。
showDetail('结构细节',{double(fx.AccMid)./double(p.S(1)),double(fx.MidD_q7)./128}, ...
    ["结构带通" "结构映射后"],font);
showDetail('纹理细节',{double(fx.AccFine)./double(p.S(2)),double(fx.FineD_q7)./128, ...
    double(fx.Pweight)./2^20},["纹理带通" "纹理映射后" "纹理加权后"],font);
figW = figure('Name','原始 Y 梯度与纹理权重','NumberTitle','off','Color','w');
layout = tiledlayout(figW,2,3,'TileSpacing','compact','Padding','compact');
fixedG = double(fx.J)./double(p.GScale);
maxG = max([eps; fixedG(:); fl.G(:)]);
maps = {fl.G,fl.W0,fl.W,fixedG,1-49.*double(fx.U0)./2^20,double(fx.Wq)./32768};
names = ["浮点梯度","浮点初始权重","浮点平滑权重","定点梯度","定点初始权重","定点平滑权重"];
for i = 1:6
    ax = nexttile(layout);
    limits = [0 1];
    if i==1 || i==4
        limits(2) = maxG;
    end
    imshow(maps{i},limits,'Parent',ax);
    title(ax,names(i),'FontName',font,'Color',fg);
end
end

function showDetail(label,maps,labels,font)
fig = figure('Name',label,'NumberTitle','off','Color','w');
layout = tiledlayout(fig,3,numel(maps),'TileSpacing','compact','Padding','compact');
limit = max(eps,max(cellfun(@(x)max(abs(x(:))),maps)));
channels = ["R" "G" "B"];
for c = 1:3
    for j = 1:numel(maps)
        ax = nexttile(layout);
        imshow(maps{j}(:,:,c),[-limit limit],'Parent',ax);
        title(ax,channels(c)+" "+labels(j),'FontName',font);
    end
end
end
