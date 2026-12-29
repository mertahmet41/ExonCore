#include "exon_bridge.h"

#include <cstdarg>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <string>
#include <unordered_map>
#include <vector>

#if defined(_WIN32)
  #define WIN32_LEAN_AND_MEAN
  #include <windows.h>
  #include <mmsystem.h>
  using LibHandle = HMODULE;
  static LibHandle open_lib(const char* p) { return LoadLibraryW(std::filesystem::u8path(p).c_str()); }
  static void* sym_lib(LibHandle h, const char* s) { return reinterpret_cast<void*>(GetProcAddress(h, s)); }
  static void close_lib(LibHandle h) { if (h) FreeLibrary(h); }
  static std::string last_os_error() {
    DWORD err = GetLastError();
    if (err == 0) return "Bilinmeyen Win32 hatasi";
    char buf[256] = {};
    FormatMessageA(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS,
                   nullptr, err, 0, buf, sizeof(buf) - 1, nullptr);
    return std::string("Win32 #") + std::to_string(err) + ": " + buf;
  }
#else
  #include <dlfcn.h>
  using LibHandle = void*;
  static LibHandle open_lib(const char* p) { return dlopen(p, RTLD_LAZY); }
  static void* sym_lib(LibHandle h, const char* s) { return dlsym(h, s); }
  static void close_lib(LibHandle h) { if (h) dlclose(h); }
  static std::string last_os_error() {
    const char* e = dlerror();
    return e ? std::string(e) : std::string("dlopen hatasi");
  }
#endif

#ifdef EXON_LINUX
#include <SDL3/SDL.h>
#endif
#include "hw_video.h"

