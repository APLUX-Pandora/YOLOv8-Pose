# C ABI

`sdk/include/pandora_yolov8_pose.h` · `sdk/lib/libpandora_yolov8_pose.so` · One-stage multi-person 17-keypoint COCO pose estimation SDK for Qualcomm Hexagon NPU.

## Build and link

From the Demo root, compile against the shipped header and library; the library carries its QNN runtime:

```bash
python -m pip install sdk/wheels/pandora_runtime-*.whl
runtime_dir=$(python -c "import pathlib,pandora_runtime; print(pathlib.Path(pandora_runtime.__file__).parent)")
cc -std=c99 -I sdk/include your_app.c -L sdk/lib -L"$runtime_dir" -Wl,--no-as-needed -l:libpandora_runtime.so.5 -Wl,--as-needed -Wl,-rpath,"$runtime_dir" -lpandora_yolov8_pose -Wl,-rpath,'$ORIGIN/sdk/lib' -o your_app
```

Install the bundled `pandora-runtime` wheel first if it is not already installed in the active environment (for deployments without Python, place `libpandora_runtime.so.5` on the system loader path).

## Lifecycle

```text
[pandora_runtime_create] -> pyv8p_open -> pyv8p_model_info / pyv8p_keypoint_name
                         -> pyv8p_estimate / pyv8p_estimate_batch (repeatable)
                         -> pyv8p_close -> [pandora_runtime_destroy]
```

If `pyv8p_open` fails, `*out` is set to `NULL` and no `pyv8p_close` call is needed. If `pyv8p_estimate` or `pyv8p_estimate_batch` fails, the model handle remains valid for subsequent calls (except `PYV8P_STATE_ERROR` after `fork()`).

## Functions

| Function | Purpose | Returns |
| --- | --- | --- |
| `pyv8p_version()` | Return SDK version string | `const char *` (static) |
| `pyv8p_last_error()` | Thread-local error message from the last failed call | `const char *` (thread-local) |
| `pyv8p_last_inference_ms()` | Thread-local QNN NPU `graphExecute` duration in ms of the last successful estimate call | `double` |
| `pyv8p_open(model_dir, precision, runtime, &out)` | Open a local YOLOv8-Pose model directory (`precision == NULL` uses default; `runtime == NULL` creates default Runtime) | `PYV8P_OK` or error code |
| `pyv8p_model_info(model, &info)` | Populate input dimensions, keypoint count (`17`), default thresholds, name, precision, and target SoC | `PYV8P_OK` or error code |
| `pyv8p_keypoint_name(model, index)` | Return keypoint name for `index` in `[0, 16]` (`NULL` if out of range) | `const char *` (borrowed from `model`) |
| `pyv8p_estimate(model, &image, score_thr, iou_thr, max_det, &out)` | Estimate all person poses in one RGB, BGR, or NV12 image (`score_thr <= 0` / `iou_thr < 0` use model defaults) | `PYV8P_OK` or error code |
| `pyv8p_estimate_batch(model, images, count, score_thr, iou_thr, max_det, outs)` | True batched QNN NPU inference for `1..32` images | `PYV8P_OK` or error code |
| `pyv8p_close(model)` | Release QNN resources, join worker threads, and free `model` (`NULL` is a no-op) | `PYV8P_OK` |
| `pyv8p_tensor_info(model, &info)` | Query model NCHW input tensor shape, dtype, quantization, and packed output byte size per frame | `PYV8P_OK` or error code |
| `pyv8p_infer_raw_batch(model, in_tensor, count, out_packed, out_bytes, &ms)` | Execute batched QNN HTP inference directly on caller-preprocessed NCHW tensors | `PYV8P_OK` or error code |
| `pyv8p_decode_raw(model, out_packed, batch_count, batch_idx, src_w, src_h, ratio, score_thr, iou_thr, max_det, &out)` | Thread-safe stateless YOLOv8-Pose keypoint decoding for one slice of a packed output batch | `PYV8P_OK` or error code |

## Error codes

| Code | Meaning | What the caller should do |
| --- | --- | --- |
| `PYV8P_OK` (`0`) | Success | Read `out->count` poses |
| `PYV8P_INVALID_ARGUMENT` (`-1`) | Null pointer, bad dimensions/strides, out-of-range thresholds, or batch size outside `1..32` | Fix inputs and retry |
| `PYV8P_MODEL_ERROR` (`-2`) | Missing directory/files, invalid `model.json`, unsupported SoC/precision, or license failure | Check `pyv8p_last_error()` and model setup |
| `PYV8P_BACKEND_ERROR` (`-3`) | QNN backend or execution error | Check `pyv8p_last_error()` and device status |
| `PYV8P_STATE_ERROR` (`-4`) | Handle used after `fork()` or in an invalid state | Re-open model in the current process |
| `PYV8P_INTERNAL_ERROR` (`-5`) | Unexpected internal error | Inspect `pyv8p_last_error()` |

## Threads and ownership

- Input image buffers (`pyv8p_image_t.data`, `uv`) are borrowed only for the duration of `pyv8p_estimate` / `pyv8p_estimate_batch`.
- Output pose arrays (`pyv8p_pose_list_t.poses`) are caller-allocated and caller-owned; `out->count` is set to the number of written poses (`<= out->capacity`).
- Strings returned by `pyv8p_model_info` and `pyv8p_keypoint_name` remain valid until `pyv8p_close(model)`.
- Concurrent calls to `pyv8p_estimate` / `pyv8p_estimate_batch` on the same `pyv8p_model_t` are serialized internally. No C++ exceptions cross the C ABI boundary.

## Example

A complete program is in [examples/c/estimate_pose.c](../examples/c/estimate_pose.c).
