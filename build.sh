#!/usr/bin/env bash
# Build calmwall: compile shaders, build the QML extension in the dev
# distrobox, assemble the package. Usage: ./build.sh [--install]
set -euo pipefail
cd "$(dirname "$0")"

# 1. shaders -> .qsb (qsb also validates the GLSL; runs in the container)
mkdir -p package/contents/ui/shaders
distrobox enter dev -- bash -lc "cd ~/src/calmwall/shaders_src && \
  /usr/lib64/qt6/bin/qsb --glsl 100,120,150 -o ../package/contents/ui/shaders/blur.frag.qsb blur.frag && \
  /usr/lib64/qt6/bin/qsb --glsl 100,120,150 -o ../package/contents/ui/shaders/grade.frag.qsb grade.frag && \
  /usr/lib64/qt6/bin/qsb --glsl 100,120,150 -o ../package/contents/ui/shaders/blur.vert.qsb blur.vert && \
  /usr/lib64/qt6/bin/qsb --glsl 100,120,150 -o ../package/contents/ui/shaders/grade.vert.qsb grade.vert"
echo "shaders ok"

# 1b. sync devstub harness with the package (drift here cost a debug cycle)
cp package/contents/ui/main.qml package/contents/ui/solver.js devstub/
cp -r package/contents/ui/shaders devstub/

# 2. C++ QML extension (inside the dev container)
distrobox enter dev -- bash -lc \
  "cmake -S ~/src/calmwall -B ~/src/calmwall/build -DCMAKE_BUILD_TYPE=Release >/dev/null \
   && cmake --build ~/src/calmwall/build -j8"
cp build/libcalmwall.so package/contents/ui/lib/libcalmwall.so
echo "lib ok"

# 3. tests
distrobox enter dev -- bash -lc "~/src/calmwall/build/test_palette 2>&1 | tail -1 && ~/src/calmwall/build/test_analyzer 2>&1 | tail -1"
node tests/test_solver.js >/dev/null && echo "js tests ok"

# 4. optional install/upgrade into the user plasma tree
if [[ "${1:-}" == "--install" ]]; then
  # --upgrade replaces an existing package AND exits non-zero when absent;
  # --install exits 0 but is a silent no-op when it already exists.
  if ! kpackagetool6 --type=Plasma/Wallpaper --upgrade package; then
    kpackagetool6 --type=Plasma/Wallpaper --install package
  fi
  echo "installed"
fi
