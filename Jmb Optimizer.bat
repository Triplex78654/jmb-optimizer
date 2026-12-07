@echo off
rem Ouvre la fenêtre de l'appli (la tâche du dimanche lance Nettoyage.ps1 directement, sans passer par ici).
start "" powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Interface.ps1"
