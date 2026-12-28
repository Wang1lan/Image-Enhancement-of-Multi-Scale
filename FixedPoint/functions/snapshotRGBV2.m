function sample = snapshotRGBV2(row,col,ch,varargin)
%SNAPSHOTRGBV2 提取一个像素各阶段的原始数值，二维共享量忽略通道索引。
sample = struct();
for k = 1:numel(varargin)
    stage = varargin{k};
    fields = fieldnames(stage);
    for i = 1:numel(fields)
        key = fields{i};
        x = stage.(key);
        sample.(key) = x(row,col,min(ch,size(x,3)));
    end
end
end
