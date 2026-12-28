# Godot Asset Store preparation

This is proposed listing copy for a future submission. Check availability
and the current Store form when a release has been approved.

| Field | Draft value |
| --- | --- |
| Publisher | B.T. Franklin |
| Name | BTFaces |
| Slug | btfaces |
| Category | 3D tools |
| License | MIT |
| Godot | 4.7 or later |
| Dependency | Seedpath for Godot 0.1.0 or later, installed separately |
| Repository | [btfranklin/btfaces](https://github.com/btfranklin/btfaces) |

## Description

Generate human portraits, skulls and robot heads from a seed. Choose a
robot optical layout or let the seed decide. Adjust 15 anatomical
controls, age, asymmetry and skin tone. Reuse the mesh across scenes.
Each neutral human head contains 24,591 vertices. The library runs in GDScript and uses
Godot materials. The project on GitHub includes a Face Workshop with 25
reference identities, a code example generator and human OBJ export.

## Installation text

Install Seedpath first. When both listings are available, install Seedpath
and then BTFaces from the Godot Asset Store into your project. Keep both
folders directly under `res://addons`. Alternatively, extract the two
official Godot release ZIPs into the project root. Reopen the editor for
class registration. Follow the [quick start](../addons/btfaces/README.md).
No plugin activation is required.

## Submission checklist

- Use the [verified release ZIP](quality.md) and confirm the separate
  Seedpath dependency is visible before installation.
- Supply the [banner](../.github/social%20preview/btfaces_social_preview.jpg),
  [workshop](images/workshop.jpg), [gallery](images/gallery.jpg) and
  [wireframe](images/wire.jpg). These are Godot renders.
- Disclose AI assistance with development, tests and documentation. The
  geometry is derived from the MIT-licensed ICT Face Model Light. The runtime
  uses numerical deformation and deterministic sampling. Include original
  credits and review the Store's current disclosure requirements.
- Confirm publisher, slug, support URL, exact release tag, license and
  installation paths. Obtain approval before submitting.
