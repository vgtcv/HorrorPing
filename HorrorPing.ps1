<#
.SYNOPSIS
    PowerShell 7 恐怖短片道具：伪造 ping 203.0.113.7 后逐步失控的终端画面。

.DESCRIPTION
    直接在真实的 PowerShell 7 / Windows Terminal 中运行。默认自动播放：
    清屏 -> 提示符 -> 自动输入 ping -> 请求超时 -> 正常回复 -> 突然红字 ->
    “已回来。” -> 红色乱码不断向下输出、铺满终端并持续滚动，
    期间时不时插入正常中文句子。

    本脚本不联网、不调用真正的 ping、不弹窗、不修改系统设置。
    播放中按 Esc 可随时结束；最终画面按 Esc 或 Enter 结束。

.PARAMETER Arm
    不自动播放。清屏后等待你在真实提示符里亲手输入 ping 203.0.113.7。
    这条命令会被临时拦截并播放画面，结束后自动恢复真正的 ping。

.PARAMETER Target
    ping 的目标地址，默认 203.0.113.7。Arm 模式下以你亲手输入的地址为准。

.PARAMETER Speed
    播放速度倍率。1 为正常，2 为两倍速，0.5 为半速。

.PARAMETER StartDelay
    自动模式下，提示符出现后等待多少秒再开始自动输入命令。

.PARAMETER HoldSeconds
    红色乱码开始向下滚动后最多持续多少秒自动结束。0 表示等待 Esc 或 Enter。

.EXAMPLE
    .\HorrorPing.ps1

.EXAMPLE
    .\HorrorPing.ps1 -Arm
    然后在真实提示符里输入：ping 203.0.113.7

.EXAMPLE
    .\HorrorPing.ps1 -Speed 0.8 -StartDelay 3
#>
[CmdletBinding()]
param(
    [switch]$Arm,

    [Parameter(DontShow = $true)]
    [switch]$FromArm,

    [ValidateRange(0.25, 5.0)]
    [double]$Speed = 1.0,

    [ValidateRange(0.0, 20.0)]
    [double]$StartDelay = 1.2,

    [ValidateRange(0.0, 86400.0)]
    [double]$HoldSeconds = 0.0,

    [ValidateNotNullOrEmpty()]
    [string]$Target = '203.0.113.7'
)

$ErrorActionPreference = 'Stop'

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw '请在 PowerShell 7 (pwsh) 中运行此脚本。'
}

# ---------------------------------------------------------------------------
# 基础常量与配色（ANSI / 24 位真彩色，Windows Terminal 与 pwsh 控制台均支持）
# ---------------------------------------------------------------------------
$script:ESC = [char]27
$script:NL = [string][char]13 + [string][char]10

$script:RESET = $script:ESC + '[0m'
$script:BANNER = $script:ESC + '[38;2;230;230;230m'
$script:FG = $script:ESC + '[38;2;212;212;212m'
$script:WHITE = $script:ESC + '[38;2;242;242;242m'
$script:RED = $script:ESC + '[38;2;255;42;42m'
$script:RED_SOFT = $script:ESC + '[38;2;235;28;28m'
$script:RED_BOLD = $script:ESC + '[1;38;2;255;72;72m'

$script:CLEAR = $script:ESC + '[2J' + $script:ESC + '[H'
$script:ALT_ON = $script:ESC + '[?1049h'
$script:ALT_OFF = $script:ESC + '[?1049l'
$script:HIDE_CURSOR = $script:ESC + '[?25l'
$script:SHOW_CURSOR = $script:ESC + '[?25h'

$script:Speed = [double]$Speed
$script:StartDelayMs = [double]($StartDelay * 1000.0)
$script:HoldSeconds = [double]$HoldSeconds
$script:Target = [string]$Target

$script:FinalDeadline = $null
$script:GbkEncoding = $null
$script:GlitchTokens = @()

$script:CanReadKeys = $false
try {
    $script:CanReadKeys = (-not [Console]::IsInputRedirected) -and (-not [Console]::IsOutputRedirected)
} catch {
    $script:CanReadKeys = $false
}

