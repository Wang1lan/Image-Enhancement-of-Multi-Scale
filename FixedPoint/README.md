# RGB12 多尺度带通增强定点模型 · 第二版

依据[第二版位宽规划](设计文档/demo_mainRGB_多尺度增强定点化与位宽规划_第二版.md)实现。在线像素通路仅使用 MATLAB 标准整数类型，参考计算、参数离线生成、统计和显示使用浮点。运行环境为 MATLAB R2025b 和 Image Processing Toolbox，无需 Fixed-Point Designer。

[默认图对比](result/testImg_1_20261218_153746_461/comparison.png) · [第二张实图对比](result/texture_2_far_20261218_153933_743/comparison.png) · [回归摘要与最差点](result/validation_20261218_153519_028/summary.txt) · [全部配置指标](result/validation_20261218_153519_028/metrics.csv)

## 运行

将 MATLAB 当前目录切换至本工程的 `FixedPoint`。保留上级目录的 `functions`、`testImg` 和 `试验相关数据文件`。

```matlab
% 单张图，默认 testImg_1.jpg
report = demo_mainRGB_fx();

% 更换图像，保存对比结果，关闭全图 MAT 和弹窗
lightReport = demo_mainRGB_fx(imgPath=fullfile('..','testImg','texture_2_far.jpg'), ...
    saveIntermediates=false,showFigures=false);

% 改变四个标定量，只计算和显示，不保存本次结果
displayReport = demo_mainRGB_fx(MidGain=4,FineGain=4,GLow=0,GHigh=0.003,saveResult=false);

% 独立重建参数、运行单元测试和批量回归
p = demo_generateParams_V2();
t = runtests('tests');
assertSuccess(t);
batch = demo_validate_mainRGB_fx();
```

| 选项 | 默认值 | 说明 |
|---|---|---|
| `imgPath` | 上级 `testImg/testImg_1.jpg` | 支持无透明通道的 RGB8 和未左移的 RGB12 |
| `saveResult` | `true` | 本次增强图、统计及 MAT 保存总开关 |
| `saveIntermediates` | `true` | 在保存结果时附加全图 `intermediates.mat`，默认图约 540 MiB |
| `showFigures` | `true` | 对比、结构、纹理、梯度权重四个图窗，关掉后仍可导出对比图 |
| `MidGain`、`FineGain` | 2.5、3.5 | 每路在 0～4 之间，步长 0.5 |
| `GLow`、`GHigh` | 0.0019607843137254902、0.0057733333333333308 | 范围 0～0.1，高低门限差至少 0.003 |

只运行整数模型时，直接传入 H×W×3 的 `uint16` 矩阵，每通道码值 0～4095。只请求第一输出可省去调试结构。现有参数包缺失时无法核验版本，请保留随文档提供的 `demo_mainRGB_V2_params.mat`。

```matlab
addpath('functions');
X12 = readRGB12(fullfile('..','testImg','testImg_1.jpg'));
params = prepareRGBV2Params();  % 或 prepareRGBV2Params(2.5,3.5,0,0.003)
[out12,debugFx] = enhanceRGB_fx(X12,params);
imshow(double(out12)./4095);
```

## 参数与运算规则

- `demo_generateParams_V2` 从两张原始 double 核取每组均值，按给定 S 就近取整，中心回填为非中心系数总和的相反数。整数核严格零直流。内圈 9 组共用差分，中心不重复相乘。分组表列为 `i j 点数 q 奇数系数 左移量 Tg位宽 恢复后乘积位宽`。
- 结构采用 11×11、F21、S=2066281，纹理采用 7×7、F18、S=231896。累加后舍入右移 14 位、11 位。离线生成 481 个节点，曲线横坐标为 `a×2^shift/S`。每段 27 位中高 17 位是左端值，低 10 位是增量。在线只执行整数寻址、线性插值及符号恢复。
- 重建时逐项比对原包的系数、分组、节点、ROM、配置等字段。通过后写入 `输出数据/demo_mainRGB_V2_generated.mat`。首次缺失会自动重建。若参数不一致会停止，避免补偿表与整数核混用。
- `regs` 按 `MidGain2 FineGain2 L H K shiftCode` 排列，默认值为 `[5 7 20074 59104 122170 1]`。两个门限使用原始小数乘 10237500 编码，保留默认 GHigh 的完整精度。A=17+shiftCode。K 含 1/49，依据 d=H−L 在配置端用 uint64 整数除法计算，装载时核对一致性。
- 带通、Sobel 和 7×7 平滑分别对自己的输入执行复制边界。先生成有效区域 U0，再复制 U0 边缘做水平、垂直求和。权重 Wq 只作用于纹理。
- 移位舍入采用最近整数，恰好半码时远离零。有符号值以幅值加偏置右移，再恢复符号。融合后在有符号域限幅至 [0,4293394560]，加 524288 后右移 20 位，输出限制在 0～4095。

### 主要位宽与可达范围

uN 表示无符号 N 位，sN 含符号位，F 表示二进制小数位。范围基于固定的核、表与合法标定。软件运算容器可宽于逻辑位宽。

