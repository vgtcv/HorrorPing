# HorrorPing

**PowerShell 7 终端恐怖短片道具** —— 在真正的 PowerShell 7 窗口里伪造一次逐渐失控的 `ping`。  
*A terminal horror prop for PowerShell 7.*

不需要 Python，不用另开假终端窗口，没有 UAC 弹窗，没有声音。不联网、不调用真正的 `ping`、不访问摄像头或麦克风、不修改系统设置。

> ⚠️ 画面包含快速滚动的红色文字；对闪光或密集文字敏感的观众请注意。

## 快速开始

需要 **Windows 10 / 11** 和 **PowerShell 7**（`pwsh.exe`，不是系统自带的 Windows PowerShell 5.1）。  
还没安装 PowerShell 7？到 <https://aka.ms/powershell> 下载，或运行：

```powershell
winget install --id Microsoft.PowerShell --source winget
```

**玩法：**

1. 点击本页右上角的 **Code → Download ZIP** 下载并解压（或者 `git clone` 本仓库）。
2. 双击 **Start-HorrorPing.bat**。
3. 看到干净的 PowerShell 提示符后，亲手输入：
   ```powershell
   ping 203.0.113.7
   ```
4. 按回车开始播放；最后按 **Esc** 或 **Enter** 结束，真正的 `ping` 会自动恢复。

`Start-HorrorPing.bat` 会自动寻找 PowerShell 7、绕过当前进程的执行策略、把提示符切到用户目录，并进入待机模式等你输入 `ping`。

> 如果从网络下载后 Windows 弹出安全提示，请先确认来源。脚本完全公开，可以直接查看 [HorrorPing.ps1](HorrorPing.ps1) 和 [Start-HorrorPing.bat](Start-HorrorPing.bat)。

## 效果顺序

1. 清屏，显示 `PowerShell 7.x.x` 和提示符
2. 输入 `ping 203.0.113.7`
3. `请求超时。` ×2 → 正常回复 ×2
4. 下一条回复突然变红 → `已回来。`
5. 红色乱码一行接一行**向下输出**（如 `鎴戝嚭闂ㄥ線涓滆蛋`、`涓嶈鍘绘暡闇ц！鐨勯杸`、`锟斤拷烫烫烫`），持续滚动
6. 乱码之间会时不时穿插**正常中文**，例如 `我出门往东走 走了很久 又看见我家的门`、`我在里面`、`不要把這些告訴別人。`、`雾头有人喊你奶名，莫答应。喊大名的才答应。` 等
7. 旧内容不断被顶出屏幕，最终整个终端都是不断向下滚动的红色乱码和偶尔出现的正常中文
8. 按 `Esc` 或 `Enter` 结束

## 手动运行

不想用 bat，或者想自己在 Windows Terminal 的 PowerShell 7 标签页里运行：

1. 在 PowerShell 7 中进入仓库目录（`HorrorPing.ps1` 所在目录）。
2. 如果执行策略拦截 `.ps1`，只对当前窗口放行：

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
```

3. 进入“亲手输入”的待机模式：

```powershell
.\HorrorPing.ps1 -Arm
```

4. 画面清空、出现干净提示符后，亲手输入：

```powershell
ping 203.0.113.7
```

回车即开始播放。这条 `ping` 被临时拦截，不会真的联网；结束后真正的 `ping` 自动恢复。

- 也可以输入其他目标，例如 `ping 192.0.2.10 -t`，输出会使用你输入的地址。
- 如果进入待机后不打算播放，输入 `Remove-Item Alias:\ping` 回车即可还原，或直接关闭窗口。
- 如果想让真实提示符显示成 `PS C:\Users\你的用户名>`，可以先 `cd ~`，再用脚本的完整路径运行（把路径换成你的实际解压位置）：

```powershell
& "C:\path\to\HorrorPing\HorrorPing.ps1" -Arm
```

### 自动播放

```powershell
.\HorrorPing.ps1
```

脚本会进入终端的备用屏幕，自动显示版本行、提示符，并逐字输入 `ping 203.0.113.7`，播放结束后恢复原来的提示符。按 `Esc` 可随时退出。

也可以用子进程启动：

```powershell
pwsh -NoLogo -ExecutionPolicy Bypass -File .\HorrorPing.ps1
```

> `-Arm` 模式不要通过 `-File` 另起进程运行：那个 PowerShell 在脚本返回后会退出，等待输入的命令就无法使用了。请在已经打开的 PowerShell 7 提示符里直接运行。

## 参数

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `-Arm` | 关 | 待机，等你在真实提示符里亲手输入 `ping ...` |
| `-Target` | `203.0.113.7` | 自动模式的目标地址；`-Arm` 模式以你输入的地址为准 |
| `-Speed` | `1` | 播放速度倍率（0.25 ~ 5）。`0.8` 更慢，`1.2` 更快 |
| `-StartDelay` | `1.2` | 自动模式中，提示符出现后等待多少秒开始输入 |
| `-HoldSeconds` | `0` | 红色乱码开始滚动后最多持续多少秒自动结束，`0` 表示等待 Esc/Enter |

`Start-HorrorPing.bat` 也能传参数，例如在 cmd 中运行 `Start-HorrorPing.bat -Speed 0.8` 或 `Start-HorrorPing.bat -HoldSeconds 20`（双击时无法带参数）。

示例：

```powershell
# 慢一点；提示符出现后多等 3 秒再开始自动输入
.\HorrorPing.ps1 -Speed 0.8 -StartDelay 3

