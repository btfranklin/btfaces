# BTFaces

![BTFaces — A bearded man and an ivory robot face each other](.github/social%20preview/btfaces_social_preview.jpg)

[![Godot checks](https://github.com/btfranklin/btfaces/actions/workflows/gdscript-package.yml/badge.svg)](https://github.com/btfranklin/btfaces/actions/workflows/gdscript-package.yml)
[![MIT license](https://img.shields.io/badge/license-MIT-80dfc6)](LICENSE)

BTFaces generates human portraits, skulls and robot heads in **Godot 4.7 or
later**. Give it a [Seedpath](https://github.com/btfranklin/seedpath) identity
and choose a [head type](addons/btfaces/README.md#head-types). All three use
the same eye position and facing convention. Each has its own generator.

For human heads, adjust adult age, asymmetry, skin tone and 15 anatomical
controls. Shape the profile and outline with nine independent contours. Use `generate_portrait` to add brows, lashes, scalp hair and facial hair.
The neutral human head has 24,591 vertices and 48,836 triangles. The runtime
uses GDScript and Godot shaders for eyes and skin.

Call `head.set_pose("smile")` on a portrait to try an expression.
Start idle movement with `head.play()`. The [pose controls](docs/controls.md#pose)
also work in the workshop. Call `head.set_auto_detail(camera)` for a
zoomable view or [prepare a cast](addons/btfaces/README.md#detail-and-loading)
while a scene loads.

Compare [life histories](docs/controls.md#life-history) for one person at
the same age, with different exposure, nutrition and recovery.

## Try the workshop

```sh
git clone https://github.com/btfranklin/btfaces.git
cd btfaces
python3 tools/setup.py
godot --headless --import
godot
```

You can also open `project.godot` in the editor after installing Seedpath and
press F5. Use the menu beside **Identity** to switch between Human, Skull and
Robot. **Reference gallery** shows all 25 identities for the selected type.
Choose a head to inspect it. Drag to orbit, scroll to zoom and click a slider's numeric value to
restore the generated feature. Click **Copy example** to take the current
identity and edits into a game. For humans, **Export OBJ** saves geometry and license notices.

Choose **Aging** to compare two ages, adjust [facial volume](docs/controls.md#facial-volume)
in clay and switch to **Shaded** to inspect [creases](docs/controls.md#creases) during a smile.
Use **Grooming** to [try 41 hairstyles](docs/controls.md#hair-studio),
compare the same person with a different cut and inspect their fitted glasses and earrings.

![The workshop showing port/08 and its anatomical controls](docs/images/workshop.jpg)

### Skulls

Compare the vault, cheekbones, eye sockets and lower jaw. Each skull has
two dental arches with 32 individually shaped teeth. Use **Jaw opening**
to move the mandible and lower teeth together.

![The workshop gallery with 25 generated skulls](docs/images/skulls.jpg)

### Robot heads

Choose **Robot** and open **Optics**. Try a central lens, a sensor
cluster, a scanner band, binoculars or a glass dome. Hammerhead,
Gyroscope, Periscope, Resonator and Sentinel build the head around a
rangefinder, gimbals, camera stalks, acoustic horns or instrument decks.

Choose **Generated** to mix all ten layouts. Pick one layout to apply it
to the whole gallery or [render all ten comparison sheets](docs/comparisons.md#robot-heads).
**Clay** and **Wireframe** reveal the assembly under the glass dome.

On either a skull or a robot, press **Play** or drag the time slider
to inspect a six-second loop. **Reset motion** returns to rest. Use the
[motion API](spec/API.md#head-motion) to control a head directly in a game.

![The workshop gallery with 25 generated robot heads](docs/images/robots.jpg)

## Add a head to a game

1. Install [Seedpath for Godot](https://github.com/btfranklin/seedpath/releases) 0.1.0
   or later. Keep an existing compatible installation.
2. Copy `addons/btfaces` into the same project's `addons` folder. You can also
   extract the BTFaces add-on ZIP from a successful
   [package run](https://github.com/btfranklin/btfaces/actions/workflows/gdscript-package.yml)
   into your project root. Unpack the Actions download first to find the inner ZIP.
3. Open the project in Godot to register the classes. No autoload or plugin
   activation is required. Attach this script to a Node3D in a lit scene.

```gdscript
extends Node3D

func _ready() -> void:
    var faces := BTFaces.new()
    var person := Seedpath.create(2857927792).child("person", "captain")
    var head := faces.generate_robot(person)
    if head:
        add_child(head)
        head.play()
```

The origin is halfway between the eyes. A camera at (0, 0, -0.6) looking at
the origin sees the front. For an edited human head, pass a controls object.

```gdscript
var controls := BTFaces.Controls.new()
controls.age_years = 54
controls.asymmetry = 0.65
controls.skin_tone = 0.42
controls.jaw = 1.2
controls.nose_tip = -0.4
var mesh := faces.generate_mesh(person, controls)
```

## How it works

The [skull and robot generators](spec/BEHAVIOR.md#articulated-heads) construct their own meshes.
The human generator starts with the MIT-licensed ICT Face Model Light. A mathematical
decomposition separates 15 measured changes from 20 smaller variations. A
broad change such as face width influences the narrower choices that follow.
Changing lip height preserves the earlier jaw measurement. Independent
Seedpath channels keep unrelated random choices from changing the person.

The reference gallery uses world seed `2857927792` and IDs `port/00` through
`port/24`. Click any portrait to inspect it.

![All 25 reference identities in the gallery](docs/images/gallery.jpg)

Read the [documentation index](docs/README.md), [public API](spec/API.md)
and [control guide](docs/controls.md). See [how heads are built](docs/architecture.md)
and [how to attach one to BTHumanoids](docs/architecture.md#using-bthumanoids).
The [add-on guide](addons/btfaces/README.md)
travels with the distribution.

## License

BTFaces is [MIT licensed](LICENSE) by B.T. Franklin. Preserve the
[USC ICT license](addons/btfaces/ICT-LICENSE.txt) and
[contributor credits](addons/btfaces/ICT-CREDITS.txt) with the model and its
derivatives. See [model provenance](docs/model.md) for source and modifications.
