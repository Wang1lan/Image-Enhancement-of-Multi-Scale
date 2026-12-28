function [out12,debugFx] = enhanceRGB_fx(X12,params)
%ENHANCERGB_FX 第二版 RGB12 多尺度整数模型。
% p = prepareRGBV2Params(); [out12,debugFx] = enhanceRGB_fx(X12,p);
% 输入输出是 uint16 容器中的原始 12 位码。逐像素运算不使用浮点参数。
validateattributes(X12,{'uint16'},{'nonempty','size',[NaN NaN 3],'<=',4095},mfilename,'X12');
checkConfiguration(params);
layers = rgbLayers_fx(X12,params);
grad = rgbGradient_fx(X12);
if nargout<2
    Wq = rgbWeight_fx(grad.Jc,params.regs);
    out12 = fuseRGB_fx(X12,layers.MidD_q7,layers.FineD_q7,Wq,params.regs);
    return
end
[Wq,weight] = rgbWeight_fx(grad.Jc,params.regs);
[out12,debugFx] = fuseRGB_fx(X12,layers.MidD_q7,layers.FineD_q7,Wq,params.regs);
debugFx.X12 = X12;
for stage = {layers,grad,weight}
    names = fieldnames(stage{1});
    for k = 1:numel(names)
        debugFx.(names{k}) = stage{1}.(names{k});
    end
end
end

function checkConfiguration(p)
% 帧级检查只读取整数基准，避免旧 ROM 或非法斜率破坏已证明的范围。
persistent known
if isempty(known)
    here = fileparts(fileparts(mfilename('fullpath')));
    known = load(fullfile(here,'输出数据','demo_mainRGB_V2_params.mat'), ...
        'midGroups','fineGroups','midROM27','fineROM27','Qmax','shift','S','F');
end
names = fieldnames(known);
for i = 1:numel(names)
    name = names{i};
    assert(isfield(p,name) && isa(p.(name),class(known.(name))) && ...
        isequal(p.(name),known.(name)), 'RGBV2:Configuration','整数核或查表配置错误。');
end
r = p.regs;
assert(isa(r,'uint32') && isequal(size(r),[1 6]) && all(r(1:2)<=8) && ...
    r(3)<=993038 && r(4)>=30713 && r(4)<=1023750 && r(4)>r(3) && r(6)<=5, ...
    'RGBV2:Registers','寄存器格式或范围错误。');
[K,A] = rgbV2Slope(r(4)-r(3));
assert(K==r(5) && A==uint32(17)+r(6),'RGBV2:Registers','K、移位量与门限不一致。');
end
