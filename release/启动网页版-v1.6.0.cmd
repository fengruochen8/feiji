@echo off
cd /d "%~dp0"
python launch_web.py
if errorlevel 1 pause
