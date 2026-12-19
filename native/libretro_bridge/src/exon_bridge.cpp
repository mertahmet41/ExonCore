#include "exon_bridge.h"

#include <cstdio>
#include <cstring>
#include <fstream>
#include <mutex>
#include <string>
#include <vector>

#if defined(_WIN32)
  #define WIN32_LEAN_AND_MEAN
  #include <windows.h>
  using LibHandle = HMODULE;
  static LibHandle open_lib(const char* p) { return LoadLibraryA(p); }
  static void* sym_lib(LibHandle h, const char* s) { return reinterpret_cast<void*>(GetProcAddress(h, s)); }
  static void close_lib(LibHandle h) { if (h) FreeLibrary(h); }
#else
  #include <dlfcn.h>
  using LibHandle = void*;
  static LibHandle open_lib(const char* p) { return dlopen(p, RTLD_LAZY); }
  static void* sym_lib(LibHandle h, const char* s) { return dlsym(h, s); }
  static void close_lib(LibHandle h) { if (h) dlclose(h); }
#endif

namespace {

struct retro_game_info {
  const char* path;
  const void* data;
  size_t size;
  const char* meta;
};

struct retro_game_geometry {
  unsigned base_width;
  unsigned base_height;
  unsigned max_width;
  unsigned max_height;
  float aspect_ratio;
};

struct retro_system_timing {
  double fps;
  double sample_rate;
};

struct retro_system_av_info {
  retro_game_geometry geometry;
  retro_system_timing timing;
};

using retro_environment_t = bool (*)(unsigned cmd, void* data);
using retro_video_refresh_t = void (*)(const void* data, unsigned width, unsigned height, size_t pitch);
using retro_audio_sample_t = void (*)(int16_t left, int16_t right);
using retro_audio_sample_batch_t = size_t (*)(const int16_t* data, size_t frames);
using retro_input_poll_t = void (*)(void);
using retro_input_state_t = int16_t (*)(unsigned port, unsigned device, unsigned index, unsigned id);

struct CoreApi {
  void (*init)(void) = nullptr;
  void (*deinit)(void) = nullptr;
  void (*set_environment)(retro_environment_t) = nullptr;
  void (*set_video_refresh)(retro_video_refresh_t) = nullptr;
  void (*set_audio_sample)(retro_audio_sample_t) = nullptr;
  void (*set_audio_sample_batch)(retro_audio_sample_batch_t) = nullptr;
  void (*set_input_poll)(retro_input_poll_t) = nullptr;
  void (*set_input_state)(retro_input_state_t) = nullptr;
  bool (*load_game)(const retro_game_info*) = nullptr;
  void (*unload_game)(void) = nullptr;
  void (*run)(void) = nullptr;
  void (*get_system_av_info)(retro_system_av_info*) = nullptr;
  size_t (*serialize_size)(void) = nullptr;
  bool (*serialize)(void*, size_t) = nullptr;
  bool (*unserialize)(const void*, size_t) = nullptr;
};

constexpr unsigned RETRO_ENVIRONMENT_SET_PIXEL_FORMAT = 10;
constexpr unsigned RETRO_PIXEL_FORMAT_XRGB8888 = 1;
constexpr unsigned RETRO_PIXEL_FORMAT_RGB565 = 2;

std::mutex g_mtx;
LibHandle g_lib = nullptr;
CoreApi g_api{};
bool g_game_loaded = false;
uint32_t g_pixel_format = 1; /* RGB565 varsayilan */
ExonFrameInfo g_frame_info{320, 240, 1, 60.0, 44100.0};
std::vector<uint8_t> g_video_buf;
std::vector<int16_t> g_audio_ring;
int16_t g_buttons[8][20] = {};

bool cb_environment(unsigned cmd, void* data) {
  if (cmd == RETRO_ENVIRONMENT_SET_PIXEL_FORMAT && data) {
    unsigned fmt = *reinterpret_cast<unsigned*>(data);
    g_pixel_format = (fmt == RETRO_PIXEL_FORMAT_XRGB8888) ? 0 : 1;
    g_frame_info.pixel_format = g_pixel_format;
    return true;
  }
  return false;
}

void cb_video_refresh(const void* data, unsigned width, unsigned height, size_t pitch) {
  if (!data || width == 0 || height == 0) return;
  const size_t bpp = (g_pixel_format == 0) ? 4 : 2;
  const size_t row_bytes = width * bpp;
  g_video_buf.resize(row_bytes * height);
  const auto* src = reinterpret_cast<const uint8_t*>(data);
  for (unsigned y = 0; y < height; ++y) {
    std::memcpy(g_video_buf.data() + y * row_bytes, src + y * pitch, row_bytes);
  }
  g_frame_info.width = width;
  g_frame_info.height = height;
}

void cb_audio_sample(int16_t left, int16_t right) {
  if (g_audio_ring.size() < 48000 * 2) {
    g_audio_ring.push_back(left);
    g_audio_ring.push_back(right);
  }
}

size_t cb_audio_batch(const int16_t* data, size_t frames) {
  if (!data || frames == 0) return 0;
  const size_t samples = frames * 2;
  if (g_audio_ring.size() + samples < 48000 * 4) {
    g_audio_ring.insert(g_audio_ring.end(), data, data + samples);
  }
  return frames;
}

void cb_input_poll(void) {}

int16_t cb_input_state(unsigned port, unsigned /*device*/, unsigned /*index*/, unsigned id) {
  if (port < 8 && id < 20) {
    return g_buttons[port][id];
  }
  return 0;
}

template <typename T>
bool bind_sym(T& fn, const char* name) {
  fn = reinterpret_cast<T>(sym_lib(g_lib, name));
  return fn != nullptr;
}

}  // namespace