namespace {

struct retro_system_info {
  const char* library_name;
  const char* library_version;
  const char* valid_extensions;
  bool need_fullpath;
  bool block_extract;
};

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

struct retro_variable {
  const char* key;
  const char* value;
};

using retro_log_printf_t = void (*)(int level, const char* fmt, ...);
struct retro_log_callback {
  retro_log_printf_t log;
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
  void (*get_system_info)(retro_system_info*) = nullptr;
  void (*set_environment)(retro_environment_t) = nullptr;
  void (*set_video_refresh)(retro_video_refresh_t) = nullptr;
  void (*set_audio_sample)(retro_audio_sample_t) = nullptr;
  void (*set_audio_sample_batch)(retro_audio_sample_batch_t) = nullptr;
  void (*set_input_poll)(retro_input_poll_t) = nullptr;
  void (*set_input_state)(retro_input_state_t) = nullptr;
  void (*set_controller_port_device)(unsigned port, unsigned device) = nullptr;
  bool (*load_game)(const retro_game_info*) = nullptr;
  void (*unload_game)(void) = nullptr;
  void (*run)(void) = nullptr;
  void (*get_system_av_info)(retro_system_av_info*) = nullptr;
  size_t (*serialize_size)(void) = nullptr;
  bool (*serialize)(void*, size_t) = nullptr;
  bool (*unserialize)(const void*, size_t) = nullptr;
};

constexpr unsigned RETRO_ENV_GET_CAN_DUPE = 3;
constexpr unsigned RETRO_ENV_GET_SYSTEM_DIRECTORY = 9;
constexpr unsigned RETRO_ENV_SET_PIXEL_FORMAT = 10;
constexpr unsigned RETRO_ENV_SET_INPUT_DESCRIPTORS = 11;
constexpr unsigned RETRO_ENV_GET_VARIABLE = 15;
constexpr unsigned RETRO_ENV_SET_VARIABLES = 16;
constexpr unsigned RETRO_ENV_GET_VARIABLE_UPDATE = 17;
constexpr unsigned RETRO_ENV_SET_SUPPORT_NO_GAME = 18;
constexpr unsigned RETRO_ENV_GET_LOG_INTERFACE = 27;
constexpr unsigned RETRO_ENV_GET_CORE_ASSETS_DIRECTORY = 30;
constexpr unsigned RETRO_ENV_GET_SAVE_DIRECTORY = 31;
constexpr unsigned RETRO_ENV_SET_SYSTEM_AV_INFO = 32;
constexpr unsigned RETRO_ENV_SET_CONTROLLER_INFO = 35;
constexpr unsigned RETRO_ENV_SET_GEOMETRY = 37;
constexpr unsigned RETRO_ENV_GET_LANGUAGE = 39;

constexpr unsigned RETRO_PIXEL_FORMAT_0RGB1555 = 0;
constexpr unsigned RETRO_PIXEL_FORMAT_XRGB8888 = 1;
constexpr unsigned RETRO_PIXEL_FORMAT_RGB565 = 2;

std::mutex g_mtx;
LibHandle g_lib = nullptr;
CoreApi g_api{};
bool g_game_loaded = false;
const char* g_mame_media = "cart";
std::unordered_map<std::string, std::string> g_core_options;
unsigned g_src_pixel_format = RETRO_PIXEL_FORMAT_0RGB1555;
ExonFrameInfo g_frame_info{320, 240, 3, 60.0, 44100.0};
std::vector<uint8_t> g_video_rgba;
std::vector<int16_t> g_audio_ring;
int16_t g_buttons[8][20] = {};
std::string g_system_dir = ".";
std::string g_save_dir = ".";
std::string g_last_error;

#if defined(_WIN32)
constexpr int kWaveBufCount = 6;
constexpr size_t kWaveBufFrames = 1024;
HWAVEOUT g_wave_out = nullptr;
WAVEHDR g_wave_hdrs[kWaveBufCount] = {};
int16_t g_wave_data[kWaveBufCount][kWaveBufFrames * 2] = {};
int g_wave_cursor = 0;
std::vector<int16_t> g_wave_accum;

void audio_close_device() {
  if (g_wave_out) {
    waveOutReset(g_wave_out);
    for (int i = 0; i < kWaveBufCount; ++i) {
      if (g_wave_hdrs[i].dwFlags & WHDR_PREPARED) {
        waveOutUnprepareHeader(g_wave_out, &g_wave_hdrs[i], sizeof(WAVEHDR));
      }
    }
    waveOutClose(g_wave_out);
    g_wave_out = nullptr;
  }
  g_wave_accum.clear();
  g_wave_cursor = 0;
}

void audio_open_device(double sample_rate) {
  audio_close_device();
  WAVEFORMATEX wf{};
  wf.wFormatTag = WAVE_FORMAT_PCM;
  wf.nChannels = 2;
  wf.nSamplesPerSec = static_cast<DWORD>(sample_rate > 8000 ? sample_rate : 44100);
  wf.wBitsPerSample = 16;
  wf.nBlockAlign = 4;
  wf.nAvgBytesPerSec = wf.nSamplesPerSec * wf.nBlockAlign;
  if (waveOutOpen(&g_wave_out, WAVE_MAPPER, &wf, 0, 0, CALLBACK_NULL) != MMSYSERR_NOERROR) {
    g_wave_out = nullptr;
    return;
  }
  for (int i = 0; i < kWaveBufCount; ++i) {
    std::memset(&g_wave_hdrs[i], 0, sizeof(WAVEHDR));
    g_wave_hdrs[i].lpData = reinterpret_cast<LPSTR>(g_wave_data[i]);
    g_wave_hdrs[i].dwBufferLength = static_cast<DWORD>(kWaveBufFrames * 2 * sizeof(int16_t));
    waveOutPrepareHeader(g_wave_out, &g_wave_hdrs[i], sizeof(WAVEHDR));
  }
}

void audio_push_device(const int16_t* samples, size_t stereo_samples) {
  if (!g_wave_out || !samples || stereo_samples == 0) return;
  g_wave_accum.insert(g_wave_accum.end(), samples, samples + stereo_samples);
  const size_t chunk = kWaveBufFrames * 2;
  while (g_wave_accum.size() >= chunk) {
    WAVEHDR& hdr = g_wave_hdrs[g_wave_cursor];
    if (hdr.dwFlags & WHDR_INQUEUE) {
      // Kuyruk doluysa ses takilmasini onlemek icin fazla ornegi dusur
      if (g_wave_accum.size() > chunk * 4) g_wave_accum.clear();
      break;
    }
    std::memcpy(g_wave_data[g_wave_cursor], g_wave_accum.data(), chunk * sizeof(int16_t));
    g_wave_accum.erase(g_wave_accum.begin(), g_wave_accum.begin() + static_cast<ptrdiff_t>(chunk));
    hdr.dwBufferLength = static_cast<DWORD>(chunk * sizeof(int16_t));
    waveOutWrite(g_wave_out, &hdr, sizeof(WAVEHDR));
    g_wave_cursor = (g_wave_cursor + 1) % kWaveBufCount;
  }
}
#elif defined(EXON_LINUX)
SDL_AudioStream* stream = nullptr;
void audio_close_device() {
  if (!stream) return;
  SDL_DestroyAudioStream(stream);
  stream = nullptr;
  SDL_QuitSubSystem(SDL_INIT_AUDIO);
}
void audio_open_device(double rate) {
  audio_close_device();
  if (!SDL_InitSubSystem(SDL_INIT_AUDIO)) return;
  SDL_AudioSpec spec{SDL_AUDIO_S16, 2, int(rate > 0 ? rate : 48000)};
  stream = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, nullptr, nullptr);
  if (stream) SDL_ResumeAudioStreamDevice(stream);
  else SDL_QuitSubSystem(SDL_INIT_AUDIO);
}
void audio_push_device(const int16_t* samples, size_t count) {
  if (stream && SDL_GetAudioStreamQueued(stream) < 19200)
    SDL_PutAudioStreamData(stream, samples, int(count * sizeof(int16_t)));
}
#endif

