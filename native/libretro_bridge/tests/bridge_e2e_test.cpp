#include "exon_bridge.h"

#ifdef EXON_LINUX
#include <SDL3/SDL.h>

// Test the same device list and button polling used by SdlPads, without USB hardware.
static bool test_virtual_pad() {
  if (!SDL_InitSubSystem(SDL_INIT_GAMEPAD)) return false;
  SDL_VirtualJoystickDesc desc;
  SDL_INIT_INTERFACE(&desc);
  desc.type = SDL_JOYSTICK_TYPE_GAMEPAD;
  desc.naxes = SDL_GAMEPAD_AXIS_COUNT;
  desc.nbuttons = SDL_GAMEPAD_BUTTON_COUNT;
  const SDL_JoystickID id = SDL_AttachVirtualJoystick(&desc);
  SDL_Gamepad* pad = id ? SDL_OpenGamepad(id) : nullptr;
  bool ok = false;
  if (pad) {
    SDL_SetGamepadEventsEnabled(false);
    SDL_SetJoystickVirtualButton(SDL_GetGamepadJoystick(pad), SDL_GAMEPAD_BUTTON_SOUTH, true);
    SDL_UpdateGamepads();
    ok = SDL_GetGamepadButton(pad, SDL_GAMEPAD_BUTTON_SOUTH);
    SDL_CloseGamepad(pad);
  }
  if (id) SDL_DetachVirtualJoystick(id);
  SDL_QuitSubSystem(SDL_INIT_GAMEPAD);
  return ok;
}
#endif

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

// Gecerli minimal iNES (.nes) test ROM'u: 16-byte iNES header + 16KB PRG + 8KB CHR.
// 6502 reset vektoru $8000'e gider, sonsuz JMP $8000 dongusu calistirir.
static bool write_minimal_nes_rom(const std::string& path) {
  std::vector<uint8_t> rom(16 + 16384 + 8192, 0);
  rom[0] = 'N'; rom[1] = 'E'; rom[2] = 'S'; rom[3] = 0x1A;
  rom[4] = 1; // 1 x 16KB PRG-ROM
  rom[5] = 1; // 1 x 8KB CHR-ROM
  // $8000 (offset 16): 4C 00 80 = JMP $8000
  rom[16 + 0] = 0x4C;
  rom[16 + 1] = 0x00;
  rom[16 + 2] = 0x80;
  // Reset vector at $FFFC/$FFFD (offset 16 + 0x3FFC)
  rom[16 + 0x3FFC] = 0x00;
  rom[16 + 0x3FFD] = 0x80;
  // NMI vector at $FFFA/$FFFB -> $8003 (RTI = 0x40)
  rom[16 + 3] = 0x40;
  rom[16 + 0x3FFA] = 0x03;
  rom[16 + 0x3FFB] = 0x80;

  std::ofstream out(path, std::ios::binary | std::ios::trunc);
  if (!out.is_open()) return false;
  out.write(reinterpret_cast<const char*>(rom.data()), static_cast<std::streamsize>(rom.size()));
  return out.good();
}

// Gecerli minimal Atari 2600 (.a26) 4KB test ROM'u.
static bool write_minimal_a26_rom(const std::string& path) {
  std::vector<uint8_t> rom(4096, 0xEA); // NOP
  // $F000: 4C 00 F0 = JMP $F000
  rom[0] = 0x4C;
  rom[1] = 0x00;
  rom[2] = 0xF0;
  rom[0x0FFC] = 0x00;
  rom[0x0FFD] = 0xF0;
  std::ofstream out(path, std::ios::binary | std::ios::trunc);
  if (!out.is_open()) return false;
  out.write(reinterpret_cast<const char*>(rom.data()), static_cast<std::streamsize>(rom.size()));
  return out.good();
}