# 亲手输入版：乱码开始滚动后最多 20 秒自动结束
.\HorrorPing.ps1 -Arm -HoldSeconds 20

# 换一个目标地址（-Arm 模式下直接手输其他地址即可）
.\HorrorPing.ps1 -Target 192.0.2.10
```

## 拍摄建议

- 用 `-Arm` 或 bat 可以让镜头里真的出现“手打 `ping 203.0.113.7` 回车”的过程；用自动模式更稳定，适合反复重拍。
- 先用 `F11` 或最大化把 Windows Terminal 铺满，再运行。每行乱码会按当前窗口宽度生成，避免意外折行；播放中尽量不要改变窗口大小。
- 默认字体（Cascadia Mono / Consolas 及中文后备字体）即可。部分生僻乱码字显示成方框是正常现象。
- 脚本没有声音，直接手机拍屏即可。
- 想更压抑可以把速度降到 `0.7` 左右；自动模式可把 `-StartDelay` 调到 `3`，留出开拍时间。
- 最终阶段会一直向下滚动；按 `Esc` 或 `Enter` 才停。手机录制时可以在红字铺满后再多录几秒。

## 常见问题

**双击 bat 提示找不到 PowerShell 7？**  
安装 PowerShell 7 后重新双击；系统自带的 `powershell.exe`（5.1）不能运行本脚本。也可以先用 `where pwsh` 检查是否在 PATH 中。

**提示“禁止运行脚本”？**  
使用 `Start-HorrorPing.bat` 会自动绕过本次进程的执行策略。手动运行时执行 `Set-ExecutionPolicy -Scope Process Bypass -Force` 后再运行。

**双击 bat 打开的是旧版控制台，不是 Windows Terminal？**  
可以把 Windows 11 的默认终端设为 Windows Terminal，或者直接打开 Windows Terminal 的 PowerShell 7 标签页，按“手动运行”操作。

**文字挤在一行 / 没有铺满？**  
把终端窗口最大化或按 `F11` 全屏后再开始播放；播放过程中不要调整窗口大小。

## 自定义

打开 [HorrorPing.ps1](HorrorPing.ps1)：

- 改乱码台词：修改开头的 `$script:GlitchPhrases`（会按 UTF-8 → GBK 自动生成乱码）和 `$script:ExtraGlitchTokens`（`锟斤拷烫烫烫` 等经典素材）。
- 改穿插的正常中文：修改开头的 `$script:CleanLines`。
- 改正常中文出现的频率：修改 `Invoke-FinalStream` 里的 `$cleanEvery = $rng.Next(14, 30)`（数字表示每输出多少行乱码后插入一句正常中文）。
- 改颜色：修改开头 `$script:RED`、`$script:RED_SOFT`、`$script:RED_BOLD` 里的 RGB 值。
- 改 `已回来。`、超时次数、正常回复时间：修改 `Invoke-PingPart`。
- 改自动输入节奏：修改 `Invoke-AutoTyping` 里的 `$delays` 数组。
- 改乱码流的出现比例和行类型：修改 `Get-StreamLine` 里的 `$roll` 判断。
- 改乱码流的滚动速度与停顿：修改 `Invoke-FinalStream` 里的 `$delay` 毫秒数。

## 文件

- [HorrorPing.ps1](HorrorPing.ps1)：PowerShell 7 主脚本
- [Start-HorrorPing.bat](Start-HorrorPing.bat)：一键启动并进入待机
- [LICENSE](LICENSE)：MIT 许可证

## 说明

- 目标 `203.0.113.7` 属于保留的文档地址段（TEST-NET-3）。脚本不会发起任何网络请求，也不会真正调用系统 `ping`。
- 没有 UAC、没有弹窗、不会访问摄像头或麦克风、不会修改系统设置。
- `-Arm` 只在当前 PowerShell 会话中临时创建一个名为 `ping` 的别名；播放结束、按 Esc 或关闭窗口后即消失。
- 这是一个用于短片拍摄和娱乐的终端画面道具，请勿用于欺骗或惊吓不知情的人。

## English

HorrorPing is a harmless PowerShell 7 prop for short horror films. It fakes a `ping 203.0.113.7` session that turns red, then endlessly streams corrupted Chinese mojibake mixed with readable lines.

**Requirements:** Windows 10/11 and PowerShell 7 (`pwsh.exe`). No network access, real `ping`, UAC, popups, audio, or telemetry.

1. Download this repository (Code → Download ZIP) and extract it.
2. Double-click `Start-HorrorPing.bat`.
3. When the clean prompt appears, type `ping 203.0.113.7` and press Enter.
4. Press `Esc` or `Enter` to stop.

## License

[MIT](LICENSE)
