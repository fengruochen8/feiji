@echo off
cd /d "%~dp0"
if exist "Web-v1.8.1\web\index.html" cd /d "Web-v1.8.1"
python launch_web.py
if errorlevel 1 pause
