cmake_minimum_required(VERSION 3.21)
project(calmwall LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(ECM REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml)
find_package(KF6 REQUIRED COMPONENTS Config)

# QML extension library — ships inside the wallpaper package at
# contents/ui/lib/libcalmwall.so and is loaded via a relative qmldir import.
add_library(calmwall SHARED
    src/analyzer.cpp
    src/palette.cpp
    src/plugin.cpp
)
target_link_libraries(calmwall
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    KF6::ConfigCore
)

# Unit test for the palette seam: fixture .colors files -> PaletteData.
enable_testing()
find_package(Qt6 REQUIRED COMPONENTS Test)
add_executable(test_palette tests/test_palette.cpp src/palette.cpp)
target_compile_definitions(test_palette PRIVATE
    TEST_FIXTURE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures"
)
target_link_libraries(test_palette
    Qt6::Core
    Qt6::Gui
    Qt6::Test
    KF6::ConfigCore
)
add_test(NAME test_palette COMMAND test_palette)

add_executable(test_analyzer tests/test_analyzer.cpp src/analyzer.cpp)
target_link_libraries(test_analyzer
    Qt6::Core
    Qt6::Gui
    Qt6::Test
)
add_test(NAME test_analyzer COMMAND test_analyzer)