# 乱码与台词素材。想改内容，直接改下面这些数组即可。
# GlitchPhrases 会按“UTF-8 编码 -> GBK 解码”生成乱码；
# ExtraGlitchTokens 是经典乱码、异常字符和直接保留的成品乱码；
# CleanLines 是偶尔穿插进来的正常中文。
$script:GlitchPhrases = @(
    '别回头',
    '已回来',
    '请求超时',
    '走了走了',
    '嘻嘻',
    '一个嘴巴两个眼睛',
    '今天几号',
    '我出门往东走',
    '走了很久',
    '又看见我家的门',
    '我出门往东走 走了很久 又看见我家的门',
    '门开着',
    '我在里面',
    '我出门',
    '我在',
    '我就',
    '今天我们',
    '我在一个清幽的场所',
    '不要把這些告訴別人',
    '不要把这些告诉别人',
    '不要去敲霧裡的門',
    '不要去敲雾里的门',
    '不要替回來的人找東西',
    '不要替回来的人找东西',
    '不要用回來的人的名字進門',
    '不要用回来的人的名字进门',
    '不要問他們在哪',
    '不要问他们在哪',
    '違反了的，就留下來',
    '违反了的，就留下来'
)

# 经典乱码 / 异常字符 / 额外成品素材。
$script:ExtraGlitchTokens = @(
    '锟斤拷烫烫烫',
    '锟斤拷锟斤拷',
    '锟斤拷锘匡拷烫烫烫',
    '锘匡拷锟斤拷烫烫烫',
    '锟斤拷锟斤拷锟斤拷烫烫烫烫',
    '锘匡拷烫烫烫烫烫烫锟斤拷',
    '烫烫烫烫烫烫',
    '烫烫烫烫烫烫烫烫烫烫',
    '屯屯屯屯屯屯',
    '屯屯屯屯屯屯屯屯屯屯',
    '锘匡拷',
    '????锟斤拷烫烫烫????',
    '????�????',
    '???锟斤拷烫烫烫???',
    '锟斤拷烫烫烫㡀㢁㣅㥃??',
    '别回头',
    '浣犲幓鏊整簡璠勐达锛岈氨鐸欏濠杩欏敋鍚�',
    '濞濞婇獞滀績浜鸿繛鐣欒仈铻烘潯涔濇埧',
    '㡀㢁㣅㥃㕇㖃㗅㙈',
    '㚥㛂㜄㝋㟅㠁㡅㢉',
    '㣄㥂㧃㨍㪇㫛㬫㭒',
    '㮧㯝㰨㱼㲉㳓㴆㵋',
    '㶅㷐㸅㹁㺬㻇㼋ヽ'
)

# 正常中文素材：乱码流中会时不时插进来的可读句子。
$script:CleanLines = @(
    '我出门往东走 走了很久 又看见我家的门',
    '我出门往东走 走了很久 又看见我家的门',
    '我出门往东走 走了很久 又看见我家的门 门开着',
    '我出门往东走 又看见我家的门 门开着 我在里面',
    '我出门往东走 走了很久 又看见我家的门',
    '我出门往东走 又看见我家的门 门开着 我在里面',
    '我出门往东走 又看见我家的门 我在里面',
    '我出门 又看见我家的门 我在里面',
    '我出门往东走 又看见我家的门 门开着 我在里面',
    '我出门 又看见我家的门 我在里面',
    '我出门 我在里面',
    '我出门 又看见我家的门 我在里面',
    '我出门 我在里面',
    '我在里面',
    '我出门 我在里面 我在',
    '我在里面 我在',
    '我在 我在里面',
    '我在 我在',
    '不要把這些告訴別人。',
    '不要去敲霧裡的門。',
    '不要替回來的人找東西。',
    '不要用回來的人的名字進門。',
    '不要問他們在哪。',
    '違反了的，就留下來。',
    '天擦黑之前，门闩倒。（门好）',
    '外头有人敲门，莫开腔，先听倒。',
    '敲三哈、歇一哈、又敲三哈的，是隔壁子的人。',
    '一直敲一直敲的，莫开，哪个都莫开。',
    '莫去敲人家屋头的门。有事情，隔到院墙吼。',
    '雾头有人喊你奶名，莫答应。喊大名的才答应。（奶名就是小名）',
    '屋头哪个走失了，莫出去找。雾罩散了，他自己晓得转来。（转来=回来）',
    '转来的头三天不吃饭。',
    '问他今天好多号，他答不上来；问他跑哪去了，他就说“我在”。',
    '他要问你“哪个跟你说的”，你就说莫得哪个跟我说。',
    '这些只跟懂事的人说。不晓得的娃儿，莫教他。'
)

