cmake_minimum_required(VERSION 3.13)
project(pixez_single_instance LANGUAGES CXX)

set(PLUGIN_NAME "pixez_single_instance_plugin")
add_library(${PLUGIN_NAME} SHARED
  "pixez_single_instance_plugin.cc"
  "single_instance_plugin.cc"
)
apply_standard_settings(${PLUGIN_NAME})
set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
target_include_directories(${PLUGIN_NAME} PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter)
set(pixez_single_instance_bundled_libraries "" PARENT_SCOPE)