extern "C" {

EXON_API int32_t exon_load_core(const char* core_library_path) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (!core_library_path) return -1;
  if (g_lib) {
    if (g_game_loaded && g_api.unload_game) g_api.unload_game();
    if (g_api.deinit) g_api.deinit();
    close_lib(g_lib);
    g_lib = nullptr;
    g_game_loaded = false;
  }

  g_lib = open_lib(core_library_path);
  if (!g_lib) return -2;

  bool ok =
      bind_sym(g_api.init, "retro_init") &&
      bind_sym(g_api.deinit, "retro_deinit") &&
      bind_sym(g_api.set_environment, "retro_set_environment") &&
      bind_sym(g_api.set_video_refresh, "retro_set_video_refresh") &&
      bind_sym(g_api.set_audio_sample, "retro_set_audio_sample") &&
      bind_sym(g_api.set_audio_sample_batch, "retro_set_audio_sample_batch") &&
      bind_sym(g_api.set_input_poll, "retro_set_input_poll") &&
      bind_sym(g_api.set_input_state, "retro_set_input_state") &&
      bind_sym(g_api.load_game, "retro_load_game") &&
      bind_sym(g_api.unload_game, "retro_unload_game") &&
      bind_sym(g_api.run, "retro_run") &&
      bind_sym(g_api.get_system_av_info, "retro_get_system_av_info") &&
      bind_sym(g_api.serialize_size, "retro_serialize_size") &&
      bind_sym(g_api.serialize, "retro_serialize") &&
      bind_sym(g_api.unserialize, "retro_unserialize");

  if (!ok) {
    close_lib(g_lib);
    g_lib = nullptr;
    return -3;
  }

  g_api.set_environment(cb_environment);
  g_api.set_video_refresh(cb_video_refresh);
  g_api.set_audio_sample(cb_audio_sample);
  g_api.set_audio_sample_batch(cb_audio_batch);
  g_api.set_input_poll(cb_input_poll);
  g_api.set_input_state(cb_input_state);
  g_api.init();
  return 0;
}

