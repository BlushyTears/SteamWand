@echo off
rem Adds a new module to SteamWand.sln, set up like the existing ones.
rem   new-module audio              console app with its own main() (like math, physics)
rem   new-module networking -Library  static library other projects link (like rendering)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\New-Module.ps1" %*
