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
  uint32_t pixel_format; /* 3: RGBA8888 (C++ tarafinda dogrudan donusturulmus) */
  double fps;
  double sample_rate;
} ExonFrameInfo;

/* Dizin yapilandirmasi (cekirdek yuklenmeden once cagrilmalidir) */
EXON_API void    exon_set_directories(const char* system_dir, const char* save_dir);

/* Cekirdek ve oyun yasam dongusu */
EXON_API void exon_set_mame_media(int32_t slot);
EXON_API int32_t exon_load_core(const char* core_library_path);
EXON_API int32_t exon_load_game(const char* rom_path);
EXON_API void    exon_run_frame(void);
EXON_API void    exon_unload_game(void);
EXON_API void    exon_unload_core(void);

/* Son hata mesaji (UTF-8) */
EXON_API const char* exon_get_last_error(void);

/* Giris durumu (port 0..4, libretro RETRO_DEVICE_ID_JOYPAD_*) */
EXON_API void    exon_set_input_button(uint32_t port, uint32_t button_id, int16_t value);
EXON_API void    exon_clear_inputs(void);

/* Video (RGBA8888) ve ses tamponlari */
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
