cmake_minimum_required(VERSION 3.14)
project(pixez_win32 LANGUAGES CXX)

set(PLUGIN_NAME "pixez_win32_plugin")
add_library(${PLUGIN_NAME} SHARED
  "pixez_win32_plugin_c_api.cpp"
  "messages.g.cpp"
  "win32_plugin.cpp"
)
apply_standard_settings(${PLUGIN_NAME})
target_compile_definitions(${PLUGIN_NAME} PRIVATE PIXEZ_WIN32_IMPL NOMINMAX)
target_compile_features(${PLUGIN_NAME} PRIVATE cxx_std_20)
set_source_files_properties(messages.g.cpp PROPERTIES COMPILE_OPTIONS /wd4505)
target_include_directories(${PLUGIN_NAME} PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin windowsapp.lib shell32.lib dwmapi.lib pixez_paths_plugin)
set(pixez_win32_bundled_libraries "" PARENT_SCOPE)
