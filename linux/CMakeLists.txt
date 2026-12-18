cmake_minimum_required(VERSION 3.13)
project(usb_mtp_client_plugin LANGUAGES CXX)

set(PLUGIN_NAME "usb_mtp_client_plugin")

add_library(${PLUGIN_NAME} SHARED
  "usb_mtp_client_plugin.cc"
)

apply_standard_settings(${PLUGIN_NAME})
target_compile_features(${PLUGIN_NAME} PRIVATE cxx_std_17)

set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)
target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter)
target_link_libraries(${PLUGIN_NAME} PRIVATE ${CMAKE_DL_LIBS})
target_link_libraries(${PLUGIN_NAME} PRIVATE PkgConfig::GTK)

set(usb_mtp_client_bundled_libraries
  ""
  PARENT_SCOPE
)
