cmake_minimum_required(VERSION 3.13)
project(pixez_document LANGUAGES CXX)

set(PLUGIN_NAME "pixez_document_plugin")
add_library(${PLUGIN_NAME} SHARED
  "pixez_document_plugin.cc"
  "messages.g.cc"
  "document_plugin.cc"
  "settings.cc"
)
apply_standard_settings(${PLUGIN_NAME})
set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
find_package(PkgConfig REQUIRED)
pkg_check_modules(GTK REQUIRED IMPORTED_TARGET gtk+-3.0)
target_include_directories(${PLUGIN_NAME} PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter PkgConfig::GTK pixez_paths_plugin)
set(pixez_document_bundled_libraries "" PARENT_SCOPE)
