# YOLOv8-Pose

<p align="center">
  <a href="https://huggingface.co/APLUX-Pandora/YOLOv8-Pose"><img src="https://img.shields.io/badge/Hugging%20Face-YOLOv8--Pose-E3B800?style=for-the-badge&amp;logo=huggingface&amp;logoColor=FFD21E&amp;labelColor=555555" alt="Hugging Face: YOLOv8-Pose"></a>
  <a href="https://github.com/APLUX-Pandora/yolov8-pose-demo"><img src="https://img.shields.io/badge/GitHub-YOLOv8--Pose-000000?style=for-the-badge&amp;logo=github&amp;logoColor=white&amp;labelColor=555555" alt="GitHub: YOLOv8-Pose"></a>
</p>

One-stage multi-person 17-keypoint COCO pose estimation (`yolov8n/s/m/l/x-pose`) running on Qualcomm Hexagon NPU via the Pandora C++ / Python SDK and GStreamer plugins.

Based on [YOLOv8-Pose](https://github.com/ultralytics/ultralytics).

**Demo recording:** reserved for a post-release recording.

## 1. Install

Clone the Demo and enter its root directory:

```bash
git clone https://github.com/APLUX-Pandora/yolov8-pose-demo.git
cd yolov8-pose-demo
```

### Prepare the device

Use a compatible Linux device with Aidlux LMS and the required drivers, DSP firmware and BSP/FastRPC support. The SDK includes its QNN runtime libraries; no separate QNN installation or path configuration is required.

Check the activation:

```bash
sudo lms check
```

Continue only when it returns true.

Install the system packages the Demo needs (for GStreamer examples and overlay rendering):

```bash
sudo apt install gstreamer1.0-tools gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-plugins-bad python3-gi gir1.2-gst-rtsp-server-1.0 libcairo2 libpango-1.0-0 libpangocairo-1.0-0
```

### Install the Demo and SDK

Use Python 3.10–3.12. Create and activate the Demo environment, then install:

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
```

This installs the SDK, the Web Demo and the Hugging Face CLI. To use only the SDK in your own application, see the [SDK installation](sdk/README.md#install).

## 2. Get the model

Each model is a folder with `model.json` and one model file per device and precision. Download only what you use.

For a private model, run `hf auth login` first.

```bash
hf download APLUX-Pandora/YOLOv8-Pose --local-dir models --include "yolov8s_pose/model.json" --include "yolov8s_pose/qcs8550/w8a8/*"
```

The command above downloads `yolov8s_pose` (`w8a8`) for QCS8550. For other variants (`yolov8n_pose`, `yolov8m_pose`, `yolov8l_pose`, `yolov8x_pose`) and devices, see the [targets table](docs/MODEL_SETUP.md#targets).

## 3. Run the Web Demo

Single-image Python Web Demo and multi-stream GStreamer Web Demo:

```bash
bash demo/python/run.sh --port 8080
bash demo/gstreamer/run.sh --port 51121
```

Open `http://<device-ip>:8080/` (image pose estimation) or `http://<device-ip>:51121/` (multi-stream RTSP video) in your browser. Stop either server with `Ctrl+C`. See the [Web Demo guide](demo/README.md).

## 4. Python Usage

In the same environment, from the Demo root:

```python
from pandora_yolov8_pose import PoseEstimationModel

with PoseEstimationModel.from_pretrained("models/yolov8s_pose", precision="w8a8") as model:
    poses = model("examples/assets/bus_stop.jpg", score_threshold=0.3, max_detections=32)

for p in poses:
    print(p.det_score, p.box, p.keypoints.shape, p.scores.shape)
print(poses.inference_ms)
```

| Where | Pose model | Precision |
| --- | --- | --- |
| Python SDK | `PoseEstimationModel.from_pretrained("models/<variant>", ...)` | `precision="w8a8"` (or `None` for `default_precision`) |
| GStreamer element | `pandorayolov8poseinfer model=models/<variant>` | `precision=w8a8` |
| GStreamer examples | `MODEL=models/<variant>` | `PRECISION=w8a8` |
| Web Demo | Variant selector in UI | Precision selector in UI |

More in the [Python API](sdk/PYTHON_API.md) and [examples](examples/README.md).

## 5. GStreamer

`pandorayolov8posepreproc`, `pandorayolov8poseinfer`, and `pandorayolov8posepost` add one-stage multi-person pose estimation to video pipelines built from the board's hardware elements. Serve an annotated RTSP stream from a sample video:

```bash
source gstreamer/setup_env.sh
gstreamer/examples/01_quick_start.sh   # prints rtsp://<device-ip>:8554/pose
```

Open the printed `rtsp://` address in VLC or ffplay on your computer. More in the [GStreamer guide](gstreamer/README.md): the pipeline, the GStreamer basics and advanced examples.

## Documentation

- [Model setup](docs/MODEL_SETUP.md): device requirements, targets, download and folder layout
- [Python API](sdk/PYTHON_API.md): every public class, method and parameter
- [Runtime API](sdk/RUNTIME_API.md): CPU affinity, NPU performance mode, priority and device selection
- [C ABI](docs/C_ABI.md): native integration
- [Examples](examples/README.md): runnable Python and C examples
- [GStreamer guide](gstreamer/README.md): three-stage hardware-accelerated video pipelines and RTSP examples
- [GStreamer plugin API](gstreamer/PLUGIN_API.md): element pads, properties, metadata and bus messages
- [Web Demo guide](demo/README.md): single-image Python Web Demo and multi-stream GStreamer Web Demo

## License

See [LICENSING.md](LICENSING.md), [NOTICE](NOTICE) and [LICENSES](LICENSES/).
