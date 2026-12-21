#!/usr/bin/env bash
# 03 Live RTSP Pose Relay: pull an input RTSP H.264 stream -> hardware decode ($H264_DEC ->
#   $HW_CAPS NV12 direct fast path) -> leaky live queue (max-size-buffers=1 leaky=downstream)
#   -> pandorayolov8posepreproc -> pandorayolov8poseinfer -> pandorayolov8posepost -> pandoraoverlay
#   -> hardware encode ($H264_ENC) -> re-serve as an annotated RTSP stream.
#
# Builds on basics/06_rtsp_pull.sh + basics/05_rtsp_serve.sh.
#
# Usage (from Demo root):
#   gstreamer/examples/03_pose_rtsp.sh rtsp://<camera-ip>:554/stream
#   # Or without arguments, starts a local sample source RTSP stream on port 8555 automatically:
#   gstreamer/examples/03_pose_rtsp.sh
set -euo pipefail
source "$(dirname "$0")/_common.sh"

IN_URL="${1:-}"
OUT_PORT="${PORT:-8554}"
OUT_MOUNT="${MOUNT:-/pose}"
SRC_PID=""
MAIN_PID=""
TMP_H264=""

cleanup() {
    [[ -n "$MAIN_PID" ]] && kill "$MAIN_PID" 2>/dev/null || true
    [[ -n "$SRC_PID" ]] && kill "$SRC_PID" 2>/dev/null || true
    [[ -n "$TMP_H264" ]] && rm -f "$TMP_H264"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ -z "$IN_URL" ]]; then
    VIDEO="$ROOT_DIR/samples/videos/solo_dance.mp4"
    if [[ ! -s "$VIDEO" ]]; then
        echo "ERROR: Bundled sample video not found: $VIDEO" >&2
        exit 1
    fi
    TMP_H264="$(mktemp /tmp/yolov8_pose_src_XXXXXX.h264)"
    gst-launch-1.0 -q filesrc location="$VIDEO" ! qtdemux ! h264parse ! video/x-h264,stream-format=byte-stream ! filesink location="$TMP_H264"
    SRC_LAUNCH="( multifilesrc location=\"$TMP_H264\" loop=true caps=\"video/x-h264,stream-format=byte-stream,framerate=30/1\" ! h264parse config-interval=-1 ! identity sync=true ! rtph264pay name=pay0 pt=96 config-interval=1 )"
    serve_rtsp 8555 /source "$SRC_LAUNCH" &
    SRC_PID=$!
    sleep 1
    IN_URL="rtsp://127.0.0.1:8555/source"
fi

IP="$(board_ip)"
echo "Pulling: $IN_URL"
echo "Serving: rtsp://${IP}:${OUT_PORT}${OUT_MOUNT}  (Ctrl-C to stop)"

ENC_OPTS="$(h264_enc_opts 4000000)"
LAUNCH="( rtspsrc location=\"$IN_URL\" protocols=tcp latency=100 ! rtph264depay ! h264parse ! $H264_DEC ! $HW_CAPS ! queue max-size-buffers=1 leaky=downstream ! pandorayolov8posepreproc backend=$BACKEND interval=$INTERVAL ! $QUEUE ! pandorayolov8poseinfer model=\"$MODEL\" precision=\"$PRECISION\" device-id=$DEVICE_ID ! $QUEUE ! pandorayolov8posepost score-threshold=$SCORE_THRESHOLD iou-threshold=$IOU_THRESHOLD max-detections=$MAX_DETECTIONS ! pandoraoverlay draw-boxes=false ! $QUEUE ! $H264_ENC $ENC_OPTS ! h264parse config-interval=-1 ! rtph264pay name=pay0 pt=96 config-interval=1 )"

serve_rtsp "$OUT_PORT" "$OUT_MOUNT" "$LAUNCH" &
MAIN_PID=$!
wait "$MAIN_PID"