void cb_log_printf(int /*level*/, const char* /*fmt*/, ...) {}

bool cb_environment(unsigned cmd, void* data) {
  switch (cmd) {
    case 14: // RETRO_ENVIRONMENT_SET_HW_RENDER
      return hwvideo::request(static_cast<hwvideo::Callbacks*>(data));
    case 56: // RETRO_ENVIRONMENT_GET_PREFERRED_HW_RENDER
      if(!data) return false;
#if defined(_WIN32) || defined(EXON_LINUX)
      *static_cast<unsigned*>(data)=3; // OpenGL core
#else
      *static_cast<unsigned*>(data)=4; // GLES 3
#endif
      return true;
    case RETRO_ENV_GET_CAN_DUPE:
      if (data) *reinterpret_cast<bool*>(data) = true;
      return true;
    case RETRO_ENV_SET_PIXEL_FORMAT:
      if (data) {
        g_src_pixel_format = *reinterpret_cast<unsigned*>(data);
        return true;
      }
      return false;
    case RETRO_ENV_GET_SYSTEM_DIRECTORY:
    case RETRO_ENV_GET_CORE_ASSETS_DIRECTORY:
      if (data) *reinterpret_cast<const char**>(data) = g_system_dir.c_str();
      return true;
    case RETRO_ENV_GET_SAVE_DIRECTORY:
      if (data) *reinterpret_cast<const char**>(data) = g_save_dir.c_str();
      return true;
    case RETRO_ENV_GET_LOG_INTERFACE:
      if (data) reinterpret_cast<retro_log_callback*>(data)->log = cb_log_printf;
      return true;
    case RETRO_ENV_GET_VARIABLE: {
      auto* variable = static_cast<retro_variable*>(data);
      if (!variable || !variable->key) return false;
      // MAME uses the parent directory as driver and the selected media slot.
      if (std::strcmp(variable->key, "mame_softlists_enable") == 0) {
        variable->value = "disabled";
        return true;
      }
      if (std::strcmp(variable->key, "mame_media_type") == 0) {
        variable->value = g_mame_media;
        return true;
      }
      if (std::strcmp(variable->key, "parallel-n64-gfxplugin") == 0) {
        variable->value = "angrylion";
        return true;
      }
      if (std::strcmp(variable->key, "parallel-n64-rspplugin") == 0) {
        variable->value = "cxd4";
        return true;
      }
      const auto found = g_core_options.find(variable->key);
      variable->value = found == g_core_options.end() ? nullptr : found->second.c_str();
      return variable->value != nullptr;
    }
    case RETRO_ENV_GET_VARIABLE_UPDATE:
      if (data) *reinterpret_cast<bool*>(data) = false;
      return true;
    case RETRO_ENV_SET_VARIABLES: {
      if (!data) return true;
      // Legacy Libretro options use "Description; default|alternative|...".
      for (auto* option = static_cast<const retro_variable*>(data); option->key; ++option) {
        if (!option->value) continue;
        const std::string definition(option->value);
        const auto separator = definition.find("; ");
        if (separator == std::string::npos) continue;
        const auto start = separator + 2;
        g_core_options[option->key] = definition.substr(start, definition.find('|', start) - start);
      }
      return true;
    }
    case RETRO_ENV_SET_INPUT_DESCRIPTORS:
    case RETRO_ENV_SET_SUPPORT_NO_GAME:
    case RETRO_ENV_SET_CONTROLLER_INFO:
      return true;
    case RETRO_ENV_SET_SYSTEM_AV_INFO:
      if (data) {
        const auto* av = reinterpret_cast<const retro_system_av_info*>(data);
        g_frame_info.width = av->geometry.base_width;
        g_frame_info.height = av->geometry.base_height;
        if (av->timing.fps > 0) g_frame_info.fps = av->timing.fps;
        if (av->timing.sample_rate > 0) g_frame_info.sample_rate = av->timing.sample_rate;
      }
      return true;
    case RETRO_ENV_SET_GEOMETRY:
      if (data) {
        const auto* geo = reinterpret_cast<const retro_game_geometry*>(data);
        if (geo->base_width > 0) g_frame_info.width = geo->base_width;
        if (geo->base_height > 0) g_frame_info.height = geo->base_height;
      }
      return true;
    case RETRO_ENV_GET_LANGUAGE:
      if (data) *reinterpret_cast<unsigned*>(data) = 0; /* English varsayilan */
      return true;
    default:
      return false;
  }
}

