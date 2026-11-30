@echo off
chcp 65001 >nul
title 《白屋 · 逃离圣心医院》Godot 4 实体卡牌牌桌版
if exist "%~dp0godot\build\windows\WhiteRoom.exe" (
    start "" "%~dp0godot\build\windows\WhiteRoom.exe"
    exit /b 0
)
if exist "F:\苍白有瑕的囚笼_淘汰版\技术实现\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe" (
    start "" "F:\苍白有瑕的囚笼_淘汰版\技术实现\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe" --path "%~dp0godot"
    exit /b 0
)
echo 未找到本地独立客户端包，正在浏览器打开在线正式发布版...
start "" "https://lilywittt.github.io/the-White-Room/"
