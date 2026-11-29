cmake_minimum_required(VERSION 3.14)
project(pixez_weiss LANGUAGES CXX)

set(PLUGIN_NAME "pixez_weiss_plugin")
add_library(${PLUGIN_NAME} SHARED
  "pixez_weiss_plugin_c_api.cpp"
  "messages.g.cpp"
  "weiss_plugin.cpp"
)
apply_standard_settings(${PLUGIN_NAME})
target_compile_definitions(${PLUGIN_NAME} PRIVATE PIXEZ_WEISS_IMPL NOMINMAX)
set_source_files_properties(messages.g.cpp PROPERTIES COMPILE_OPTIONS /wd4505)
target_include_directories(${PLUGIN_NAME} PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)
set(pixez_weiss_bundled_libraries "" PARENT_SCOPE)
