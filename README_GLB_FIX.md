# Perbaikan model ikan Monsters (GLB)

**Masalah:** mesh di `FishAssets/*.model.json` bertipe `rbxtemp://` (hanya hidup di editor), jadi di game
`MonsterModels` jatuh ke ikan "bola lonjong".

**Perbaikan:** geometri asli tiap `.glb` ditanam ke `src/ReplicatedStorage/FishMeshData/Fish_*.luau`
(dibuat `tools/glb_to_luau.py`). `FishMeshBuilder` merakitnya jadi MeshPart lewat EditableMesh
(tanpa upload aset). `MonsterModels.spawn` memilih: aset valid -> rekonstruksi GLB -> bola lonjong.

Jika GLB diubah: `python3 tools/glb_to_luau.py` (butuh numpy + Pillow).

Pengaturan di `FishMeshBuilder.Config`:
- `ServerUseEditableMesh` harus tetap `false`: MeshPart EditableMesh buatan server tidak ter-replikasi (tampil kotak kotak-kotak). Server membuat rakitan Part, lalu `LocalScript_fishMeshUpgrade` di klien menempelkan mesh asli.
- `FlipWinding = true` bila ikan tampak berlubang/terbalik.
- `UseEditableMesh = false` memaksa rakitan Part.
Output menampilkan `[FishMeshBuilder] Fish_X siap: ...` yang menyebut mode yang dipakai.
