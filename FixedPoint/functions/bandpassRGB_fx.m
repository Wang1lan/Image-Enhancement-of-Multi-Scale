function [AccMid,AccFine] = bandpassRGB_fx(X12,p)
%BANDPASSRGB_FX 11×11 共享窗口。差分中已含中心项，内圈 9 组共用 Tg。
% X12 为 u12。每组乘积恢复移位后的精确逻辑位宽见 Groups 第 8 列。
[h,w,~] = size(X12);
rows = 6:h+5;
cols = 6:w+5;
pad = padarray(X12,[5 5],'replicate','both');
x4 = bitshift(X12,2);                                  % u14, 0..16380
x8 = bitshift(X12,3);                                  % u15, 0..32760
AccMid = zeros(size(X12),'int64');                     % s34, ±8461416600
AccFine = zeros(size(X12),'int32');                    % s31, ±949614120
g = 0;
for i = 1:5
    for j = 0:i
        g = g+1;
        if j==0
            vert = pad(rows-i,cols,:)+pad(rows+i,cols,:); % u13, 0..8190
            horz = pad(rows,cols-i,:)+pad(rows,cols+i,:); % u13
            total = vert+horz;                            % u14, 0..16380
        else
            total = quartet(pad,rows,cols,i,j);           % u14
        end
        if j==0 || j==i
            Tg = int16(total)-int16(x4);                 % s15, ±16380
        else
            total = total+quartet(pad,rows,cols,j,i);      % u15, 0..32760
            Tg = int16(total)-int16(x8);                 % s16, ±32760
        end
        % 常数先提取 2 的幂。部分和等效零和核，界由正系数和 × 4095 给出。
        oddM = int64(p.midGroups(g,5)).*int64(Tg);        % s32, |odd|<=101689
        termM = bitshift(oddM,p.midGroups(g,6));         % s33, ±3331331640
        AccMid = AccMid+termM;                           % s34 F21
        if i<=3
            oddF = p.fineGroups(g,5).*int32(Tg);         % s30, |odd|<=30779
            termF = bitshift(oddF,p.fineGroups(g,6));    % s30, ±504160020
            AccFine = AccFine+termF;                     % s31 F18
        end
    end
end
end

function t = quartet(x,r,c,i,j)
top = x(r-i,c-j,:)+x(r-i,c+j,:);                         % u13, 0..8190
bottom = x(r+i,c-j,:)+x(r+i,c+j,:);                      % u13
t = top+bottom;                                          % u14, 0..16380
end
