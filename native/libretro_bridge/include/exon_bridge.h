#ifndef EXON_BRIDGE_H
#define EXON_BRIDGE_H

#include <stdint.h>
#include <stddef.h>

#if defined(_WIN32)
  #if defined(EXON_BRIDGE_EXPORTS)
    #define EXON_API __declspec(dllexport)
  #else
    #define EXON_API __declspec(dllimport)
  #endif
#else
  #define EXON_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef struct ExonFrameInfo {
  uint32_t width;
  uint32_t height;
  uint32_t pixel_format; /* 0: XRGB8888, 1: RGB565 */
  double fps;
  double sample_rate;
} ExonFrameInfo;

/* Cekirdek yasam dongusu */
EXON_API int32_t exon_load_core(const char* core_library_path);
EXON_API int32_t exon_load_game(const char* rom_path);
EXON_API void    exon_run_frame(void);
EXON_API void    exon_unload_game(void);
EXON_API void    exon_unload_core(void);

/* Giris durumu (port 0..4, libretro retro_device_id_joypad_*) */
EXON_API void    exon_set_input_button(uint32_t port, uint32_t button_id, int16_t value);

/* Video ve ses tamponlari */
EXON_API int32_t exon_get_frame_info(ExonFrameInfo* out_info);
EXON_API const uint8_t* exon_get_video_buffer(size_t* out_byte_size);
EXON_API size_t  exon_drain_audio_samples(int16_t* out_stereo_pcm, size_t max_frames);

/* Save State (profil bazli izole dosya yoluna yazma/okuma) */
EXON_API int32_t exon_save_state_to_file(const char* state_file_path);
EXON_API int32_t exon_load_state_from_file(const char* state_file_path);

#ifdef __cplusplus
}
#endif

#endif /* EXON_BRIDGE_H */
