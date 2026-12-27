@echo off
setlocal
set "GODOT=D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Open project.godot in Godot 4.7 and press F5.
  pause
  exit /b 1
)
pushd "%~dp0"
if not exist ".godot\imported\soldier.glb-*.scn" goto import
if not exist ".godot\imported\tank.glb-*.scn" goto import
for %%F in (assets\sfx\*.wav assets\music\*.wav) do if not exist ".godot\imported\%%~nxF-*.sample" goto import
for %%F in (assets\ui\icons\*.png) do if not exist ".godot\imported\%%~nxF-*.ctex" goto import
goto play
:import
echo Importing models, icons and sound effects...
start "" /wait "%GODOT%" --headless --path . --import
if errorlevel 1 (
  echo Asset import failed. Open project.godot in the Godot editor.
  pause
  popd
  exit /b 1
)
:play
start "" "%GODOT%" --path . %*
popd
