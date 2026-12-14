param(
    [Parameter(Mandatory = $false)]
    [string]$VersionTag = "v2.4.7",
    [Parameter(Mandatory = $false)]
    [string]$GodotCli = "C:\Users\Lilywit\.gemini\antigravity\brain\e28668f0-3aed-464c-8524-db920a561155\scratch\godot-4.7.2\Godot_v4.7.2-stable_win64.exe"
)

$ErrorActionPreference = "Stop"
$GodotDir = Split-Path -Parent $PSScriptRoot
$RepoRoot = Split-Path -Parent $GodotDir
$WinOutDir = Join-Path $GodotDir "build\windows"
$WebOutDir = Join-Path $GodotDir "build\web"
$ExePath = Join-Path $WinOutDir "WhiteRoom.exe"
$ZipPath = Join-Path $GodotDir "build\WhiteRoom_Godot4_Win64.zip"
$ExportLog = Join-Path $GodotDir "build\export_release.log"

New-Item -ItemType Directory -Force $WinOutDir | Out-Null
New-Item -ItemType Directory -Force $WebOutDir | Out-Null

Write-Host "[1/6] 导出 Windows 64 位单文件免解压客户端 WhiteRoom.exe..."
$pWin = Start-Process -FilePath $GodotCli -ArgumentList @("--headless", "--path", "`"$GodotDir`"", "--export-release", "`"Windows Desktop`"", "`"$ExePath`"", "--log-file", "`"$ExportLog`"") -PassThru -NoNewWindow
if (-not $pWin.WaitForExit(180000)) { Stop-Process -Id $pWin.Id -Force; throw "Timed out exporting WhiteRoom.exe" }
if (-not (Test-Path $ExePath)) { throw "Failed to export WhiteRoom.exe" }
Compress-Archive -Path $ExePath -DestinationPath $ZipPath -Force

# 同步放置体验入口客户端到本地根目录与 demo/ 显眼位置（发行版严格内嵌单一真源 res://data/game_data.json）
Copy-Item -Path $ExePath -Destination (Join-Path $RepoRoot "白屋 · 体验入口.exe") -Force
Copy-Item -Path $ExePath -Destination (Join-Path $RepoRoot "demo\白屋 · 体验入口.exe") -Force

Write-Host "[2/6] 导出 WebAssembly 在线发布版..."
$WebIndex = Join-Path $WebOutDir "index.html"
$pWeb = Start-Process -FilePath $GodotCli -ArgumentList @("--headless", "--path", "`"$GodotDir`"", "--export-release", "`"Web`"", "`"$WebIndex`"", "--log-file", "`"$ExportLog`"") -PassThru -NoNewWindow
if (-not $pWeb.WaitForExit(180000)) { Stop-Process -Id $pWeb.Id -Force; throw "Timed out exporting Web build" }
Set-Content -Path (Join-Path $WebOutDir ".nojekyll") -Value "" -Encoding UTF8

Write-Host "[3/6] 同步更新 demo/ 与根目录显眼发布入口版本号 ($VersionTag)..."
$TargetDocs = @(
    (Join-Path $RepoRoot "README.md"),
    (Join-Path $RepoRoot "demo\README.md"),
    (Join-Path $RepoRoot "demo\00_最新正式版下载与在线游玩入口.md"),
    (Join-Path $GodotDir "README.md")
)
foreach ($doc in $TargetDocs) {
    if (Test-Path $doc) {
        $raw = Get-Content -Path $doc -Raw -Encoding UTF8
        $updated = $raw
        $patterns = @(
            '(?<=最新发布版 `)v\d+\.\d+\.\d+',
            '(?<=正式版 · `)v\d+\.\d+\.\d+',
            '(?<=^## `)v\d+\.\d+\.\d+(?=` 最新版核心特性)',
            '(?<=当前最新发布版本\*\*：`)v\d+\.\d+\.\d+',
            '(?<=### `)v\d+\.\d+\.\d+(?=` 实机运行画面)',
            '(?<=\*\s*`)v\d+\.\d+\.\d+(?=` 最新正式版\*\*)',
            '(?<=^## `)v\d+\.\d+\.\d+(?=` 正式版核心升级)',
            '(?<=正式版工程 `)v\d+\.\d+\.\d+',
            '(?<=^## `)v\d+\.\d+\.\d+(?=` 实机画面预览)'
        )
        foreach ($pat in $patterns) {
            $updated = [regex]::Replace($updated, $pat, $VersionTag, [System.Text.RegularExpressions.RegexOptions]::Multiline)
        }
        if ($updated -ne $raw) {
            [System.IO.File]::WriteAllText($doc, $updated, (New-Object System.Text.UTF8Encoding($false)))
        }
    }
}

Write-Host "[4/6] 部署在线版到 gh-pages 分支..."
$TempGhPages = Join-Path ([System.IO.Path]::GetTempPath()) ("whiteroom_ghpages_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $TempGhPages | Out-Null
Copy-Item -Path (Join-Path $WebOutDir "*") -Destination $TempGhPages -Recurse -Force
Push-Location $TempGhPages
git init -b gh-pages
git config user.name "Lilywittt"
git config user.email "lilywittt@users.noreply.github.com"
git add -A
git commit -m "Deploy White Room Godot 4 Web release $VersionTag"
$OriginUrl = git -C $RepoRoot remote get-url origin
git remote add origin $OriginUrl
git push -f origin gh-pages
Pop-Location
Remove-Item -Recurse -Force $TempGhPages

Write-Host "[5/6] 上传单文件 WhiteRoom.exe 与压缩包至 GitHub Releases ($VersionTag)..."
Push-Location $RepoRoot
$ErrorActionPreference = "Continue"
$existing = gh release view $VersionTag 2>&1
$hasRel = ($LASTEXITCODE -eq 0)
$ErrorActionPreference = "Stop"
if ($hasRel) {
    gh release upload $VersionTag $ExePath $ZipPath --clobber
} else {
    gh release create $VersionTag $ExePath $ZipPath --title "《白屋 · 逃离圣心医院》正式发布版 $VersionTag" --notes "最新正式发布版客户端：可直接下载单文件免解压 WhiteRoom.exe 双击启动游戏，或下载压缩包 WhiteRoom_Godot4_Win64.zip。本地目录统一提供《白屋 · 体验入口.exe》，同时支持浏览器在线直开试玩：https://lilywittt.github.io/the-White-Room/" --latest
}
Pop-Location

Write-Host "[6/6] 发布完成：本地根目录与 demo/ 已放置《白屋 · 体验入口.exe》，GitHub Releases 与 GitHub Pages 均已同步至 $VersionTag"
