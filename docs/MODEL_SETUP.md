# Model setup

## Device requirements

- A compatible Linux device with Aidlux LMS (`sudo lms check` returns true), drivers, DSP firmware and BSP/FastRPC support.
- Python 3.10–3.12 in the Demo environment (see [Install](../README.md#1-install)).
- The SDK includes its QNN runtime libraries. Do not install QNN separately or set QNN paths.

## Targets

Five single-stage YOLOv8-Pose variants (`640x640`, 17 COCO keypoints) are published on Hugging Face (`APLUX-Pandora/YOLOv8-Pose`): `yolov8n_pose`, `yolov8s_pose` (default), `yolov8m_pose`, `yolov8l_pose`, and `yolov8x_pose`. Because YOLOv8-Pose is single-stage, no separate person detector is needed. Each variant includes `model.json` and one device-specific `w8a8` QNN HTP context binary per target.

| Device | Device folder | Precisions |
| --- | --- | --- |
| QCS8550 | `qcs8550` | `w8a8` |
| QCS9075 | `qcs9075` | `w8a8` |
| QCS8625 | `qcs8625` | `w8a8` |
| QCS8275 | `qcs8275` | `w8a8` |
| QCS6490 | `qcs6490` | `w8a8` |

## Download

From the Demo root, in the activated environment, download one pose model folder:

```bash
hf download APLUX-Pandora/YOLOv8-Pose --local-dir models --include "<pose>/model.json" --include "<pose>/<device>/<precision>/*"
```

Example for `yolov8s_pose` on `qcs8550`:

```bash
hf download APLUX-Pandora/YOLOv8-Pose --local-dir models --include "yolov8s_pose/model.json" --include "yolov8s_pose/qcs8550/w8a8/*"
```

Run `hf auth login` first if the repository is private.

## Folder layout

After the download, `models/` looks like this:

```text
models/
└── yolov8s_pose/
    ├── model.json
    └── qcs8550/
        └── w8a8/
            └── yolov8s_pose.bin.aidem
```

It reads `model.json`, detects the device, picks the precision (`default_precision` unless you ask for another), checks that its file is present, and reports what is missing. `hf download` verifies each large file's checksum.

## Troubleshooting

| Message or symptom | What to do |
| --- | --- |
| License / LMS check failed | Run `sudo lms check` and confirm it returns `true`. |
| Missing `model.json` or target binary | Re-run the `hf download` command for your variant (`yolov8n_pose` / `yolov8s_pose` / `yolov8m_pose` / `yolov8l_pose` / `yolov8x_pose`) and device folder from the Targets table. |
| Unsupported SoC or precision | Check `targets` in `model.json` and pass an available `precision` (e.g. `w8a8`). |
| Web Demo port already in use | Pass a free port with `--port <PORT>` to `demo/python/run.sh` or `demo/gstreamer/run.sh`. |
