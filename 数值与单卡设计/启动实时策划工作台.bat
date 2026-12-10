@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo 正在启动《白屋》实时策划工作台（直连 godot/data/game_data.json 零缓存热更新）...
python sync_workbench_live.py --serve
