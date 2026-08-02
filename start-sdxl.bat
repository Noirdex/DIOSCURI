@echo off
REM DIOSCURI — SDXL 1.0 image-generation server (native, GPU).
REM Listens on 0.0.0.0:8300 so the Odysseus Docker container can reach it
REM via http://host.docker.internal:8300/v1 . Port 8300 avoids the Windows
REM Hyper-V reserved range 8011-8110. SDXL base is a public HF model (no
REM token required). ~6.5 GB download on first run (cached afterward).
title DIOSCURI - SDXL server
cd /d C:\Users\NOIRDEX\odysseus
C:\Users\NOIRDEX\venv-dioscuri\Scripts\python.exe scripts\diffusion_server.py --model "stabilityai/stable-diffusion-xl-base-1.0" --host 0.0.0.0 --port 8300 --dtype float16 --attention-slicing --vae-slicing
echo.
echo [SDXL server stopped — press any key to close]
pause >nul