# 实验 5 · 并行流水线 FIR

基于 Verilog 的 20 路并行、32 抽头有符号定点 FIR，目标板为 Digilent Basys 3（`xc7a35tcpg236-1`）。滤波核支持通用系数和对称系数两种模式。板级顶层使用对称模式，对课件的 240 点输入做自检，通过时数码管显示 `PASS`，LD0 点亮。

## 打开工程

用已安装 Artix-7 器件支持的 Vivado 打开 [FIR_20x32.xpr](FIR_20x32/FIR_20x32.xpr)。选择 **Run Simulation → Run Behavioral Simulation**。仿真会加载 [波形配置](sim/lab5_wave.wcfg)，界面若停在测试平台源码，可点回 `lab5_wave.wcfg` 标签。

也可从仓库根目录用 PowerShell 运行以下命令。将示例路径改为本机 Vivado 的 `bin` 目录。

```powershell
$vivadoBin = 'C:/Xilinx/2026.1/Vivado/bin'
./scripts/simulate.ps1 -VivadoBin $vivadoBin
./scripts/run_checks.ps1 -VivadoBin $vivadoBin
```

第一条脚本运行 XSim。第二条还运行综合、布局布线和时序检查，通过后输出 `build/fir_lab5_basys3.bit`。`build/` 也包含仿真波形和实现报告。初始化和参考向量随工程保存在 [data/](data/) 中。

## 数据通路

输入为 Q3.13，系数为 Q0.16，37 位累加后舍入为 Q8.8。板级输入每组 20 点，保留跨组的 31 个历史样本。

| 级 | 操作 |
| --- | --- |
| D1 | 寄存滑窗样本，分发本拍抽头和系数 |
| D2 | 对称样本作 17 位预加 |
| D3 | 两路 DSP 乘法 |
| D4 | DSP 乘积输出寄存 |
| D5 | 两个乘积相加 |
| D6 | 37 位累加，在组末输出结果 |

对称系数满足 `h[k] = h[31-k]`，每对样本共享一次乘法。每路每拍处理两对，8 拍送完 32 个抽头。Basys 3 顶层的处理时钟为 160 MHz，每 20 拍投送一组，样本速率为 160 MS/s。

## 验证结果

Vivado 2026.1 的 Basys 3 布局布线结果满足 **160 MHz** 约束，WNS 为 **+0.134 ns**，WHS 为 **+0.012 ns**。使用 **40 个 DSP**、2,126 个 LUT 和 3,394 个寄存器。计入静态功耗的 Vivado 无活动文件估算值为 0.208 W。

XSim 中课件的 240 点参考结果全部匹配。对称模式和通用模式各通过 1,220 点独立卷积模型校验，并检查了复位、连续输入和取整。板级烧录和功耗实测待开发板验证。

- [FIR 核](rtl/fir_20x32.v)与[板级顶层](rtl/fir_lab5_basys3.v)
- [Basys 3 引脚约束](constraints/basys3.xdc)
- [自检测试平台](sim/tb_fir_lab5.sv)