| 节点 | 范围或绝对值上界 | 逻辑位宽 | MATLAB 容器 |
|---|---|---|---|
| X12、out12 | 0～4095 | u12 | uint16 |
| Tg，4 / 8 点 | ±16380 / ±32760 | s15 / s16 | int16 |
| 结构 / 纹理奇数乘法系数 | 绝对值 ≤101689 / 30779 | s18 / s16 | int32 |
| AccMid / AccFine | ±8461416600 / ±949614120 | s34 F21 / s31 F18 | int64 / int32 |
| MidIndex / FineIndex | ±516444 / ±463679 | s20，缩放域 F7 | int32 |
| MidD_q7 / FineD_q7 | ±89389 / ±66676 | s18 F7 | int32 |
| Y625 | 0～2559375 | u22 | uint32 |
| P、Q | ±7678125 | s24 | int32 |
| J / Jc | 0～7678125 / 0～1023750 | u23 / u20 | uint32 |
| Z / Z×K 加偏置 | ≤1023750 / ≤76295251952 | u20 / u37 | uint32 / uint64 |
| U0 / S7 / S49 | ≤18190 / 127330 / 891310 | u15 / u17 / u20 | uint16 / uint32 / uint32 |
| U15 / Wq | 0～27853 / 4915～32768 | u15 / u16 F15 | uint16 |
| PM / PF | ±715112 / ±533408 | s21 F8 | int32 |
| FT / Pweight | ±66676 / ±2184839168 | s18 F5 / s33 F20 | int32 / int64 |
| Base8 | −715112～1763432 | s22 F8 | int32 |
| Pre20 | −5113937920～9407856640 | s35 F20 | int64 |
| Clip20 | 0～4293394560 | u32 F20 | uint32 |

## 结果与定位误差

每次保存创建 `result/<图名>_<时间戳>`。`enhanced_RGB12.png` 是 16 位 PNG，原样存储 12 位码，普通查看器会显示偏暗。直接查看用 `enhanced_preview.png`。`comparison.png` 的误差图取各像素三个通道中的最大绝对误差，固定色标 0～1 LSB。

`parameters.txt` 记录配置、限幅比例、验收统计和最差点。`metrics.csv` 按阶段、通道列出最大绝对误差、MAE、RMSE、偏差和坐标。浮点和定点从同一 X12 开始。浮点参考独立使用原项目的带通核、映射、未取整亮度和梯度权重。最终比较在内存中进行，浮点参考限幅至 8191/8192 后保留小数。

```matlab
d = load(fullfile(report.outputDir,'intermediates.mat'));
err = double(d.debugFx.out12)-4095.*d.debugFloat.EnhRGB;
assert(isequal(err,d.errorLSB) && max(abs(err(:)))<1);
disp(d.worst);
```

全图 MAT 采用 v7.3，保存 `debugFx`、`debugFloat`、`params`、`opts`、`metrics`、`errorLSB` 和 `worst`。带通真实码值用 `double(AccMid)/2066281` 和 `double(AccFine)/231896` 复原。W0 用 `1-49*double(U0)/2^20` 还原，最终共享权重用 `double(Wq)/32768`。坐标按 MATLAB 从 1 开始，通道 1、2、3 分别为 R、G、B。

## MATLAB R2025b 实测

| 输入或检查项 | 结果 |
|---|---:|
| 单元测试 | 14/14 通过 |
| 结构核 / 纹理核 Ek | 0.013285679898 / 0.025144590705 LSB |
| 双色阶跃 (17,17,R) | Wq=9002，Pre20=260521584，输出 248 |
| testImg_1 默认配置最大误差 | 0.575495093652 LSB |
| texture_2_far 默认配置最大误差 | 0.572206809853 LSB |
| 19 组输入 × 101 套配置 | 1,919 组，1,050,803,697 个通道样本 |
| 最终 MaxAbs / MAE / RMSE | 0.599970047451 / 0.215049475291 / 0.270437191755 LSB |
| 限幅后、最终取整前最大误差 | 0.143346723945 LSB |
| 共享权重最大绝对误差 | 0.000040484783 |
| 误差 ≥1 LSB / 零增益还原 | 0 个 / 全部通过 |

最差点出现在 testImg_1 的第 732 行、第 695 列 G 通道。两路增益均为 4，门限为 0 和 0.003。定点输出 787，浮点参考约 786.400029953。单元测试还遍历了 4096² 组 R/B、512 个 Sobel 顶点、两张表各 524288 个幅值地址及所有合法整数门限间隔，并按第二版第 6.2 节复核了全部可达索引的数值误差预算。

批量回归在默认门限下遍历 9×9 组增益，另取文档的五对门限各测四组增益。批量仅保存 `metrics.csv`、`summary.txt` 和含各例最差点的 `validation.mat`。17 组构造图按文档类别重建，随机流为 MT19937，种子为 20261217 加构造图从 0 开始的序号。除指定的阶跃、小图和极值窗口外，构造图尺寸为 128×256。原文档未提供全部构造图，样本数和峰值可以与原记录不同。

本次验证覆盖 MATLAB 软件模型和由 JPEG 扩位的实图。原生 12 位采集帧、RTL 逐码比对、目标 FPGA 的资源与时序仍需硬件联调。
