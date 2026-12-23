@echo off
chcp 65001 >nul
title VRAM-CleanStar Lite+
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0VRAM-CleanStar-Lite-Aggressive.ps1"
pause