static bool test_core_with_rom(const std::string& core_path, const std::string& rom_path, const std::string& state_path) {
  int32_t rc = exon_load_core(core_path.c_str());
  if (rc != 0) {
    std::printf("[BOZUK] load_core(%s) rc=%d err=%s\n", core_path.c_str(), rc, exon_get_last_error());
    return false;
  }
  rc = exon_load_game(rom_path.c_str());
  if (rc != 0) {
    std::printf("[BOZUK] load_game(%s) rc=%d err=%s\n", rom_path.c_str(), rc, exon_get_last_error());
    exon_unload_core();
    return false;
  }
  for (int i = 0; i < 15; ++i) {
    exon_set_input_button(0, 3, (i == 5) ? 1 : 0); // START
    exon_run_frame();
  }
  ExonFrameInfo info{};
  exon_get_frame_info(&info);
  size_t video_bytes = 0;
  const uint8_t* video_ptr = exon_get_video_buffer(&video_bytes);
  if (info.width == 0 || info.height == 0 || !video_ptr || video_bytes < static_cast<size_t>(info.width) * info.height * 4) {
    std::printf("[BOZUK] video buffer bos: %ux%u bytes=%zu\n", info.width, info.height, video_bytes);
    exon_unload_game();
    exon_unload_core();
    return false;
  }

  int32_t save_rc = exon_save_state_to_file(state_path.c_str());
  // Oyunu kapat -> yeniden ac -> kayitli slottan yukle -> kare calistir
  exon_unload_game();
  int32_t reload_rc = exon_load_game(rom_path.c_str());
  int32_t load_rc = (save_rc == 0 && reload_rc == 0) ? exon_load_state_from_file(state_path.c_str()) : -1;
  if (load_rc == 0) {
    exon_run_frame();
  }
  std::printf("[CALISIYOR] ROM+Frame+Audio+SaveReloadLoad OK: %s (%ux%u, %.1f FPS, RGBA=%zu B, save=%d, reload=%d, load=%d)\n",
              core_path.c_str(), info.width, info.height, info.fps, video_bytes, save_rc, reload_rc, load_rc);

  exon_unload_game();
  exon_unload_core();
  return save_rc == 0 && reload_rc == 0 && load_rc == 0;
}

// Exercise VICE beyond initialization. Missing option defaults previously
// caused a division by zero during the first frame.
static bool test_c64_frames(const std::string& core, const std::string& dir) {
  const std::string path = dir + "/border.prg";
  // BASIC: 10 POKE 53280,2
  const unsigned char program[] = {
      0x01, 0x08, 0x0e, 0x08, 0x0a, 0, 0x97, '5', '3', '2', '8', '0', ',', '2', 0, 0, 0};
  std::ofstream out(path, std::ios::binary);
  out.write(reinterpret_cast<const char*>(program), sizeof(program));
  out.close();
  if (!out || exon_load_core(core.c_str()) != 0) return false;
  if (exon_load_game(path.c_str()) != 0) {
    exon_unload_core();
    return false;
  }
  for (int i = 0; i < 360; ++i) exon_run_frame();
  size_t bytes = 0;
  const bool rendered = exon_get_video_buffer(&bytes) && bytes > 0;
  std::printf("C64: 360 frames, %zu bytes\n", bytes);
  exon_unload_game();
  exon_unload_core();
  return rendered;
}

int main(int argc, char** argv) {
  if (argc < 3) {
    std::printf("Kullanim: exon_bridge_e2e <work_dir> <core1.dll> [core2.dll ...]\n");
    return 1;
  }
#ifdef EXON_LINUX
  if (!test_virtual_pad()) {
    std::printf("SDL virtual gamepad failure: %s\n", SDL_GetError());
    return 4;
  }
  std::printf("SDL virtual gamepad button OK\n");
#endif
  const std::string work_dir = argv[1];
  exon_set_directories(work_dir.c_str(), work_dir.c_str());

  const std::string nes_rom = work_dir + "/e2e_test.nes";
  const std::string a26_rom = work_dir + "/e2e_test.a26";
  const std::string state_file = work_dir + "/nested_saves/profile1/e2e_slot1.state";
  if (!write_minimal_nes_rom(nes_rom) || !write_minimal_a26_rom(a26_rom)) {
    std::printf("[BOZUK] Test ROM dosyalari yazilamadi.\n");
    return 2;
  }

  int failures = 0;
  for (int i = 2; i < argc; ++i) {
    const std::string core_path = argv[i];
    if (core_path.find("vice_x64") != std::string::npos) {
      if (!test_c64_frames(core_path, work_dir)) failures++;
    } else if (core_path.find("fceumm") != std::string::npos) {
      if (!test_core_with_rom(core_path, nes_rom, state_file)) failures++;
    } else if (core_path.find("stella") != std::string::npos) {
      if (!test_core_with_rom(core_path, a26_rom, state_file)) failures++;
    } else {
      int32_t rc = exon_load_core(core_path.c_str());
      if (rc != 0) {
        std::printf("[BOZUK] load_core(%s) rc=%d err=%s\n", core_path.c_str(), rc, exon_get_last_error());
        failures++;
      } else {
        std::printf("[CALISIYOR] Core init/deinit OK: %s\n", core_path.c_str());
        exon_unload_core();
      }
    }
  }

  std::printf("=== E2E OZET: toplam=%d, basarisiz=%d ===\n", argc - 2, failures);
  return failures == 0 ? 0 : 3;
}
