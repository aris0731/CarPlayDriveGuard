@echo off
cd /d "%~dp0"
echo Starting DriveGuard TW Apple CarPlay Simulator in Full-Window App Mode...
node web-simulator\serve.js --fullscreen
