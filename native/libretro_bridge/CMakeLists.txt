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
  target_link_libraries(exon_bridge PRIVATE winmm)
else()
  target_link_libraries(exon_bridge PRIVATE dl)
endif()
