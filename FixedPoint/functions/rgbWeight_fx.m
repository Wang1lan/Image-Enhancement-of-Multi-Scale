function [Wq,s] = rgbWeight_fx(Jc,regs)
%RGBWEIGHT_FX 先映射，再对有效区 U0 复制边界。1/49 已合并到 K。
L = regs(3);                                             % u20
H = regs(4);                                             % u20
K = uint64(regs(5));                                     % u18
A = int32(17)+int32(regs(6));                            % u5, 17..22
Z = H-min(max(Jc,L),H);                                 % u20, 0..d
prod = uint64(Z).*K;                                    % u37, <=76293154800
bias = bitshift(uint64(1),A-1);                          % u22, <=2097152
num = prod+bias;                                        % u37, <=76295251952
u = bitshift(num,-A);                                   % u15, <=18190
assert(all(u(:)<=uint64(18190)),'RGBV2:U0','U0 越界。');
U0 = uint16(u);                                         % u15
[height,width] = size(U0);
p = uint32(padarray(U0,[0 3],'replicate','both'));
S7 = zeros(size(U0),'uint32');
for k = 0:6
    S7 = S7+p(:,(1:width)+k);                           % u17, <=127330
end
p = padarray(S7,[3 0],'replicate','both');
S49 = zeros(size(U0),'uint32');
for k = 0:6
    S49 = S49+p((1:height)+k,:);                        % u20, <=891310
end
U15 = bitshift(S49+uint32(16),-5);                      % u20 -> u15, <=27853
Wq = uint16(uint32(32768)-U15);                         % u16 F15, 4915..32768
if nargout>1
    s = struct('Z',Z,'U0',U0,'S7',S7,'S49',S49,'U15',uint16(U15),'Wq',Wq);
end
end