# ---------------------------------------------------------------------------
# 输出与节奏
# ---------------------------------------------------------------------------
function Write-Raw {
    param(
        [AllowEmptyString()]
        [string]$Text = ''
    )
    if ([string]::IsNullOrEmpty($Text)) { return }
    [Console]::Out.Write($Text)
    [Console]::Out.Flush()
}

function Write-LineColored {
    param(
        [string]$Text,
        [string]$Color
    )
    Write-Raw ($Color + $Text + $script:RESET + $script:NL)
}

function Wait-Ms {
    param([double]$Milliseconds)

    $total = [int][Math]::Round($Milliseconds / $script:Speed)
    if ($total -le 0) { return }

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($watch.ElapsedMilliseconds -lt $total) {
        if ($script:CanReadKeys) {
            while ([Console]::KeyAvailable) {
                $key = [Console]::ReadKey($true)
                if ($key.Key -eq [ConsoleKey]::Escape) {
                    throw [System.OperationCanceledException]::new('HorrorPing aborted by ESC.')
                }
            }
        }

        $remaining = $total - $watch.ElapsedMilliseconds
        if ($remaining -le 0) { break }
        $sleep = [int][Math]::Min(20, [Math]::Max(1, $remaining))
        Start-Sleep -Milliseconds $sleep
    }
}

# ---------------------------------------------------------------------------
# 窗口标题、控制台尺寸、提示符
# ---------------------------------------------------------------------------
function Get-WindowTitleSafe {
    try { return [string]$Host.UI.RawUI.WindowTitle } catch {}
    try { return [string][Console]::Title } catch {}
    return ''
}

function Set-WindowTitleSafe {
    param([string]$Title)
    if ([string]::IsNullOrEmpty($Title)) { return }
    try {
        $Host.UI.RawUI.WindowTitle = $Title
        return
    } catch {}
    try { [Console]::Title = $Title } catch {}
}

function Get-ShellTitle {
    $isAdmin = $false
    try {
        $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        $isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        $isAdmin = $false
    }

    $suffix = ''
    try {
        if ([Environment]::Is64BitProcess) { $suffix = ' (x64)' }
    } catch {}

    if ($isAdmin) { return '管理员:PowerShell 7' + $suffix }
    return 'PowerShell 7' + $suffix
}

function Get-Viewport {
    $width = 0
    $height = 0

    try {
        $width = [int][Console]::WindowWidth
        $height = [int][Console]::WindowHeight
    } catch {
        $width = 0
        $height = 0
    }

    if ($width -le 0 -or $height -le 0) {
        try {
            $size = $Host.UI.RawUI.WindowSize
            $width = [int]$size.Width
            $height = [int]$size.Height
        } catch {
            $width = 0
            $height = 0
        }
    }

    if ($width -le 0) { $width = 120 }
    if ($height -le 0) { $height = 30 }
    return @{ Width = $width; Height = $height }
}

function Get-PromptText {
    $user = $env:USERNAME
    if ([string]::IsNullOrWhiteSpace($user)) { $user = 'User' }
    return 'PS C:\Users\' + $user + '> '
}

function Show-ShellBanner {
    $version = $PSVersionTable.PSVersion.ToString()
    Write-LineColored -Text ('PowerShell ' + $version) -Color $script:BANNER
}

function Invoke-AutoTyping {
    param([string]$Prompt)

    Write-Raw ($script:WHITE + $Prompt)
    Wait-Ms -Milliseconds $script:StartDelayMs

    $command = 'ping ' + $script:Target
    $delays = @(64, 92, 57, 78, 70, 60, 85, 52, 74, 66, 88, 53, 72, 62, 83, 58, 76, 61, 80, 59)
    for ($i = 0; $i -lt $command.Length; $i++) {
        Write-Raw ([string]$command[$i])
        Wait-Ms -Milliseconds ([double]$delays[$i % $delays.Count])
    }

    Wait-Ms -Milliseconds 240
    Write-Raw ($script:RESET + $script:NL)
}

