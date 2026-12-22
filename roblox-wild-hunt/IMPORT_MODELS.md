# Adding the 3D models (about 5 minutes)

You need two files: `WildHunt.rbxlx` (the game) and `WildHunt_Models.glb` (the models).

1. Open Roblox Studio and make sure you're logged in.
2. **File → Open from File**, then pick `WildHunt.rbxlx`.
3. On the **Home** tab, click **Import 3D** (some versions call it **3D Importer** or just **Import**). Pick `WildHunt_Models.glb`.
4. A preview window opens. Leave the settings as they are, but check that **Insert in Workspace** is ticked. Click **Import** and wait for it to finish.
5. The rifles and animals appear in the world. Don't rename them, move them separately or delete them. The game hides them when you press Play.
6. **File → Save to File** so you don't have to import again.
7. Open the **Output** window (**View → Output** or **Window → Output**) and press **Play**.

**How to tell it worked:** Output has a line starting with `[ModelLibrary]`. It lists any models that are still missing. Those use the old blocky look, and the game still works.

## Adjusting things

In `ReplicatedStorage → Shared → GameConfig`:

- Animal or rifle too big or small: change its `ModelLength`.
- Rifle sits wrong in the hand: change its `Grip`.

## When new models arrive

Delete the old imported model from the Workspace first, then import the new `WildHunt_Models.glb`.

## For developers

- `python tools/pack_models.py` rebuilds `models/WildHunt_Models.glb` from `models/source/`.
- `python tools/build_place.py` rebuilds `WildHunt.rbxlx` from `src/`. The rebuilt file has no imported models in it.
