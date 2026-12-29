# 基于 DE2-115 的 FPGA 俄罗斯方块

[English](README.md)

这是湖南大学三人 FPGA 课程设计，目标板为 Terasic DE2-115，器件为 Cyclone IV E EP4CE115F29C7。游戏由 Verilog 实现，使用 10×20 棋盘，支持七种方块、移动、旋转、自动和加速下落、锁定、消行、计分、预览、暂停、重开和游戏结束。

![DE2-115 顶层 RTL 仿真采样得到的 640×480 画面](assets/vga-simulation.png)

图中底部方块已锁定，新方块已生成。画面来自顶层 RTL 的 VGA 引脚仿真采样。

## 系统架构

按键和拨码依次经过同步、消抖和事件队列，再向游戏核心提交。板载 50 MHz 时钟二分频得到 25 MHz，自动下落用单周期使能控制。游戏核心通过 `event_ready` 表明是否可以接收动作，使用有符号锚点和 4×4 位图逐格判断平移与旋转是否合法。向下受阻后先锁定，再从底部向上消行。单次消除 1～4 行的基础分为 100、300、500、800，乘以本次消行前的等级，每累计 10 行升一级。

VGA 使用 800×525 扫描总尺寸和 640×480 有效区，25 MHz 下约 59.52 Hz，输出 RGB888。显示端在垂直消隐期读取 20 行同步快照，每行 40 位，在请求接受时保存活动方块和计分信息，帧末提交完整缓冲页。

## 编译与烧录

安装 Quartus Prime Lite 25.1 与 Cyclone IV E 器件支持包，将 Quartus 命令加入 PATH。从仓库根目录执行。

```powershell
Set-Location fpga
quartus_sh --flow compile hnu_de2
python check_build.py
```

使用图形界面时，打开 `fpga/hnu_de2.qpf` 并编译 `hnu_de2` 修订版本。烧录文件生成在 `fpga/output_files/hnu_de2.sof`。

1. 确认板型为 DE2-115，核对 JP7 默认 5–6 短接、2.5 V 档。连接配套电源、USB-Blaster 和 VGA 显示器，选择 RUN 模式。
2. 在 Quartus Programmer 中选择 USB-Blaster 和 JTAG，使用 Auto Detect 确认 EP4CE115。为该器件加载生成的 SOF，勾选 Program/Configure，点击 Start。
3. 将 SW0～SW4 和 SW17 置低，按 KEY0 复位。SW17 置高可显示彩条。

| 控件 | 功能 |
| --- | --- |
| KEY0、KEY1、KEY2、KEY3 | 复位、左移、右移、顺时针旋转 |
| SW1:SW0 | 00、01、10、11 对应 800、500、300、150 ms 每格 |
| SW2、SW3 | SW2 高电平暂停，SW3 上升沿重开 |
| SW4、SW17 | 加速到 40 ms 每格、VGA 彩条 |
| LEDG0～3 | 就绪、暂停、结束、帧活动。LEDG3 常亮也用于提示队列溢出 |

SOF 通过 JTAG 配置，断电后需要重新下载。板卡设置可查阅 [Terasic DE2-115 用户手册](https://www.terasic.com.tw/wiki/images/f/f2/DE2_115_manual.pdf)。

## 仿真与验证

安装 Python 3 与 Icarus Verilog，并确认 `iverilog`、`vvp` 在 PATH 中。从仓库根目录运行。

```powershell
python sim/run.py
python sim/run.py tb_de2_video tb_snapshot_interface
```

回归包含 13 个自检平台，覆盖核心参考模型对局、快照握手和复位、整帧 VGA 扫描及像素。VGA 用例重新生成 `sim/out/preview.png`。仿真退出码、工具版本、Quartus 资源与时序见[验证记录](docs/validation.md)。

从干净源码复跑，13 组自检全部通过。Quartus 编译为 0 个错误、4 条警告，使用 3,359 个逻辑单元、1,793 个寄存器和 44 个引脚。25 MHz 时钟最差建立和保持余量分别为 +12.911 ns 和 +0.181 ns。

## 文件与分工

| 目录 | 内容 |
| --- | --- |
| `rtl/` | DE2-115 顶层、游戏核心、输入处理、VGA Verilog |
| `fpga/` | Quartus 工程、44 个引脚约束、时序约束及报告检查 |
| `sim/` | 自检平台、A1/A2 回归用例与仿真入口 |
| `docs/` | 版本依据、验证记录、上传前审查 |
| `assets/` | 从 RTL 仿真生成的画面 |

本人（成员 A）负责游戏核心与集成协调。成员 B 负责 VGA 时序、画面渲染及游戏界面。成员 C 负责按键、时钟复位、Quartus 工程及板级调试。整合版为团队成果。

## 局限性

DE2-115 整合版已有 RTL 仿真和 Quartus 编译及时序报告，仍缺实机运行与显示器兼容性记录。VGA 输出约束采用内部路径预算，外部 DAC 和板上走线的完整时序尚未建模。旋转只在目标位置合法时接受，未实现墙踢。

源码及配图来源见[上传前审查](docs/publication-review.md)。