# ---------------------------------------------------------------------------
# 文本宽度：中文按 2 格计算，保证每一行都恰好在一个终端行内，不触发意外换行
# ---------------------------------------------------------------------------
function Get-CellWidth {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }

    $width = 0
    for ($i = 0; $i -lt $Text.Length; $i++) {
        if ([char]::IsHighSurrogate($Text[$i]) -and ($i + 1) -lt $Text.Length) {
            $width += 2
            $i++
            continue
        }

        $code = [int]$Text[$i]
        if (($code -ge 0x1100 -and $code -le 0x115F) -or
            ($code -ge 0x2E80 -and $code -le 0xA4CF) -or
            ($code -ge 0xAC00 -and $code -le 0xD7A3) -or
            ($code -ge 0xF900 -and $code -le 0xFAFF) -or
            ($code -ge 0x2010 -and $code -le 0x2027) -or
            ($code -ge 0xFE30 -and $code -le 0xFE4F) -or
            ($code -ge 0xFF00 -and $code -le 0xFF60) -or
            ($code -ge 0xFFE0 -and $code -le 0xFFE6)) {
            # 0x2010-0x2027 包含中文里常见的引号、省略号、破折号；按 2 格保守计算。
            $width += 2
        } else {
            $width += 1
        }
    }
    return $width
}

function Format-CellRow {
    param(
        [string]$Token,
        [int]$Width
    )

    if ([string]::IsNullOrEmpty($Token)) { return '' }
    $limit = [Math]::Max(1, $Width - 1)

    if ((Get-CellWidth -Text $Token) -gt $limit) {
        $builder = [System.Text.StringBuilder]::new()
        $usedCells = 0
        for ($i = 0; $i -lt $Token.Length; $i++) {
            $ch = [string]$Token[$i]
            if ([char]::IsHighSurrogate($Token[$i]) -and ($i + 1) -lt $Token.Length) {
                $ch = [string]$Token[$i] + [string]$Token[$i + 1]
            }
            $cellWidth = Get-CellWidth -Text $ch
            if (($usedCells + $cellWidth) -gt $limit) { break }
            [void]$builder.Append($ch)
            $usedCells += $cellWidth
            if ($ch.Length -eq 2) { $i++ }
        }
        $Token = $builder.ToString()
        if ([string]::IsNullOrEmpty($Token)) { return '' }
    }

    $tokenWidth = Get-CellWidth -Text $Token
    if ($tokenWidth -le 0) { return '' }

    $count = [int][Math]::Floor(($limit + 1) / ($tokenWidth + 1))
    if ($count -lt 1) { $count = 1 }
    if ($count -eq 1) { return $Token }

    $used = $count * $tokenWidth + ($count - 1)
    $left = [Math]::Max(0, $limit - $used)
    $extra = [int][Math]::Floor($left / ($count - 1))
    $rem = [int]($left % ($count - 1))
    $gapNormal = ' ' * (1 + $extra)
    $gapWide = ' ' * (2 + $extra)

    $parts = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt ($count - 1); $i++) {
        $parts.Add($Token)
        if ($i -lt $rem) { $parts.Add($gapWide) } else { $parts.Add($gapNormal) }
    }
    $parts.Add($Token)
    return ($parts -join '')
}

function Split-CellText {
    param(
        [string]$Text,
        [int]$Width
    )

    $limit = [Math]::Max(1, $Width - 1)
    $segments = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrEmpty($Text)) {
        $segments.Add(' ')
        return $segments.ToArray()
    }

    $builder = [System.Text.StringBuilder]::new()
    $cells = 0
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $ch = [string]$Text[$i]
        $extraStep = 0
        if ([char]::IsHighSurrogate($Text[$i]) -and ($i + 1) -lt $Text.Length) {
            $ch = [string]$Text[$i] + [string]$Text[$i + 1]
            $extraStep = 1
        }

        $cellWidth = Get-CellWidth -Text $ch
        if (($cells + $cellWidth) -gt $limit -and $builder.Length -gt 0) {
            $segments.Add($builder.ToString())
            [void]$builder.Clear()
            $cells = 0
        }

        [void]$builder.Append($ch)
        $cells += $cellWidth
        $i += $extraStep
    }

    if ($builder.Length -gt 0) { $segments.Add($builder.ToString()) }
    if ($segments.Count -eq 0) { $segments.Add(' ') }
    return $segments.ToArray()
}

