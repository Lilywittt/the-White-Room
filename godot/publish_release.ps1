param(
    [Parameter(Mandatory = $false)]
    [string]$VersionTag = "v1.0.0",
    [Parameter(Mandatory = $false)]
    [string]$GodotCli = "F:\苍白有瑕的囚笼_淘汰版\技术实现\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$GodotDir = $PSScriptRoot
$WinOutDir = Join-Path $GodotDir "build\windows"
$WebOutDir = Join-Path $GodotDir "build\web"
$ZipPath = Join-Path $GodotDir "build\WhiteRoom_Godot4_Win64.zip"

New-Item -ItemType Directory -Force $WinOutDir | Out-Null
New-Item -ItemType Directory -Force $WebOutDir | Out-Null

Write-Host "[1/5] 导出 Windows 64 位独立客户端..."
& $GodotCli --headless --path $GodotDir --export-release "Windows Desktop" (Join-Path $WinOutDir "WhiteRoom.exe")
Compress-Archive -Path (Join-Path $WinOutDir "WhiteRoom.exe") -DestinationPath $ZipPath -Force

Write-Host "[2/5] 导出 Godot 4 WebAssembly 在线发布版..."
& $GodotCli --headless --path $GodotDir --export-release "Web" (Join-Path $WebOutDir "index.html")
Set-Content -Path (Join-Path $WebOutDir ".nojekyll") -Value "" -Encoding UTF8

Write-Host "[3/5] 同步更新 demo/ 与根目录显眼发布入口版本号 ($VersionTag)..."
$TargetDocs = @(
    (Join-Path $RepoRoot "README.md"),
    (Join-Path $RepoRoot "demo\README.md"),
    (Join-Path $RepoRoot "demo\00_最新Godot4引擎发布版入口.md")
)
foreach ($doc in $TargetDocs) {
    if (Test-Path $doc) {
        $raw = Get-Content -Path $doc -Raw -Encoding UTF8
        $updated = [regex]::Replace($raw, 'v\d+\.\d+\.\d+', $VersionTag)
        [System.IO.File]::WriteAllText($doc, $updated, (New-Object System.Text.UTF8Encoding($false)))
    }
}

Write-Host "[4/5] 部署 WebAssembly 在线版到 gh-pages 分支..."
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

Write-Host "[5/5] 上传 Windows 独立客户端压缩包至 GitHub Releases ($VersionTag)..."
Push-Location $RepoRoot
$ErrorActionPreference = "Continue"
$existing = gh release view $VersionTag 2>&1
$hasRel = ($LASTEXITCODE -eq 0)
$ErrorActionPreference = "Stop"
if ($hasRel) {
    gh release upload $VersionTag $ZipPath --clobber
} else {
    gh release create $VersionTag $ZipPath --title "《白屋 · 逃离圣心医院》Godot 4 实体卡牌牌桌发布版 $VersionTag" --notes "最新 Godot 4 实体卡牌牌桌正式版客户端（单文件免安装 WhiteRoom.exe）。同时支持浏览器免下载在线试玩：https://lilywittt.github.io/the-White-Room/" --latest
}
Pop-Location

Write-Host "发布完成：GitHub Releases 与 GitHub Pages 及 demo/ 显眼入口均已同步至 $VersionTag"
