# 汇编语言作业

本仓库按作业分目录提交，保留源码、可执行文件、实验说明和必要反汇编记录。

## 作业 1：Hello World

[实验说明](hw1/实验说明.md) 包含环境搭建、程序结构、常用寄存器及 DEBUG 直接写内存实验步骤。

- `HELLO.ASM`、`HELLO.EXE`：常规 Hello World。
- `HELLO2.ASM`、`HELLO2.EXE`：使用 OFFSET 的对比版本。
- `RAW.DBG`、`RAW.LOG`：直接写入机器码与字符串的 DEBUG 命令及执行记录。
- `INSPECT.LOG`、`INSPECT2.LOG`：EXE 反汇编、寄存器与正常退出记录。

## 作业 2：ASCII 小写字母

[作业说明](hw2/作业说明.md) 解释每行 13 个字母的实现。

- `LOOP13.ASM/EXE`：双重 LOOP，保存并恢复外层 CX。
- `JUMP13.ASM/EXE`：条件跳转循环。
- `ASCII13.c`、`ASCII13_C.exe`：C 实现。
- `C_FULL_DISASM.txt`、`C_MAIN_注释.txt`：C 完整反汇编及 main 函数逐条注释。

## 作业 3：求和与进制转换

[作业说明](hw3/作业说明.md) 解释数值范围、输入及十进制输出方法。

- `SUMREG`、`SUMMEM`、`SUMSTK` 的 ASM/EXE：分别在寄存器、数据段、栈中累加 1～100，输出 5050。
- `SUMIN.ASM/EXE`：输入 n（1～100），计算 1+2+…+n。
- `H2D.ASM/EXE`、`D2H.ASM/EXE`：0～255 范围内的双向进制转换。
- `IO.INC`：汇编程序共用的输入输出代码，编译时必需。
- `SUM.C`、`SUM_C.exe`：C 求和；`C_FULL_DISASM.txt`、`C_SUM_注释.txt` 为真实反汇编及注释。

## 作业 4：乘法指令和过程调用

[作业说明](hw4/作业说明.md) 解释 MUL、双重 LOOP、CALL/RET、寄存器保护和数组寻址。

- `MUL9.ASM/EXE`：按 9～1 行输出倒三角九九乘法表。
- `CHECK9.ASM/EXE`：遍历题图的 9×9 数据，输出五处错误坐标。
- `IO.INC`：两份汇编程序共用的输出过程，编译时必需。
- `HW4.C`、`HW4_C.exe`：C 乘法表，以及全局、局部数组检查的对比实现。
- `C_FULL_DISASM.txt`、`C_HW4_注释.txt`：C 真实反汇编及六个函数的逐条注释。

## 作业 5：递归调用

[作业说明](hw5/作业说明.md) 包含多字运算、递归栈上界及 DEBUG 单步记录。

- `FIB.ASM/EXE`：8086 记忆化递归，精确计算 F(1)～F(100)。
- `FIB.C`、`FIB_C.exe`：C 对照实现；[C 反汇编注释](hw5/C_反汇编注释.txt) 说明递归调用、栈帧与多字运算。


## 作业 6：输出日历

[作业说明](hw6/作业说明.md) 包含星期计算、过程传参和段间调用。

- `CALENDAR.ASM/EXE`：8086 DOS 月历，支持 1900～2099 年。
- `CALENDAR.C`、`CAL_C.exe`：C 对照实现，附 [C 反汇编注释](hw6/C_反汇编注释.txt)。

## 作业 8：工资计算

运行 `hw8/PAYROLL.EXE` 可查看 1975～1995 年的收入、雇员数和整数人均收入。两份汇编源码的编译和链接命令见[作业说明](hw8/作业说明.md)。
## 作业 7：多模块实现输出日历

三个汇编模块分别负责输入、星期计算和排版。[作业说明](hw7/作业说明.md) 给出编译命令，以及同段近调用、跨段远调用的机器码和 DEBUG 单步记录。

## 作业 9：重写溢出中断服务程序与 BIOS 键盘回显

在 DOSBox 中运行 `hw9/OVERFLOW.EXE` 验证 4 号中断，运行 `hw9/BIOSKEY.EXE` 回显按键，按左或右 Shift 退出。编译方法和测试结果见[作业说明](hw9/作业说明.md)。

## 运行与编译

汇编 EXE 在 DOSBox 中运行。使用 DOSBox 0.74，将仓库目录挂载为 C 盘，并将包含 MASM、LINK、DEBUG 的工具目录挂载为 T 盘（工具需自行配置）：

```dos
mount c "仓库完整路径"
mount t "汇编工具目录"
c:
set PATH=T:\
cd HW1
HELLO
DEBUG < RAW.DBG
```

将目录切换为对应作业目录（如 `C:\HW8`），即可运行该作业的 EXE。单模块程序的重新编译示例如下。

```dos
masm HELLO.ASM;
link HELLO.OBJ;
```

作业 3、4 编译时须保证各自的 `IO.INC` 与 ASM 位于同一目录。各报告保留了具体命令和结果说明。

作业 2～6 的 C EXE 在 Windows 的 Cygwin 环境运行，依赖 Cygwin 运行库，C 反汇编为 **x86-64**。作业 9 的 C 程序使用 Open Watcom C 编译为 **16 位 DOS** 程序，与手写汇编程序一样在 DOSBox 中运行。