# ---------------------------------------------------------------------------
# GBK <-> UTF-8 乱码素材
# ---------------------------------------------------------------------------
function ConvertTo-GbkMojibake {
    param([string]$Text)

    if ($null -eq $script:GbkEncoding) { return $Text }
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
        return $script:GbkEncoding.GetString($bytes)
    } catch {
        return $Text
    }
}

function Get-GlitchTokens {
    $tokens = [System.Collections.Generic.List[string]]::new()

    foreach ($phrase in $script:GlitchPhrases) {
        $mojibake = ConvertTo-GbkMojibake -Text $phrase
        if (-not [string]::IsNullOrEmpty($mojibake)) {
            if (-not $tokens.Contains($mojibake)) { $tokens.Add($mojibake) }
            if ($mojibake.EndsWith('?')) {
                $alt = $mojibake.Substring(0, $mojibake.Length - 1) + [char]0xFFFD
                if (-not $tokens.Contains($alt)) { $tokens.Add($alt) }
            }
        }
    }

    foreach ($extra in $script:ExtraGlitchTokens) {
        if (-not [string]::IsNullOrEmpty($extra) -and -not $tokens.Contains($extra)) {
            $tokens.Add($extra)
        }
    }

    return $tokens.ToArray()
}

function Initialize-Scene {
    try {
        [System.Text.Encoding]::RegisterProvider([System.Text.CodePagesEncodingProvider]::Instance)
        $script:GbkEncoding = [System.Text.Encoding]::GetEncoding(936)
    } catch {
        $script:GbkEncoding = $null
    }

    $script:GlitchTokens = @(Get-GlitchTokens)
    $script:FinalDeadline = $null
}

# ---------------------------------------------------------------------------
# 最终阶段：红色乱码不断向下输出，直到 Esc / Enter
# ---------------------------------------------------------------------------
function Get-MixedStreamLine {
    param(
        [int]$Width,
        [System.Random]$Rng,
        [int]$MinPieces = 2,
        [int]$MaxPieces = 4
    )

    $limit = [Math]::Max(1, $Width - 1)
    $pieces = $Rng.Next($MinPieces, $MaxPieces + 1)
    $parts = [System.Collections.Generic.List[string]]::new()
    $cells = 0

    for ($i = 0; $i -lt $pieces; $i++) {
        $token = [string]$script:GlitchTokens[$Rng.Next($script:GlitchTokens.Count)]
        $tokenWidth = Get-CellWidth -Text $token
        $separator = 0
        if ($parts.Count -gt 0) { $separator = 1 }

        if (($cells + $separator + $tokenWidth) -gt $limit) {
            if ($parts.Count -eq 0) {
                return (Format-CellRow -Token $token -Width $Width)
            }
            break
        }

        if ($parts.Count -gt 0) { $cells += 1 }
        $parts.Add($token)
        $cells += $tokenWidth
    }

    if ($parts.Count -eq 0) { return ' ' }

    $line = ($parts -join ' ')
    $indent = $Rng.Next(0, 3)
    if ($indent -gt 0 -and ($cells + $indent) -le $limit) {
        $line = (' ' * $indent) + $line
    }
    return $line
}

function Get-StreamLine {
    param(
        [int]$Width,
        [System.Random]$Rng
    )

    $roll = $Rng.Next(100)

    if ($roll -lt 5) { return ' ' }

    if ($roll -lt 60) {
        $token = [string]$script:GlitchTokens[$Rng.Next($script:GlitchTokens.Count)]
        return (Format-CellRow -Token $token -Width $Width)
    }

    if ($roll -lt 88) {
        return (Get-MixedStreamLine -Width $Width -Rng $Rng -MinPieces 2 -MaxPieces 4)
    }

    return (Get-MixedStreamLine -Width $Width -Rng $Rng -MinPieces 1 -MaxPieces 1)
}

