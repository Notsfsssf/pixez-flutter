cmake_minimum_required(VERSION 3.14)
project(pixez_paths LANGUAGES CXX)

set(PLUGIN_NAME "pixez_paths_plugin")
add_library(${PLUGIN_NAME} SHARED
  "pixez_paths_plugin_c_api.cpp"
  "messages.g.cpp"
)
apply_standard_settings(${PLUGIN_NAME})
target_compile_definitions(${PLUGIN_NAME} PRIVATE PIXEZ_PATHS_IMPL NOMINMAX)
set_source_files_properties(messages.g.cpp PROPERTIES COMPILE_OPTIONS /wd4505)
target_include_directories(${PLUGIN_NAME} PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)
set(pixez_paths_bundled_libraries "" PARENT_SCOPE)
