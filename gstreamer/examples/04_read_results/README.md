# Reading `pandora-poses` Bus Messages and ROI Metadata

Run the Python reader (from the Demo root, after `source gstreamer/setup_env.sh`):

```bash
/usr/bin/python3 gstreamer/examples/04_read_results/read_results.py \
  --model models/yolov8s_pose \
  --video samples/videos/solo_dance.mp4
```

Build and run the C reader:

```bash
bash gstreamer/examples/04_read_results/build.sh
gstreamer/examples/04_read_results/read_results models/yolov8s_pose samples/videos/solo_dance.mp4
```