void cb_video_refresh(const void* data, unsigned width, unsigned height, size_t pitch) {
  if (!data || width == 0 || height == 0) return; /* dupe frame -> onceki kareyi koru */
  if (reinterpret_cast<uintptr_t>(data) == UINTPTR_MAX) {
    if(hwvideo::read(width,height,g_video_rgba)){
      g_frame_info.width=width;g_frame_info.height=height;g_frame_info.pixel_format=3;
    }
    return;
  }
  g_video_rgba.resize(static_cast<size_t>(width) * height * 4);
  const auto* src = reinterpret_cast<const uint8_t*>(data);
  uint8_t* dst = g_video_rgba.data();

  if (g_src_pixel_format == RETRO_PIXEL_FORMAT_XRGB8888) {
    for (unsigned y = 0; y < height; ++y) {
      const auto* row = reinterpret_cast<const uint32_t*>(src + y * pitch);
      uint8_t* out = dst + static_cast<size_t>(y) * width * 4;
      for (unsigned x = 0; x < width; ++x) {
        uint32_t px = row[x];
        out[x * 4 + 0] = static_cast<uint8_t>((px >> 16) & 0xFF);
        out[x * 4 + 1] = static_cast<uint8_t>((px >> 8) & 0xFF);
        out[x * 4 + 2] = static_cast<uint8_t>(px & 0xFF);
        out[x * 4 + 3] = 255;
      }
    }
  } else if (g_src_pixel_format == RETRO_PIXEL_FORMAT_RGB565) {
    for (unsigned y = 0; y < height; ++y) {
      const auto* row = reinterpret_cast<const uint16_t*>(src + y * pitch);
      uint8_t* out = dst + static_cast<size_t>(y) * width * 4;
      for (unsigned x = 0; x < width; ++x) {
        uint16_t px = row[x];
        out[x * 4 + 0] = static_cast<uint8_t>(((px >> 11) & 0x1F) * 255 / 31);
        out[x * 4 + 1] = static_cast<uint8_t>(((px >> 5) & 0x3F) * 255 / 63);
        out[x * 4 + 2] = static_cast<uint8_t>((px & 0x1F) * 255 / 31);
        out[x * 4 + 3] = 255;
      }
    }
  } else {
    /* 0RGB1555 */
    for (unsigned y = 0; y < height; ++y) {
      const auto* row = reinterpret_cast<const uint16_t*>(src + y * pitch);
      uint8_t* out = dst + static_cast<size_t>(y) * width * 4;
      for (unsigned x = 0; x < width; ++x) {
        uint16_t px = row[x];
        out[x * 4 + 0] = static_cast<uint8_t>(((px >> 10) & 0x1F) * 255 / 31);
        out[x * 4 + 1] = static_cast<uint8_t>(((px >> 5) & 0x1F) * 255 / 31);
        out[x * 4 + 2] = static_cast<uint8_t>((px & 0x1F) * 255 / 31);
        out[x * 4 + 3] = 255;
      }
    }
  }

  g_frame_info.width = width;
  g_frame_info.height = height;
  g_frame_info.pixel_format = 3;
}

