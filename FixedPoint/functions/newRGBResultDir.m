function target = newRGBResultDir(label)
%NEWRGBRESULTDIR 时间戳加冲突序号，不复用旧运行目录。
base = fullfile(fileparts(fileparts(mfilename('fullpath'))),'result');
if ~isfolder(base)
    mkdir(base);
end
stamp = char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
first = fullfile(base,[char(label) '_' stamp]);
target = first;
n = 1;
while true
    [ok,msg,id] = mkdir(target);
    assert(ok,'RGBV2:Output','无法创建结果目录 %s，%s',target,msg);
    if isempty(id)
        return
    end
    n = n+1;
    target = sprintf('%s_%d',first,n);
end
end
