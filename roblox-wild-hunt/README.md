# Wild Hunt (Roblox prototype)

An open-world animal hunting simulator prototype for Roblox. It's separate from the website code in this repo.

- `WildHunt.rbxlx`: the complete place. Open it in Roblox Studio with **File → Open from File**, then press Play. The core loop was tested in Studio before 3D model support was added; the 3D model version hasn't been tested in Studio yet.
- `IMPORT_MODELS.md`: how to add the 3D models.
- `models/WildHunt_Models.glb`: the 3D models. Rabbit, Deer, Boar and Bear are still missing, and rifles 2-5 are recoloured copies of Rifle1.
- `WildHunt_Guide.md`: the original build guide. Its code is the first version, so use `src/` for the current code.
- `src/`: the 12 Luau scripts. `.server.lua` files are Scripts, `.client.lua` files are LocalScripts, and the rest are ModuleScripts.

| Script | Location in Studio |
|---|---|
| GameConfig | ReplicatedStorage → Shared |
| Main | ServerScriptService |
| WorldBuilder, ModelLibrary, AnimalModels, AnimalSpawner, Remotes, PlayerData, BaseManager, RifleService | ServerScriptService → Server |
| RifleClient, HUD | StarterPlayer → StarterPlayerScripts |

## Next phase (planned)

Better graphics, rifles and animals:
- The remaining 3D models from CellCog (about 85 credits per model).
- Sound effects from ElevenLabs.
- The developer's PC showed about 15 FPS in Studio, so keep assets light.