void cb_audio_sample(int16_t left, int16_t right) {
  int16_t pair[2] = {left, right};
#if defined(_WIN32) || defined(EXON_LINUX)
  audio_push_device(pair, 2);
#endif
  if (g_audio_ring.size() < 48000 * 2) {
    g_audio_ring.push_back(left);
    g_audio_ring.push_back(right);
  }
}

size_t cb_audio_batch(const int16_t* data, size_t frames) {
  if (!data || frames == 0) return 0;
  const size_t samples = frames * 2;
#if defined(_WIN32) || defined(EXON_LINUX)
  audio_push_device(data, samples);
#endif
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

EXON_API void exon_set_directories(const char* system_dir, const char* save_dir) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (system_dir && system_dir[0]) g_system_dir = system_dir;
  if (save_dir && save_dir[0]) g_save_dir = save_dir;
}

EXON_API const char* exon_get_last_error(void) {
  return g_last_error.c_str();
}

EXON_API void exon_set_mame_media(int32_t slot) {
  g_mame_media = slot == 1 ? "cass" : slot == 2 ? "flop" : "cart";
}

EXON_API int32_t exon_load_core(const char* core_library_path) {
  std::lock_guard<std::mutex> lock(g_mtx);
  hwvideo::Restore restore;
  if(hwvideo::cb.reset) hwvideo::bind();
  g_last_error.clear();
  if (!core_library_path || !core_library_path[0]) {
    g_last_error = "Cekirdek dosya yolu bos.";
    return -1;
  }

  if (g_lib) {
    if (g_game_loaded && g_api.unload_game) g_api.unload_game();
    hwvideo::close();
    if (g_api.deinit) g_api.deinit();
    close_lib(g_lib);
    g_lib = nullptr;
    g_game_loaded = false;
  }
#if defined(_WIN32) || defined(EXON_LINUX)
  audio_close_device();
#endif

  g_core_options.clear();
  g_lib = open_lib(core_library_path);
  if (!g_lib) {
    g_last_error = std::string("Cekirdek kutuphanesi acilamadi: ") + core_library_path + " (" + last_os_error() + ")";
    return -2;
  }

  g_api = CoreApi{};
  bool ok =
      bind_sym(g_api.init, "retro_init") &&
      bind_sym(g_api.deinit, "retro_deinit") &&
      bind_sym(g_api.get_system_info, "retro_get_system_info") &&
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

  /* Opsiyonel sembol */
  bind_sym(g_api.set_controller_port_device, "retro_set_controller_port_device");

  if (!ok) {
    g_last_error = "Cekirdek dosyasi gecerli bir libretro kutuphanesi degil (eksik sembol).";
    close_lib(g_lib);
    g_lib = nullptr;
    return -3;
  }

  g_src_pixel_format = RETRO_PIXEL_FORMAT_0RGB1555;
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
  hwvideo::Restore restore;
  if(hwvideo::cb.reset) hwvideo::bind();
  g_last_error.clear();
  if (!g_lib) {
    g_last_error = "Oyun yuklenmeden once sistem cekirdegi yuklenmelidir.";
    return -1;
  }
  if (!rom_path || !rom_path[0]) {
    g_last_error = "ROM dosya yolu bos.";
    return -2;
  }

  retro_system_info sys_info{};
  g_api.get_system_info(&sys_info);

  retro_game_info info{};
  info.path = rom_path;
  info.data = nullptr;
  info.size = 0;
  info.meta = nullptr;

  std::vector<char> rom_bytes;
  if (!sys_info.need_fullpath) {
    std::ifstream file(std::filesystem::u8path(rom_path), std::ios::binary | std::ios::ate);
    if (!file.is_open()) {
      g_last_error = std::string("ROM dosyasi acilamadi: ") + rom_path;
      return -3;
    }
    const std::streamsize sz = file.tellg();
    if (sz <= 0) {
      g_last_error = "ROM dosyasi bos (0 bayt).";
      return -4;
    }
    file.seekg(0, std::ios::beg);
    rom_bytes.resize(static_cast<size_t>(sz));
    if (!file.read(rom_bytes.data(), sz)) {
      g_last_error = "ROM dosyasi okunamadi.";
      return -5;
    }
    info.data = rom_bytes.data();
    info.size = rom_bytes.size();
  } else {
    std::ifstream check(std::filesystem::u8path(rom_path), std::ios::binary);
    if (!check.is_open()) {
      g_last_error = std::string("ROM dosyasi diskte bulunamadi: ") + rom_path;
      return -3;
    }
  }

  if (!g_api.load_game(&info)) {
    hwvideo::close();
    g_last_error = std::string("Cekirdek bu ROM dosyasini acamadi (desteklenen uzantilar: ") +
                   (sys_info.valid_extensions ? sys_info.valid_extensions : "bilinmiyor") + ").";
    return -6;
  }

  if (g_api.set_controller_port_device) {
    for (unsigned port = 0; port < 2; ++port) g_api.set_controller_port_device(port, 1); /* RETRO_DEVICE_JOYPAD */
  }

  retro_system_av_info av{};
  g_api.get_system_av_info(&av);
  if(!hwvideo::start(av.geometry.max_width?av.geometry.max_width:av.geometry.base_width,
                     av.geometry.max_height?av.geometry.max_height:av.geometry.base_height)){
    g_api.unload_game();
    hwvideo::close();
    g_last_error="OpenGL kare tamponu olusturulamadi.";
    return -7;
  }
  g_frame_info.width = av.geometry.base_width > 0 ? av.geometry.base_width : 320;
  g_frame_info.height = av.geometry.base_height > 0 ? av.geometry.base_height : 240;
  g_frame_info.fps = av.timing.fps > 0 ? av.timing.fps : 60.0;
  g_frame_info.sample_rate = av.timing.sample_rate > 0 ? av.timing.sample_rate : 44100.0;
  g_video_rgba.clear();
  g_audio_ring.clear();
  std::memset(g_buttons, 0, sizeof(g_buttons));

#if defined(_WIN32) || defined(EXON_LINUX)
  audio_open_device(g_frame_info.sample_rate);
#endif

  g_game_loaded = true;
  return 0;
}

