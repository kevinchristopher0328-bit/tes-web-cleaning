"""Rebuilds WildHunt.rbxlx from the scripts in src/."""
import os
from xml.etree import ElementTree as ET

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SERVER = ["WorldBuilder", "ModelLibrary", "AnimalModels", "AnimalSpawner", "Remotes", "PlayerData", "BaseManager", "RifleService"]
count = 0

def item(kind, name, *children, source=None):
    global count
    count += 1
    ref = f"RBX{count:04d}"
    code = ""
    if source:
        text = open(os.path.join(ROOT, "src", source), encoding="utf-8").read()
        assert "]]>" not in text
        code = f'<ProtectedString name="Source"><![CDATA[{text}]]></ProtectedString>'
    return (f'<Item class="{kind}" referent="{ref}"><Properties><string name="Name">{name}</string>{code}</Properties>'
            + "".join(children) + "</Item>")

place = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
    + item("Workspace", "Workspace")
    + item("ReplicatedStorage", "ReplicatedStorage", item("Folder", "Shared", item("ModuleScript", "GameConfig", source="GameConfig.lua")))
    + item("ServerScriptService", "ServerScriptService",
        item("Script", "Main", source="Main.server.lua"),
        item("Folder", "Server", *[item("ModuleScript", n, source=n + ".lua") for n in SERVER]))
    + item("StarterPlayer", "StarterPlayer", item("StarterPlayerScripts", "StarterPlayerScripts",
        item("LocalScript", "RifleClient", source="RifleClient.client.lua"),
        item("LocalScript", "HUD", source="HUD.client.lua")))
    + "</roblox>")
root = ET.fromstring(place)
with open(os.path.join(ROOT, "WildHunt.rbxlx"), "w", encoding="utf-8", newline="\n") as f:
    f.write(place)
print("built", len(root.findall(".//ProtectedString")), "scripts")
