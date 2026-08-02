@echo off
REM DIOSCURI — FLUX.1-schnell image-generation server (native, GPU).
REM Listens on 0.0.0.0:8301 . Requires the HF_TOKEN env var (set once via:
REM   setx HF_TOKEN "hf_..."  then open a NEW terminal). FLUX.1-schnell is a
REM gated model — accept the license at
REM   https://huggingface.co/black-forest-labs/FLUX.1-schnell
REM before first run. ~24 GB download on first run (cached afterward).
REM --cpu-offload keeps weights on CPU and streams per-step to the 12GB
REM GPU; expect ~5-15s per image. Use start-sdxl.bat for fast SDXL instead.
title DIOSCURI - FLUX server
cd /d C:\Users\NOIRDEX\odysseus
C:\Users\NOIRDEX\venv-dioscuri\Scripts\python.exe scripts\diffusion_server.py --model "black-forest-labs/FLUX.1-schnell" --host 0.0.0.0 --port 8301 --dtype bfloat16 --cpu-offload --attention-slicing
echo.
echo [FLUX server stopped — press any key to close]
pause >nul