EXON_API void exon_run_frame(void) {
  std::lock_guard<std::mutex> lock(g_mtx);
  hwvideo::Restore restore;
  if(hwvideo::cb.reset) hwvideo::bind();
  if (g_lib && g_game_loaded && g_api.run) {
    g_api.run();
  }
}

EXON_API void exon_unload_game(void) {
  std::lock_guard<std::mutex> lock(g_mtx);
  hwvideo::Restore restore;
  if(hwvideo::cb.reset) hwvideo::bind();
  if (g_lib && g_game_loaded && g_api.unload_game) {
    g_api.unload_game();
    g_game_loaded = false;
  }
#if defined(_WIN32) || defined(EXON_LINUX)
  audio_close_device();
#endif
}

EXON_API void exon_unload_core(void) {
  std::lock_guard<std::mutex> lock(g_mtx);
  hwvideo::Restore restore;
  if(hwvideo::cb.reset) hwvideo::bind();
  if (g_lib) {
    if (g_game_loaded && g_api.unload_game) g_api.unload_game();
    hwvideo::close();
    if (g_api.deinit) g_api.deinit();
    close_lib(g_lib);
    g_lib = nullptr;
    g_game_loaded = false;
  }
#if defined(_WIN32) || defined(EXON_LINUX)
  audio_close_device();
#endif
}

EXON_API void exon_set_input_button(uint32_t port, uint32_t button_id, int16_t value) {
  if (port < 8 && button_id < 20) {
    g_buttons[port][button_id] = value;
  }
}

