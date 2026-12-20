# ThermoBar

ThermoBar 在 macOS 菜单栏实时显示 CPU 和 GPU 温度（°C）。点击温度可以查看最近一小时内的趋势和峰值，采样数据按天写入本地 CSV。运行时不需要管理员密码、第三方运行库或网络连接。

**兼容性：** 目前仅在 Apple M2 Max 上验证。传感器映射和面板中的芯片名称均针对 M2 Max，其他型号可能显示错误或缺失的读数。需要 macOS 14 或更高版本，不支持 Intel Mac。

## 直接安装（推荐）

**[下载 ThermoBar v1.0.0 安装包（DMG）](https://github.com/yuwade/ThermoBar/releases/download/v1.0.0/ThermoBar-1.0.0-arm64.dmg)** · [版本说明和 SHA-256 校验值](https://github.com/yuwade/ThermoBar/releases/tag/v1.0.0)

无需编译、安装 Xcode 或打开终端。请下载上方的 `.dmg` 文件，不要选 GitHub 自动生成的 Source code 压缩包。

1. 双击打开下载好的 `ThermoBar-1.0.0-arm64.dmg`。
2. 将 `ThermoBar.app` 拖到同一窗口中的 `Applications`（应用程序）文件夹。拷贝完成后推出磁盘映像。
3. 在访达「应用程序」中双击打开 ThermoBar。温度显示在屏幕顶部菜单栏，不会弹出主窗口。

**首次打开：** 此版本使用本地临时签名，没有 Apple Developer ID 签名或公证。若 macOS 提示无法验证开发者，请先核实下载来源。仅在确认文件可信且未被篡改时，才按 [Apple 官方说明](https://support.apple.com/zh-cn/102445) 前往「系统设置 → 隐私与安全性」选择「仍要打开」。如果提示应用已损坏或含恶意软件，请停止安装。

## 从源码安装（可选）

1. 在「终端」执行 `xcode-select --install` 安装 Apple 命令行开发工具。如果已经安装，可跳过这一步。
2. 等待安装完成，在「终端」逐行执行：

   ```zsh
   git clone https://github.com/yuwade/ThermoBar.git
   cd ThermoBar
   ./build.command
   open ThermoBar.app
   ```

3. 温度会出现在屏幕顶部菜单栏，程序坞不显示图标。之后直接双击生成的 `ThermoBar.app` 即可。也可以先退出应用，再将它拖入「应用程序」文件夹。

如果你用 GitHub 的 **Code → Download ZIP** 下载了源码，请先解压，在解压后的项目目录打开终端，执行 `zsh build.command`，然后双击 `ThermoBar.app`。源码包不包含预编译应用。

## 使用

1. 默认在菜单栏上下两行显示 CPU 和 GPU 当前温度；数字为四舍五入后的整数。指针悬停可查看一位小数。
2. 点温度展开面板。橙色是 CPU，青色是 GPU。选择最近 5 分钟、15 分钟或 1 小时，峰值和趋势按所选时间范围更新。曲线是本次运行期间的记录，刚打开时只有最右侧的数据点。
3. 面板可以将采样间隔改为 2、5、10、30、60 秒（默认 5 秒）。关掉「菜单栏双行显示」可换成一行较大文字。设置会保留到下次启动。
4. 「打开记录」在访达打开每日 CSV 文件夹。右下角电源按钮会退出并停止记录。

需要开机登录后自动运行时，可在「系统设置 → 通用 → 登录项与扩展」的「登录时打开」列表中添加 ThermoBar.app。本工具不会自动添加登录项。若菜单栏空间不足，尝试切换到访达，或减少其他菜单栏图标。

## 记录保存位置

`~/Library/Application Support/ThermoBar/Records/`

也可以在访达按 Shift + Command + G，输入上述路径。文件按本机日期命名为 `YYYY-MM-DD.csv`，可用 Numbers 或 Excel 打开。列依次是带时区的采样时间、CPU 温度、GPU 温度。某项暂时没有有效读数时，该列为空，面板上为 `--`。

睡眠或退出时不采样，不补写。再次启动后接着写当天文件，旧记录不会自动删除。默认间隔下全天约 0.7 MB。可直接归档或删除旧日期的 CSV。要卸载，请退出后将应用移到废纸篓；记录独立保留。

## 测量方式和限制

- 通过 IOKit 只读访问 AppleSMC，不控制风扇。CPU 优先读 `TCMb`，失效时取 M2 Max 有效核心读数的平均值。GPU 取 `Tg0f` 和 `Tg0j` 有效值的平均。
- 为排除本机空闲时出现的 4.63°C、6.70°C 等占位读数，逐项只接受 15 至 125°C 的有限值。这里的峰值指时间范围内采样值的最高值，不是最热核心的温度。
- 传感器键不是 Apple 公开保证稳定的接口，系统升级后可能变化。读数只适合日常观察。
- 键名与无效值处理参考：[OSHI 开发者对 M2 Max 的实测](https://github.com/vladkens/macmon/issues/12)、[Stats 的各代核心映射讨论](https://github.com/exelban/stats/issues/1703)。

## 本机重新构建

需要 Apple Silicon、macOS 14 或更高版本和 Xcode 命令行开发工具。退出正在运行的 ThermoBar，在项目目录执行：

```zsh
./build.command --test
./build.command
./ThermoBar.app/Contents/MacOS/ThermoBar --sample
open ThermoBar.app
```

`--test` 使用临时目录测试 CSV、异常值和曲线窗口；`--sample` 仅打印一次硬件读数，不写入记录。应用使用本机临时签名，未公证。

## 许可

本项目使用 [MIT 许可证](LICENSE)。
