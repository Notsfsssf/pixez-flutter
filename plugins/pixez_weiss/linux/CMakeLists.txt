cmake_minimum_required(VERSION 3.13)
project(pixez_weiss LANGUAGES CXX)

set(PLUGIN_NAME "pixez_weiss_plugin")
add_library(${PLUGIN_NAME} SHARED
  "pixez_weiss_plugin.cc"
  "messages.g.cc"
  "weiss_plugin.cc"
)
apply_standard_settings(${PLUGIN_NAME})
set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
target_include_directories(${PLUGIN_NAME} PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter)
set(pixez_weiss_bundled_libraries "" PARENT_SCOPE)
