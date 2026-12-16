#ifndef PANDORA_YOLOV8_POSE_H
#define PANDORA_YOLOV8_POSE_H

#include <stddef.h>
#include <stdint.h>

#include "pandora_runtime.h"

#ifdef __cplusplus
extern "C" {
#endif

#define PYV8P_API __attribute__((visibility("default")))
#define PYV8P_VERSION "1.0.0"

/* Largest number of frames in one native NPU batch call. */
#define PYV8P_MAX_BATCH 32u
#define PYV8P_NUM_KEYPOINTS 17u

typedef struct pyv8p_model pyv8p_model_t;

enum {
    PYV8P_OK = 0,
    PYV8P_INVALID_ARGUMENT = -1,
    PYV8P_MODEL_ERROR = -2,
    PYV8P_BACKEND_ERROR = -3,
    PYV8P_STATE_ERROR = -4,
    PYV8P_INTERNAL_ERROR = -5
};

typedef enum {
    PYV8P_FORMAT_RGB = 0,  /* packed uint8 R,G,B */
    PYV8P_FORMAT_BGR = 1,  /* packed uint8 B,G,R */
    PYV8P_FORMAT_NV12 = 2  /* semi-planar Y (data, stride) + interleaved UV (uv, uv_stride) */
} pyv8p_format_t;

typedef enum {
    PYV8P_COLOR_BT601 = 0, /* limited-range BT.601 (SD) */
    PYV8P_COLOR_BT709 = 1  /* limited-range BT.709 (HD/FHD) */
} pyv8p_color_t;

typedef struct {
    pyv8p_format_t format;
    uint32_t width;
    uint32_t height;
    const uint8_t *data;
    uint32_t stride;
    const uint8_t *uv;
    uint32_t uv_stride;
    pyv8p_color_t color;
} pyv8p_image_t;

/* One detected person with bounding box and 17 COCO keypoints in source-image pixels. */
typedef struct {
    float x1;
    float y1;
    float x2;
    float y2;
    float score;
    float keypoints[PYV8P_NUM_KEYPOINTS * 2]; /* (x, y) in source pixels */
    float kpt_scores[PYV8P_NUM_KEYPOINTS];    /* per-keypoint visibility score in [0, 1] */
    uint32_t num_keypoints;
} pyv8p_pose_t;

typedef struct {
    pyv8p_pose_t *poses;
    uint32_t capacity;
    uint32_t count;
} pyv8p_pose_list_t;

typedef struct {
    uint32_t input_width;
    uint32_t input_height;
    uint32_t num_keypoints;
    float default_score_threshold;
    float default_iou_threshold;
    const char *name;
    const char *precision;
    const char *target;
} pyv8p_model_info_t;

PYV8P_API const char *pyv8p_version(void);
PYV8P_API const char *pyv8p_last_error(void);
PYV8P_API double pyv8p_last_inference_ms(void);

PYV8P_API int pyv8p_open(const char *model_dir, const char *precision,
                         const pandora_runtime_t *runtime, pyv8p_model_t **out);
PYV8P_API int pyv8p_model_info(const pyv8p_model_t *model, pyv8p_model_info_t *info);
PYV8P_API const char *pyv8p_keypoint_name(const pyv8p_model_t *model, uint32_t index);
/* Pass score_threshold <= 0 or iou_threshold < 0 to use model defaults. */
PYV8P_API int pyv8p_estimate(pyv8p_model_t *model, const pyv8p_image_t *image,
                             float score_threshold, float iou_threshold,
                             uint32_t max_detections, pyv8p_pose_list_t *out);
PYV8P_API int pyv8p_estimate_batch(pyv8p_model_t *model, const pyv8p_image_t *images, size_t count,
                                   float score_threshold, float iou_threshold,
                                   uint32_t max_detections, pyv8p_pose_list_t *out);
PYV8P_API int pyv8p_close(pyv8p_model_t *model);

typedef enum {
    PYV8P_ELEM_U8 = 0,
    PYV8P_ELEM_U16 = 1,
    PYV8P_ELEM_F32 = 2
} pyv8p_element_type_t;

typedef struct {
    uint32_t input_width;
    uint32_t input_height;
    pyv8p_element_type_t input_element;
    float input_scale;
    int32_t input_offset;
    size_t input_bytes;
    uint8_t to_bgr;
    uint8_t pad_value;
    size_t output_bytes_per_frame;
} pyv8p_tensor_info_t;

PYV8P_API int pyv8p_tensor_info(const pyv8p_model_t *model, pyv8p_tensor_info_t *info);
PYV8P_API int pyv8p_infer_raw_batch(pyv8p_model_t *model, const uint8_t *input_tensor, size_t count,
                                    uint8_t *output_packed, size_t output_packed_bytes,
                                    double *inference_ms_out);
PYV8P_API int pyv8p_decode_raw(const pyv8p_model_t *model, const uint8_t *output_packed,
                               size_t batch_count, size_t batch_idx,
                               uint32_t src_w, uint32_t src_h, float letterbox_ratio,
                               float score_threshold, float iou_threshold,
                               uint32_t max_detections, pyv8p_pose_list_t *out);

#ifdef __cplusplus
}
#endif

#endif /* PANDORA_YOLOV8_POSE_H */
