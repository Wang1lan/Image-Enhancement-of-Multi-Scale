function y = mapNormalizedGradient(t, mapping)
%MAPNORMALIZEDGRADIENT 将已裁剪到 [0,1] 的归一化梯度映射到同范围。
% mapping.type 支持 linear、power 和 smoothstep；gamma 只用于 power。
switch validatestring(mapping.type, {'linear','power','smoothstep'})
    case 'linear'
        y = t;
    case 'power'
        validateattributes(mapping.gamma, {'numeric'}, {'real','finite','scalar','positive'});
        y = t .^ double(mapping.gamma);
    case 'smoothstep'
        y = t .* t .* (3 - 2 .* t);
end
end
