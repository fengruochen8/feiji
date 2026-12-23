@echo off
cd /d "%~dp0"
python "LocalTest\preview.py" --open
if errorlevel 1 pause
