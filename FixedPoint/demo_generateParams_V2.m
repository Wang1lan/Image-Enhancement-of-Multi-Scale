function p = demo_generateParams_V2()
%DEMO_GENERATEPARAMS_V2 重建并校验第二版参数 p，导出两张 ROM 和三份带通核 HEX 文本。
root = fileparts(mfilename('fullpath'));
old = path;
guard = onCleanup(@() path(old));
addpath(fullfile(root,'functions'));
p = generateRGBV2Package();

out = fullfile(root,'输出数据');
% 地址 0..479，每行 27 位，位 26..10 为 y0，位 9..0 为 dy。
writelines(compose("%07x",p.midROM27(:)),fullfile(out,'midROM27.txt'));
writelines(compose("%07x",p.fineROM27(:)),fullfile(out,'fineROM27.txt'));
writeKernelHex(fullfile(out,'midCoef.txt'),p.midCoef,20);
writeKernelHex(fullfile(out,'fineCoef_s20.txt'),p.fineCoef,20);
writeKernelHex(fullfile(out,'fineCoef_s18.txt'),p.fineCoef,18);

fprintf('第二版核、分组、481 个节点、两张 480×27 ROM 与默认寄存器全部一致。\n');
fprintf('Ek = [%.12f, %.12f] LSB，最大幅值索引 = [%d, %d]。\n',p.Ek,p.Qmax);
fprintf('寄存器 [MidGain2 FineGain2 L H K shiftCode] = %s\n',mat2str(p.regs));
fprintf('已导出 5 个十六进制 TXT 文件至 %s\n',out);
end

function writeKernelHex(file,kernel,bits)
% 取左上角到核中心的方阵，转置后按列取下三角，即原上三角逐行读取。
n = (size(kernel,1)+1)/2;
block = kernel(1:n,1:n).';
coef = double(block(tril(true(n))));
assert(all(coef >= -2^(bits-1) & coef < 2^(bits-1)),'核系数超出 %d 位有符号范围。',bits);
% 先按实际位宽编码补码，再补齐 5 个 HEX 字符。s18 的最高两位补零。
writelines(compose("%05x",mod(coef,2^bits)),file);
end
