@echo off
rem Tells Bramble something: tell.cmd pass, tell.cmd fail or tell.cmd done
set "events=%APPDATA%\Godot\app_userdata\Bramble\events"
if not exist "%events%" exit /b 0
>"%events%\%RANDOM%%RANDOM%.txt" echo %1
