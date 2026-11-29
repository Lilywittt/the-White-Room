@echo off
chcp 65001 >nul
title 《白屋》硬核模式可玩原型服务器
cd /d "%~dp0demo"
echo 正在启动《白屋》可玩网页原型，浏览器将自动打开...
call npm.cmd run dev -- --open
pause
