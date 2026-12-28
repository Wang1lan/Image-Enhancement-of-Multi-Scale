function [X,name] = rgbV2Cases(index,p)
%RGBV2CASES 第二版的 2 张实图和 17 组构造图。仅用于验证。
% 除已指定的阶跃与小图，其余合成图根据文档类别重建。每例有独立可复现随机流。
names = ["testImg_1","texture_2_far","edge","random","near_flat","equal_luma", ...
    "ramp","checker","impulse","black","white","mid_peak","fine_peak", ...
    "residue3","residue4","residue34","small3x3","mid_kernel_error","fine_kernel_error"];
name = names(index);
project = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if index<=2
    X = readRGB12(fullfile(project,'testImg',name+".jpg"));
    return
end
stream = RandStream('mt19937ar','Seed',20261217+index-3);
h = 128;
w = 256;
[col,row] = meshgrid(0:w-1,0:h-1);
switch index
    case 3
        X = repmat(reshape(uint16([1100 2000 1000]),1,1,3),33,34);
        X(:,18:end,:) = repmat(reshape(uint16([3700 1272 1000]),1,1,3),33,17);
    case 4
        X = randi(stream,[0 4095],h,w,3,'uint16');
    case 5
        X = randi(stream,[2040 2056],h,w,3,'uint16');
    case {6,14,15,16}
        % 颜色强变化，Y 在相近码值间变化。N mod 8 = (B-R) mod 8。
        R = randi(stream,[10 4085],h,w);
        B = randi(stream,[10 4085],h,w);
        if index~=6
            if index==16
                rem8 = 3+mod(row+col,2);
            else
                rem8 = index-11;
            end
            B = B+mod(rem8-(B-R),8);
        end
        target = 1950+randi(stream,[-32 32],h,w);
        G = round((5000.*target-1063.*R-361.*B)./3576);
        assert(all(G(:)>=0 & G(:)<=4095));
        X = uint16(cat(3,R,G,B));
    case 7
        X = uint16(round(4095.*cat(3,col./(w-1),row./(h-1),(row+col)./(h+w-2))));
    case 8
        X = repmat(uint16(4095.*mod(row+col,2)),1,1,3);
    case 9
        X = zeros(h,w,3,'uint16');
        X(h/2,w/2,:) = 4095;
    case {10,11}
        X = repmat(uint16(4095*(index-10)),h,w,3);
    case {12,13,18,19}
        if index==12 || index==18
            q = double(p.midCoef);
            raw = load(fullfile(project,'试验相关数据文件','kernel_5_0.35_0.15.mat'));
            err = q./double(p.S(1))-rot90(raw.kernelMid,2);
        else
            q = double(p.fineCoef);
            raw = load(fullfile(project,'试验相关数据文件','kernel_3_0.55_0.3.mat'));
            err = q./double(p.S(2))-rot90(raw.kernelFine,2);
        end
        if index>=18
            q = err;
        end
        % 两通道分别取正、负极值，第三通道取常量。
        X = uint16(4095.*cat(3,q>0,q<0,zeros(size(q))));
    case 17
        X = randi(stream,[0 4095],3,3,3,'uint16');
end
end