EXON_API void exon_clear_inputs(void) {
  std::memset(g_buttons, 0, sizeof(g_buttons));
}

EXON_API int32_t exon_get_frame_info(ExonFrameInfo* out_info) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (!out_info) return -1;
  *out_info = g_frame_info;
  return 0;
}

EXON_API const uint8_t* exon_get_video_buffer(size_t* out_byte_size) {
  std::lock_guard<std::mutex> lock(g_mtx);
  if (out_byte_size) *out_byte_size = g_video_rgba.size();
  return g_video_rgba.empty() ? nullptr : g_video_rgba.data();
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
  hwvideo::Restore restore;
  if(hwvideo::cb.reset) hwvideo::bind();
  g_last_error.clear();
  if (!g_lib || !g_game_loaded || !state_file_path || !state_file_path[0]) {
    g_last_error = "Kayit alinacak aktif oyun yok.";
    return -1;
  }
  const size_t sz = g_api.serialize_size();
  if (sz == 0) {
    g_last_error = "Bu cekirdek anlik kayit (Save State) desteklemiyor.";
    return -2;
  }
  std::vector<uint8_t> buf(sz);
  if (!g_api.serialize(buf.data(), sz)) {
    g_last_error = "Cekirdek kayit verisini olusturamadi.";
    return -3;
  }

  std::error_code ec;
  const auto target_path = std::filesystem::u8path(state_file_path);
  if (target_path.has_parent_path()) {
    std::filesystem::create_directories(target_path.parent_path(), ec);
    if (ec) {
      g_last_error = std::string("Kayit klasoru olusturulamadi: ") + ec.message();
      return -4;
    }
  }

  auto tmp_path = target_path;
  tmp_path += ".tmp";
  {
    std::ofstream out(tmp_path, std::ios::binary | std::ios::trunc);
    if (!out.is_open()) {
      g_last_error = std::string("Kayit dosyasina yazilamadi: ") + state_file_path;
      return -4;
    }
    out.write(reinterpret_cast<const char*>(buf.data()), static_cast<std::streamsize>(sz));
    out.flush();
    if (!out.good()) {
      g_last_error = "Kayit dosyasi diske tam yazilamadi.";
      return -5;
    }
  }

  std::filesystem::rename(tmp_path, target_path, ec);
  if (ec) {
    std::error_code rm_ec;
    std::filesystem::remove(target_path, rm_ec);
    ec.clear();
    std::filesystem::rename(tmp_path, target_path, ec);
    if (ec) {
      g_last_error = std::string("Kayit dosyasi guncellenemedi: ") + ec.message();
      return -5;
    }
  }
  return 0;
}

EXON_API int32_t exon_load_state_from_file(const char* state_file_path) {
  std::lock_guard<std::mutex> lock(g_mtx);
  hwvideo::Restore restore;
  if(hwvideo::cb.reset) hwvideo::bind();
  g_last_error.clear();
  if (!g_lib || !g_game_loaded || !state_file_path || !state_file_path[0]) {
    g_last_error = "Kayit yuklenecek aktif oyun yok.";
    return -1;
  }
  std::ifstream in(std::filesystem::u8path(state_file_path), std::ios::binary | std::ios::ate);
  if (!in.is_open()) {
    g_last_error = "Bu slot icin kayit dosyasi bulunamadi.";
    return -2;
  }
  const std::streamsize sz = in.tellg();
  if (sz <= 0) {
    g_last_error = "Kayit dosyasi bos veya bozuk (0 bayt).";
    return -3;
  }
  in.seekg(0, std::ios::beg);
  std::vector<uint8_t> buf(static_cast<size_t>(sz));
  if (!in.read(reinterpret_cast<char*>(buf.data()), sz)) {
    g_last_error = "Kayit dosyasi okunamadi.";
    return -3;
  }

  bool ok = g_api.unserialize(buf.data(), buf.size());
  if (!ok && g_api.run) {
    g_api.run();
    ok = g_api.unserialize(buf.data(), buf.size());
  }
  if (!ok) {
    g_last_error = "Kayit dosyasi bu oyun veya cekirdek surumuyle uyumsuz.";
    return -4;
  }
  if (g_api.run) {
    g_api.run();
  }
  return 0;
}

}  // extern "C"
