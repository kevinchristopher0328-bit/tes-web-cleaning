# Wild Hunt (Roblox prototype)

An open-world animal hunting simulator prototype for Roblox. It's separate from the website code in this repo.

- `WildHunt.rbxlx`: the complete place. Open it in Roblox Studio with **File → Open from File**, then press Play. This version is tested and working.
- `WildHunt_Guide.md`: the step-by-step build guide, with the development plan and all the code.
- `src/`: the 11 Luau scripts. `.server.lua` files are Scripts, `.client.lua` files are LocalScripts, and the rest are ModuleScripts.

| Script | Location in Studio |
|---|---|
| GameConfig | ReplicatedStorage → Shared |
| Main | ServerScriptService |
| WorldBuilder, AnimalModels, AnimalSpawner, Remotes, PlayerData, BaseManager, RifleService | ServerScriptService → Server |
| RifleClient, HUD | StarterPlayer → StarterPlayerScripts |

## Next phase (planned)

Better graphics, rifles and animals:
- 3D models from CellCog (AI-generated), imported with Studio's 3D Importer, or a code-only upgrade.
- Sound effects from ElevenLabs.
- The developer's PC showed about 15 FPS in Studio, so keep assets light.
