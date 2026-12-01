param(
    [Parameter(Mandatory = $false)]
    [string]$VersionTag = "v2.1.0",
    [Parameter(Mandatory = $false)]
    [string]$GodotCli = "F:\苍白有瑕的囚笼_淘汰版\技术实现\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe"
)

$ErrorActionPreference = "Stop"
$GodotDir = Split-Path -Parent $PSScriptRoot
$RepoRoot = Split-Path -Parent $GodotDir
$WinOutDir = Join-Path $GodotDir "build\windows"
$WebOutDir = Join-Path $GodotDir "build\web"
$ExePath = Join-Path $WinOutDir "WhiteRoom.exe"
$ZipPath = Join-Path $GodotDir "build\WhiteRoom_Godot4_Win64.zip"

New-Item -ItemType Directory -Force $WinOutDir | Out-Null
New-Item -ItemType Directory -Force $WebOutDir | Out-Null

Write-Host "[1/6] 导出 Windows 64 位单文件免解压客户端 WhiteRoom.exe..."
& $GodotCli --headless --path $GodotDir --export-release "Windows Desktop" $ExePath
if (-not (Test-Path $ExePath)) { throw "Failed to export WhiteRoom.exe" }
Compress-Archive -Path $ExePath -DestinationPath $ZipPath -Force

# 同步放置正式游戏名称客户端到本地根目录与 demo/ 显眼位置
Copy-Item -Path $ExePath -Destination (Join-Path $RepoRoot "白屋 · 逃离圣心医院.exe") -Force
Copy-Item -Path $ExePath -Destination (Join-Path $RepoRoot "demo\白屋 · 逃离圣心医院.exe") -Force

Write-Host "[2/6] 导出 WebAssembly 在线发布版..."
& $GodotCli --headless --path $GodotDir --export-release "Web" (Join-Path $WebOutDir "index.html")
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
        $updated = [regex]::Replace($raw, 'v\d+\.\d+\.\d+', $VersionTag)
        [System.IO.File]::WriteAllText($doc, $updated, (New-Object System.Text.UTF8Encoding($false)))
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
    gh release create $VersionTag $ExePath $ZipPath --title "《白屋 · 逃离圣心医院》正式发布版 $VersionTag" --notes "最新正式发布版客户端：可直接下载单文件免解压 WhiteRoom.exe 双击启动游戏，或下载压缩包 WhiteRoom_Godot4_Win64.zip。同时支持浏览器在线直开试玩：https://lilywittt.github.io/the-White-Room/" --latest
}
Pop-Location

Write-Host "[6/6] 发布完成：本地根目录与 demo/ 已放置《白屋 · 逃离圣心医院.exe》，GitHub Releases 与 GitHub Pages 均已同步至 $VersionTag"
