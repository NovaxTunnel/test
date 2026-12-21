# Pro Procedural World

A small Godot 4.2.1 3D project with a Blender-generated procedural world and an Android export workflow.

## Build locally

1. Install Blender, Godot 4.2.1, Java 17, and the Android SDK (Android 34 / Build Tools 34.0.0).
2. Generate the world: `blender --background --python scripts/generate_world.py`.
3. Generate the Godot project files: `python3 scripts/bootstrap_godot.py`.
4. Install the matching Godot 4.2.1 export templates into `~/.local/share/godot/export_templates/4.2.1.stable/`.
5. Open the project in Godot and export using the `Android` preset.

GitHub Actions performs these steps and uploads `build/game.apk` as the `android-game-apk` artifact.

## Controls

- Desktop: WASD or arrow keys to move, mouse to look, Space to jump, Escape to release the mouse.
- Touch devices: drag on the left half to move, drag on the right half to look, tap near the bottom-right edge to jump.
