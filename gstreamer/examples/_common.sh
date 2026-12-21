#!/usr/bin/env bash
# Shared setup for YOLOv8-Pose GStreamer v2 examples.
# Sources basics/profile.sh for board hardware element names (never hardcode element names).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GST_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_DIR="$(cd "$GST_DIR/.." && pwd)"

# shellcheck source=../basics/profile.sh
source "$GST_DIR/basics/profile.sh"
# shellcheck source=../setup_env.sh
source "$GST_DIR/setup_env.sh"

MODEL="${MODEL:-$ROOT_DIR/models/yolov8s_pose}"
PRECISION="${PRECISION:-w8a8}"
SCORE_THRESHOLD="${SCORE_THRESHOLD:-0.3}"
IOU_THRESHOLD="${IOU_THRESHOLD:-0.65}"
MAX_DETECTIONS="${MAX_DETECTIONS:-32}"
INTERVAL="${INTERVAL:-0}"
BACKEND="${BACKEND:-auto}"
DEVICE_ID="${DEVICE_ID:-0}"
SYSTEM_PYTHON="${SYSTEM_PYTHON:-/usr/bin/python3}"

if [[ ! -f "$MODEL/model.json" ]]; then
    echo "ERROR: YOLOv8-Pose model not found at $MODEL (missing model.json)." >&2
    echo "Download models/yolov8s_pose first; see docs/MODEL_SETUP.md." >&2
    exit 1
fi

board_ip() {
    hostname -I 2>/dev/null | awk '{print $1}' || echo "127.0.0.1"
}

# Serve a GStreamer RTSP launch pipeline via gst-rtsp-server CLI when available
# (e.g. QCS6490 / Qualcomm IM SDK images), falling back to python3-gi GstRtspServer.
serve_rtsp() {
    local port="$1" mount="$2" launch="$3"
    if command -v gst-rtsp-server >/dev/null 2>&1; then
        exec gst-rtsp-server -a 0.0.0.0 -p "$port" -m "$mount" "$launch"
    fi
    exec "$SYSTEM_PYTHON" - "$port" "$mount" "$launch" <<'PY'
import signal
import sys
import gi

gi.require_version("Gst", "1.0")
gi.require_version("GstRtspServer", "1.0")
from gi.repository import GLib, Gst, GstRtspServer

port, mount, launch = sys.argv[1], sys.argv[2], sys.argv[3]
Gst.init(None)

server = GstRtspServer.RTSPServer()
server.set_address("0.0.0.0")
server.set_service(str(port))
factory = GstRtspServer.RTSPMediaFactory()
factory.set_launch(launch)
factory.set_shared(True)
server.get_mount_points().add_factory(mount, factory)
server.attach(None)

loop = GLib.MainLoop()
signal.signal(signal.SIGINT, lambda *_: loop.quit())
signal.signal(signal.SIGTERM, lambda *_: loop.quit())
loop.run()
PY
}
