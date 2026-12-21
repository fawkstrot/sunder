@echo off
"%~dp0..\.venv\Scripts\python.exe" "%~dp0simulator.py" gui --wsl
if errorlevel 1 pause