EXON_API int32_t exon_load_game(const char* rom_path) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (!g_lib || !rom_path) return -1;

  std::ifstream file(rom_path, std::ios::binary | std::ios::ate);
  if (!file.is_open()) return -2;
  const std::streamsize sz = file.tellg();
  file.seekg(0, std::ios::beg);
  std::vector<char> rom_bytes(static_cast<size_t>(sz));
  if (sz > 0 && !file.read(rom_bytes.data(), sz)) return -3;

  retro_game_info info{};
  info.path = rom_path;
  info.data = rom_bytes.empty() ? nullptr : rom_bytes.data();
  info.size = rom_bytes.size();
  info.meta = nullptr;

  if (!g_api.load_game(&info)) return -4;

  retro_system_av_info av{};
  g_api.get_system_av_info(&av);
  g_frame_info.width = av.geometry.base_width;
  g_frame_info.height = av.geometry.base_height;
  g_frame_info.fps = av.timing.fps > 0 ? av.timing.fps : 60.0;
  g_frame_info.sample_rate = av.timing.sample_rate > 0 ? av.timing.sample_rate : 44100.0;
  g_game_loaded = true;
  return 0;
}

EXON_API void exon_run_frame(void) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (g_lib && g_game_loaded && g_api.run) {
    g_api.run();
  }
}

EXON_API void exon_unload_game(void) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (g_lib && g_game_loaded && g_api.unload_game) {
    g_api.unload_game();
    g_game_loaded = false;
  }
}

EXON_API void exon_unload_core(void) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (g_lib) {
    if (g_game_loaded && g_api.unload_game) g_api.unload_game();
    if (g_api.deinit) g_api.deinit();
    close_lib(g_lib);
    g_lib = nullptr;
    g_game_loaded = false;
  }
}

EXON_API void exon_set_input_button(uint32_t port, uint32_t button_id, int16_t value) {
  if (port < 8 && button_id < 20) {
    g_buttons[port][button_id] = value;
  }
}

EXON_API int32_t exon_get_frame_info(ExonFrameInfo* out_info) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (!out_info) return -1;
  *out_info = g_frame_info;
  return 0;
}

EXON_API const uint8_t* exon_get_video_buffer(size_t* out_byte_size) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (out_byte_size) *out_byte_size = g_video_buf.size();
  return g_video_buf.empty() ? nullptr : g_video_buf.data();
}

EXON_API size_t exon_drain_audio_samples(int16_t* out_stereo_pcm, size_t max_frames) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (!out_stereo_pcm || max_frames == 0 || g_audio_ring.empty()) return 0;
  const size_t avail_frames = g_audio_ring.size() / 2;
  const size_t take_frames = avail_frames < max_frames ? avail_frames : max_frames;
  const size_t take_samples = take_frames * 2;
  std::memcpy(out_stereo_pcm, g_audio_ring.data(), take_samples * sizeof(int16_t));
  g_audio_ring.erase(g_audio_ring.begin(), g_audio_ring.begin() + static_cast<ptrdiff_t>(take_samples));
  return take_frames;
}

EXON_API int32_t exon_save_state_to_file(const char* state_file_path) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (!g_lib || !g_game_loaded || !state_file_path) return -1;
  const size_t sz = g_api.serialize_size();
  if (sz == 0) return -2;
  std::vector<uint8_t> buf(sz);
  if (!g_api.serialize(buf.data(), sz)) return -3;
  std::ofstream out(state_file_path, std::ios::binary | std::ios::trunc);
  if (!out.is_open()) return -4;
  out.write(reinterpret_cast<const char*>(buf.data()), static_cast<std::streamsize>(sz));
  return out.good() ? 0 : -5;
}

EXON_API int32_t exon_load_state_from_file(const char* state_file_path) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (!g_lib || !g_game_loaded || !state_file_path) return -1;
  std::ifstream in(state_file_path, std::ios::binary | std::ios::ate);
  if (!in.is_open()) return -2;
  const std::streamsize sz = in.tellg();
  in.seekg(0, std::ios::beg);
  std::vector<uint8_t> buf(static_cast<size_t>(sz));
  if (sz > 0 && !in.read(reinterpret_cast<char*>(buf.data()), sz)) return -3;
  return g_api.unserialize(buf.data(), buf.size()) ? 0 : -4;
}

}  // extern "C"
