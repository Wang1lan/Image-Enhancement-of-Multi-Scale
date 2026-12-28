function regs = rgbV2Registers(MidGain,FineGain,GLow,GHigh)
%RGBV2REGISTERS 离线标定到 [MidGain2 FineGain2 L H K shiftCode]。
values = {MidGain,FineGain,GLow,GHigh};
for n = 1:numel(values)
    v = values{n};
    assert(isnumeric(v) && isreal(v) && isscalar(v) && isfinite(v), ...
        'RGBV2:Value','标定量必须为有限实数标量。');
    values{n} = double(v);
end
g = 2.*[values{1:2}];
assert(all(g>=0 & g<=8 & fix(g)==g),'RGBV2:Gain','增益须为 0:0.5:4。');
lo = values{3};
hi = values{4};
% 仅容许端点二进制表示及相减产生的末位误差。
assert(lo>=0 && hi<=0.1 && hi-lo>=0.003-2*eps(max(hi,0.003)), ...
    'RGBV2:Threshold','要求 0 <= GLow < GHigh <= 0.1，间隔至少 0.003。');
lh = uint32(floor(10237500.*[lo hi]+0.5));         % u20，默认 [20074 59104]
[K,A] = rgbV2Slope(lh(2)-lh(1));                   % d u20, K u18, A u5
regs = [uint32(g) lh K A-uint32(17)];              % u4/u4/u20/u20/u18/u3
end
