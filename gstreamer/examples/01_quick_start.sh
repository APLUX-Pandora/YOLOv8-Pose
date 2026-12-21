#!/usr/bin/env bash
# 01 Quick Start: single-stream video -> hardware H.264 decode (NV12 GBM direct fast path)
#   -> pandorayolov8posepreproc (EGL/CPU) -> pandorayolov8poseinfer (NPU) -> pandorayolov8posepost (pose decode)
#   -> pandoraoverlay (skeletons) -> hardware H.264 encode -> RTSP server.
#
# Builds on basics/05_rtsp_serve.sh by inserting the three-element straight-line serial chain
# directly after the hardware decoder's NV12 output (no videoconvert to RGB, hitting Adreno EGL
# zero-copy DMA-BUF compute preprocessing with automatic CPU NEON fallback).
#
# Usage (from Demo root):
#   gstreamer/examples/01_quick_start.sh [VIDEO.mp4]
#   MODEL=models/yolov8s_pose PRECISION=w8a8 INTERVAL=0 gstreamer/examples/01_quick_start.sh
#
# Open the printed rtsp://<board-ip>:8554/pose URL in VLC or ffplay on your computer.
set -euo pipefail
source "$(dirname "$0")/_common.sh"

PORT="${PORT:-8554}"
MOUNT="${MOUNT:-/pose}"
VIDEO="${1:-$ROOT_DIR/samples/videos/solo_dance.mp4}"
if [[ ! -s "$VIDEO" ]]; then
    echo "ERROR: Video not found: $VIDEO" >&2
    exit 1
fi

TMP_H264="$(mktemp /tmp/yolov8_pose_qs_XXXXXX.h264)"
MAIN_PID=""
cleanup() { [[ -n "${MAIN_PID:-}" ]] && kill "$MAIN_PID" 2>/dev/null || true; rm -f "$TMP_H264"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
gst-launch-1.0 -q filesrc location="$VIDEO" ! qtdemux ! h264parse ! video/x-h264,stream-format=byte-stream ! filesink location="$TMP_H264"

IP="$(board_ip)"
echo "Model: $MODEL (precision=$PRECISION, backend=$BACKEND, interval=$INTERVAL, score-threshold=$SCORE_THRESHOLD)"
echo "Pipeline: multifilesrc -> h264parse -> $H264_DEC ($HW_CAPS direct NV12) -> pandorayolov8posepreproc -> pandorayolov8poseinfer -> pandorayolov8posepost -> pandoraoverlay -> $H264_ENC -> RTSP"
echo "Serving rtsp://${IP}:${PORT}${MOUNT}  (Ctrl-C to stop)"

ENC_OPTS="$(h264_enc_opts 4000000)"
LAUNCH="( multifilesrc location=\"$TMP_H264\" loop=true caps=\"video/x-h264,stream-format=byte-stream,framerate=30/1\" ! h264parse config-interval=-1 ! identity sync=true ! $H264_DEC ! $HW_CAPS ! $QUEUE ! pandorayolov8posepreproc backend=$BACKEND interval=$INTERVAL ! $QUEUE ! pandorayolov8poseinfer model=\"$MODEL\" precision=\"$PRECISION\" device-id=$DEVICE_ID ! $QUEUE ! pandorayolov8posepost score-threshold=$SCORE_THRESHOLD iou-threshold=$IOU_THRESHOLD max-detections=$MAX_DETECTIONS ! pandoraoverlay draw-boxes=false ! $QUEUE ! $H264_ENC $ENC_OPTS ! h264parse config-interval=-1 ! rtph264pay name=pay0 pt=96 config-interval=1 )"

serve_rtsp "$PORT" "$MOUNT" "$LAUNCH" &
MAIN_PID=$!
wait "$MAIN_PID"