function Test-FinalStop {
    if ($null -ne $script:FinalDeadline -and [DateTime]::UtcNow -ge $script:FinalDeadline) {
        return $true
    }

    if ($script:CanReadKeys) {
        while ([Console]::KeyAvailable) {
            $key = [Console]::ReadKey($true)
            if ($key.Key -eq [ConsoleKey]::Escape -or $key.Key -eq [ConsoleKey]::Enter) {
                return $true
            }
        }
    }
    return $false
}

function Wait-FinalMs {
    param([double]$Milliseconds)

    $total = [int][Math]::Round($Milliseconds / $script:Speed)
    if ($total -le 0) { return (Test-FinalStop) }

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($watch.ElapsedMilliseconds -lt $total) {
        if (Test-FinalStop) { return $true }
        $remaining = $total - $watch.ElapsedMilliseconds
        if ($remaining -le 0) { break }
        $sleep = [int][Math]::Min(20, [Math]::Max(1, $remaining))
        Start-Sleep -Milliseconds $sleep
    }
    return (Test-FinalStop)
}

function Invoke-FinalStream {
    $viewport = Get-Viewport
    $width = [int]$viewport.Width

    $deadline = $null
    if ($script:HoldSeconds -gt 0) {
        $deadline = [DateTime]::UtcNow.AddSeconds($script:HoldSeconds)
    } elseif (-not $script:CanReadKeys) {
        # 非交互运行（例如重定向到文件）时避免无限挂起。
        $deadline = [DateTime]::UtcNow.AddSeconds(6)
    }
    $script:FinalDeadline = $deadline

    Write-Raw $script:HIDE_CURSOR
    $rng = [System.Random]::new(20301137)
    $lines = 0
    $sinceClean = 0
    $cleanEvery = $rng.Next(14, 30)

    while ($true) {
        if (Test-FinalStop) { break }

        # 差不多每隔十几到三十行乱码，插入一句正常中文。
        if ($script:CleanLines.Count -gt 0 -and $sinceClean -ge $cleanEvery) {
            $cleanLine = [string]$script:CleanLines[$rng.Next($script:CleanLines.Count)]
            $segments = @(Split-CellText -Text $cleanLine -Width $width)

            foreach ($segment in $segments) {
                if (Test-FinalStop) { return }
                Write-Raw ($script:RED + $segment + $script:RESET + $script:NL)
                $lines++
                $delay = 34 + $rng.Next(0, 22)
                if (Wait-FinalMs -Milliseconds $delay) { return }
            }

            $sinceClean = 0
            $cleanEvery = $rng.Next(14, 30)
            continue
        }

        $line = Get-StreamLine -Width $width -Rng $rng
        if ([string]::IsNullOrEmpty($line)) { $line = ' ' }

        $color = $script:RED
        if ($rng.Next(100) -lt 28) { $color = $script:RED_SOFT }

        Write-Raw ($color + $line + $script:RESET + $script:NL)

        $lines++
        $sinceClean++
        $delay = 32 + $rng.Next(0, 21)
        if ($lines -gt 1 -and $rng.Next(100) -lt 7) {
            $delay += $rng.Next(120, 300)
        }
        if (Wait-FinalMs -Milliseconds $delay) { break }
    }
}

# ---------------------------------------------------------------------------
# ping 输出
# ---------------------------------------------------------------------------
function Invoke-PingPart {
    $target = $script:Target

    Wait-Ms -Milliseconds 260
    Write-LineColored -Text ('正在 Ping ' + $target + ' 具有 32 字节的数据:') -Color $script:FG

    Wait-Ms -Milliseconds 700
    Write-LineColored -Text '请求超时。' -Color $script:FG

    Wait-Ms -Milliseconds 820
    Write-LineColored -Text '请求超时。' -Color $script:FG

    Wait-Ms -Milliseconds 640
    Write-LineColored -Text ('来自 ' + $target + ' 的回复: 字节=32 时间=18ms TTL=52') -Color $script:FG

    Wait-Ms -Milliseconds 560
    Write-LineColored -Text ('来自 ' + $target + ' 的回复: 字节=32 时间=17ms TTL=52') -Color $script:FG

    Wait-Ms -Milliseconds 620
    Write-LineColored -Text ('来自 ' + $target + ' 的回复: 字节=32 时间<1ms TTL=64') -Color $script:RED

    Wait-Ms -Milliseconds 600
    Write-LineColored -Text '已回来。' -Color $script:RED_BOLD

    Wait-Ms -Milliseconds 520
}

