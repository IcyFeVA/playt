cmake_minimum_required(VERSION 3.22)
project(playt VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE RelWithDebInfo)
endif()

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Qml Quick OpenGL)
if(UNIX AND NOT APPLE)
  find_package(Qt6 REQUIRED COMPONENTS DBus)
endif()
find_package(PkgConfig REQUIRED)
pkg_check_modules(MPV REQUIRED IMPORTED_TARGET mpv>=2.2)

qt_standard_project_setup(REQUIRES 6.8)
include(GNUInstallDirs)

# Everything except main() is a library, so the tests drive the real app.
qt_add_library(playt_core STATIC)
set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(playt_core
  URI Playt
  VERSION 1.0
  RESOURCE_PREFIX /qt/qml
  OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/Playt
  SOURCES
    src/app.h src/app.cpp
    src/files.h src/files.cpp
    src/mpvplayer.h src/mpvplayer.cpp
    src/sleepinhibitor.h src/sleepinhibitor.cpp
  QML_FILES
    qml/Main.qml qml/Theme.qml qml/Icon.qml qml/IconButton.qml
    qml/Timeline.qml qml/LoopHandle.qml qml/VideoBar.qml qml/VolumeControl.qml
    qml/TracksMenu.qml qml/ImageView.qml qml/ImageBar.qml qml/TitleBar.qml
    qml/EmptyState.qml qml/Toast.qml qml/ResizeEdges.qml
  RESOURCES
    assets/fonts/HankenGrotesk.ttf
)
target_include_directories(playt_core PUBLIC src)
target_link_libraries(playt_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::OpenGL PkgConfig::MPV)
if(TARGET Qt6::DBus)
  target_link_libraries(playt_core PUBLIC Qt6::DBus)
endif()

qt_add_executable(playt src/main.cpp)
target_link_libraries(playt PRIVATE playt_core playt_coreplugin)

install(TARGETS playt RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
if(UNIX AND NOT APPLE)
  set(PLAYT_ID io.github.icyfeva.Playt)
  install(FILES packaging/${PLAYT_ID}.metainfo.xml DESTINATION ${CMAKE_INSTALL_DATADIR}/metainfo)
  install(FILES packaging/${PLAYT_ID}.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
  install(FILES packaging/${PLAYT_ID}.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
endif()

option(PLAYT_TESTS "Build the tests" ON)
if(PLAYT_TESTS)
  enable_testing()
  add_subdirectory(tests)
endif()
