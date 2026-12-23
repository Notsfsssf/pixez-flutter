cmake_minimum_required(VERSION 3.14)
project(pixez_single_instance LANGUAGES CXX)

set(PLUGIN_NAME "pixez_single_instance_plugin")
add_library(${PLUGIN_NAME} SHARED
  "pixez_single_instance_plugin_c_api.cpp"
  "single_instance_plugin.cpp"
)
apply_standard_settings(${PLUGIN_NAME})
target_compile_definitions(${PLUGIN_NAME} PRIVATE PIXEZ_SINGLE_INSTANCE_IMPL NOMINMAX)
target_compile_features(${PLUGIN_NAME} PRIVATE cxx_std_20)
target_include_directories(${PLUGIN_NAME} PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin windowsapp.lib)
set(pixez_single_instance_bundled_libraries "" PARENT_SCOPE)