# ===========================================================================
# 入口
# ===========================================================================

# 1) Arm 模式下，被真实提示符里的 ping 调用：只负责播放，不打印提示符或横幅。
if ($FromArm) {
    try {
        Initialize-Scene
        Invoke-PingPart
        Invoke-FinalStream
    } catch [System.OperationCanceledException] {
        # 按 Esc 结束
    } finally {
        Write-Raw ($script:RESET + $script:SHOW_CURSOR + $script:CLEAR)
    }
    return
}

# 2) 进入“等待亲手输入 ping”的模式。
if ($Arm) {
    $originalTitle = Get-WindowTitleSafe

    $global:__HorrorPingOptions = @{
        ScriptPath    = [string]$PSCommandPath
        Speed         = [double]$Speed
        HoldSeconds   = [double]$HoldSeconds
        Target        = [string]$Target
        OriginalTitle = [string]$originalTitle
    }

    function global:Invoke-HorrorPing {
        $opts = $global:__HorrorPingOptions
        try {
            if ($null -eq $opts) { return }

            # 如果你亲手输入的是 ping 别的地址，就以你输入的为准。
            $typedTarget = [string]$opts.Target
            foreach ($arg in $args) {
                $argText = [string]$arg
                if (-not $argText.StartsWith('-')) {
                    $typedTarget = $argText
                    break
                }
            }
            if ([string]::IsNullOrWhiteSpace($typedTarget)) {
                $typedTarget = '203.0.113.7'
            }

            $sceneArgs = @{
                FromArm     = $true
                Speed       = [double]$opts.Speed
                HoldSeconds = [double]$opts.HoldSeconds
                Target      = $typedTarget
            }
            & ([string]$opts.ScriptPath) @sceneArgs
        } finally {
            # 恢复真正的 ping。
            try {
                $alias = Get-Alias -Name ping -ErrorAction SilentlyContinue
                if ($null -ne $alias -and $alias.Definition -eq 'Invoke-HorrorPing') {
                    Remove-Item -Path 'Alias:\ping' -ErrorAction SilentlyContinue
                }
            } catch {}

            try {
                $esc = [char]27
                [Console]::Out.Write($esc + '[0m' + $esc + '[?25h')
                [Console]::Out.Flush()
            } catch {}

            if ($null -ne $opts -and -not [string]::IsNullOrEmpty([string]$opts.OriginalTitle)) {
                try {
                    $Host.UI.RawUI.WindowTitle = [string]$opts.OriginalTitle
                } catch {
                    try { [Console]::Title = [string]$opts.OriginalTitle } catch {}
                }
            }

            $global:__HorrorPingOptions = $null
        }
    }

    Set-Alias -Name ping -Value Invoke-HorrorPing -Scope Global -Force

    Write-Raw ($script:CLEAR + $script:RESET + $script:SHOW_CURSOR)
    Set-WindowTitleSafe (Get-ShellTitle)
    Show-ShellBanner
    return
}

# 3) 默认：在真实 PowerShell 7 窗口内自动播放。
$originalTitle = Get-WindowTitleSafe
try {
    # 进入备用屏幕缓冲区，播放结束后还原原来的命令行。
    Write-Raw ($script:ALT_ON + $script:RESET + $script:CLEAR + $script:SHOW_CURSOR)
    Set-WindowTitleSafe (Get-ShellTitle)
    Initialize-Scene

    Show-ShellBanner
    Invoke-AutoTyping -Prompt (Get-PromptText)
    Invoke-PingPart
    Invoke-FinalStream
} catch [System.OperationCanceledException] {
    # 按 Esc 结束
} finally {
    Write-Raw ($script:RESET + $script:SHOW_CURSOR + $script:ALT_OFF)
    Set-WindowTitleSafe $originalTitle
}
