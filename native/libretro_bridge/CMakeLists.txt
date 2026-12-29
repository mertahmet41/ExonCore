cmake_minimum_required(VERSION 3.18)
project(exon_bridge LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

add_library(exon_bridge SHARED
  src/exon_bridge.cpp
)

target_include_directories(exon_bridge PUBLIC
  ${CMAKE_CURRENT_SOURCE_DIR}/include
)

if (WIN32)
  target_compile_definitions(exon_bridge PRIVATE EXON_BRIDGE_EXPORTS)
  target_link_libraries(exon_bridge PRIVATE winmm opengl32 gdi32 user32)

  add_executable(exon_bridge_e2e tests/bridge_e2e_test.cpp)
  target_link_libraries(exon_bridge_e2e PRIVATE exon_bridge)
elseif(ANDROID)
  target_link_libraries(exon_bridge PRIVATE dl EGL GLESv3)
elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux")
  include(FetchContent)
  set(SDL_SHARED ON CACHE BOOL "" FORCE)
  foreach(option STATIC INSTALL TEST_LIBRARY TESTS EXAMPLES VIDEO WAYLAND X11)
    set(SDL_${option} OFF CACHE BOOL "" FORCE)
  endforeach()
  set(SDL_UNIX_CONSOLE_BUILD ON CACHE BOOL "" FORCE)
  FetchContent_Declare(sdl3
    URL https://github.com/libsdl-org/SDL/releases/download/release-3.4.22/SDL3-3.4.22.tar.gz
    URL_HASH SHA256=60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427)
  FetchContent_MakeAvailable(sdl3)
  target_compile_definitions(exon_bridge PRIVATE EXON_LINUX)
  target_link_libraries(exon_bridge PRIVATE dl EGL SDL3::SDL3)
  set_target_properties(exon_bridge PROPERTIES INSTALL_RPATH "$ORIGIN")
  add_executable(exon_bridge_e2e EXCLUDE_FROM_ALL tests/bridge_e2e_test.cpp)
  target_compile_definitions(exon_bridge_e2e PRIVATE EXON_LINUX)
  target_link_libraries(exon_bridge_e2e PRIVATE exon_bridge SDL3::SDL3)
else()
  target_link_libraries(exon_bridge PRIVATE dl)
endif()
