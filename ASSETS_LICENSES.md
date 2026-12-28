# Third-party assets and licences

No GTA or other commercial-game content is used. Every external asset is listed here.

| Asset | Source | Licence | Changes made |
|---|---|---|---|
| Six human avatars + 8 motion clips | [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) | MIT (`game/assets/characters/LICENSE-Rocketbox.txt`) | Textures downscaled; specular maps dropped; clips converted to one AnimationLibrary, horizontal root motion removed |
| Car Concept (hero car) | [Khronos glTF Sample Assets](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept), by Eric Chadwick / Darmstadt Graphics Group | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (logos/trademarks excluded) | Khronos logo, tyre lettering and English dashboard captions removed (`game/tools/sanitize_car.py`); glazing and paint overridden in-game; licence plate replaced |
| PBR textures (asphalt, paving, brick, plaster, concrete, grass, sand, roof, metal, stone, wood, bark) | [Poly Haven](https://polyhaven.com) | CC0 | Normal/ARM maps downscaled to 512 px |
| Fire hydrant, trash can, bench, road barrier | [Poly Haven](https://polyhaven.com) | CC0 | Textures downscaled to 512 px |
| Vazirmatn font | [rastikerdar/vazirmatn](https://github.com/rastikerdar/vazirmatn) | SIL OFL 1.1 (`game/assets/fonts/OFL.txt`) | None |
| Godot Engine 4.4.1 | [godotengine.org](https://godotengine.org/license) | MIT | None |

## Original content made for this project
City layout, all procedural buildings, roads, vegetation, lighthouse, café interior, traffic vehicles,
shaders, story and Persian text, sound effects, ambience, music (`game/tools/gen_assets.py`), foliage
textures and app icon.

The in-game credits screen («سازندگان و مجوزها») carries the required attributions.
