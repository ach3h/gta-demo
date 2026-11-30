"""Minimal LDtk 1.5.3 project writer shared by the map tools.

Layer / IntGrid / entity conventions = docs/design/01 §3 (Collision IntGrid 1..8,
Entities / RoadGraph / Props / BuildingFootprint entity layers) + GTA 6 Vice City
additions (docs/design/gta6/01 §6): IntGrid 9 SAND / 10 BOARDWALK / 11 CAUSEWAY and the
MissionGiver / RobberyTarget / CellTower / RoadblockPoint / Point / Zone / Pickup entities.
Editor colours are palette v1.1 colours (gta6/04 §1.2)."""
import json

G = 16
INTGRID = [  # value, identifier, editor colour (= radar colour, palette names per gta6/04 §1.2)
    (1, "SOLID", "#0F0E17"), (2, "WATER", "#2854A8"), (3, "BARRIER_LOW", "#CC8448"), (4, "ROAD", "#45455A"),
    (5, "SIDEWALK", "#8B8B9C"), (6, "ALLEY", "#5F5F73"), (7, "LOT", "#BDBDC8"), (8, "GRASS", "#2E6A3A"),
    (9, "SAND", "#F0C27A"), (10, "BOARDWALK", "#5C341C"), (11, "CAUSEWAY", "#5F5F73"),
]
ENTITY_LAYERS = ["Entities", "RoadGraph", "Props", "BuildingFootprint"]
# entity identifier -> (layer, default w, h, pivot, colour, [(field, type)])
ENTITY_DEFS = {
    "PlayerSpawn": ("Entities", 16, 16, (0.5, 0.5), "#F8E04A", [("angle_deg", "Float"), ("is_default", "Bool")]),
    "CarSpawn": ("Entities", 32, 16, (0.5, 0.5), "#3C8CE6", [("vehicle_id", "String"), ("angle_deg", "Float"), ("color_variant", "Int"), ("locked", "Bool"), ("mission_only", "Bool"), ("point_id", "String"), ("respawn_sec", "Int")]),
    "PoliceSpawn": ("Entities", 32, 16, (0.5, 0.5), "#E04438", [("kind", "String"), ("min_wanted", "Int")]),
    "RespawnPoint": ("Entities", 16, 16, (0.5, 0.5), "#F2F0E6", [("kind", "String")]),
    "MissionTrigger": ("Entities", 16, 16, (0.5, 0.5), "#FF5FA2", [("mission_id", "String"), ("radius", "Int"), ("requires_on_foot", "Bool"), ("point_id", "String")]),
    "MissionGiver": ("Entities", 16, 16, (0.5, 0.5), "#FF5FA2", [("giver_id", "String"), ("missions", "Array<String>"), ("marker", "String"), ("radius", "Int"), ("point_id", "String")]),
    "MissionTarget": ("Entities", 48, 48, (0.0, 0.0), "#FF9A22", [("mission_id", "String"), ("zone_id", "String")]),
    "SprayShop": ("Entities", 64, 48, (0.0, 0.0), "#FF5FA2", [("price", "Int"), ("cost", "Int"), ("shop_id", "String"), ("door_angle_deg", "Float")]),
    "RobberyTarget": ("Entities", 16, 16, (0.5, 0.5), "#F8E04A", [("type", "String"), ("target_id", "String"), ("hold_sec", "Float"), ("interior", "String"), ("landmark_id", "String")]),
    "CellTower": ("Entities", 16, 16, (0.5, 0.5), "#2FB8A8", [("tower_id", "String"), ("plant_sec", "Float"), ("landmark_id", "String")]),
    "RoadblockPoint": ("Entities", 16, 16, (0.5, 0.5), "#E04438", [("rb_id", "String"), ("angle_deg", "Float"), ("min_wanted", "Int"), ("causeway", "Bool")]),
    "Point": ("Entities", 8, 8, (0.5, 0.5), "#F2F0E6", [("point_id", "String"), ("angle_deg", "Float"), ("desc", "String")]),
    "Zone": ("Entities", 16, 16, (0.0, 0.0), "#9EEBD2", [("zone_id", "String"), ("name", "String"), ("use", "String")]),
    "Pickup": ("Entities", 12, 12, (0.5, 0.5), "#A2D266", [("kind", "String"), ("amount", "Int")]),
    "RoadWaypoint": ("RoadGraph", 8, 8, (0.5, 0.5), "#F8E04A", [("next", "Array<EntityRef>"), ("speed_limit", "Int"), ("node_id", "String"), ("causeway", "Bool")]),
    "Prop": ("Props", 16, 16, (0.5, 0.5), "#8B8B9C", [("prop_id", "String"), ("angle_deg", "Float"), ("variant", "String"), ("prop_tag", "String")]),
    "Building": ("BuildingFootprint", 48, 48, (0.0, 0.0), "#9A4E2A", [("building_id", "String"), ("angle_deg", "Float"), ("layers", "Int"), ("overhead", "Bool"), ("bake", "Bool"), ("landmark_id", "String"), ("color", "String")]),
    "AmmuNation": ("Entities", 16, 16, (0.5, 0.5), "#E8A23C", [("shop_id", "String"), ("door_angle_deg", "Float")]),
}

RESIZABLE = {"Building", "Zone", "MissionTarget", "SprayShop"}


class LdtkProject:
    def __init__(self, level_name, w, h):
        self.level_name, self.w, self.h = level_name, w, h
        self.cells = [0] * (w * h)
        self.entities = {name: [] for name in ENTITY_LAYERS}
        self._uid = 100
        self._n = 0

    def uid(self):
        self._uid += 1
        return self._uid

    def set_cell(self, x, y, v):
        self.cells[y * self.w + x] = v

    def add(self, ident, x, y, fields=None, w=None, h=None):
        """x, y = pivot position in px (Building: top-left, others: centre). Returns iid."""
        layer, dw, dh, pivot, col, fdefs = ENTITY_DEFS[ident]
        w, h = int(w or dw), int(h or dh)
        self._n += 1
        iid = f"{ident.lower()}-{self._n:04d}"
        fi = []
        for name, value in (fields or {}).items():
            typ = dict(fdefs).get(name, "String")
            if typ == "Array<EntityRef>":
                value = [{"entityIid": v, "layerIid": "layer-roadgraph", "levelIid": "level-0", "worldIid": "world-0"} for v in value]
            fi.append({"__identifier": name, "__type": typ, "__value": value, "__tile": None, "defUid": 0, "realEditorValues": []})
        self.entities[layer].append({
            "__identifier": ident, "__grid": [int(x // G), int(y // G)], "__pivot": list(pivot), "__tags": [], "__tile": None,
            "__smartColor": col, "__worldX": int(x), "__worldY": int(y), "iid": iid, "width": w, "height": h, "defUid": 0,
            "px": [int(round(x)), int(round(y))], "fieldInstances": fi,
        })
        return iid

    def to_json(self):
        coll_uid = self.uid()
        layer_uids = {n: self.uid() for n in ENTITY_LAYERS}
        ent_defs = []
        for name, (layer, w, h, pivot, col, fdefs) in ENTITY_DEFS.items():
            ent_defs.append({"identifier": name, "uid": self.uid(), "width": w, "height": h, "color": col,
                             "pivotX": pivot[0], "pivotY": pivot[1], "tags": [], "resizableX": name in RESIZABLE, "resizableY": name in RESIZABLE,
                             "fieldDefs": [{"identifier": f, "__type": t, "uid": self.uid()} for f, t in fdefs]})
        layer_defs = [{"__type": "Entities", "identifier": n, "type": "Entities", "uid": layer_uids[n], "gridSize": G,
                       "displayOpacity": 1, "intGridValues": [], "intGridValuesGroups": []} for n in ENTITY_LAYERS]
        layer_defs.append({"__type": "IntGrid", "identifier": "Collision", "type": "IntGrid", "uid": coll_uid, "gridSize": G,
                           "displayOpacity": 1, "intGridValuesGroups": [],
                           "intGridValues": [{"value": v, "identifier": i, "color": c, "tile": None, "groupUid": 0} for v, i, c in INTGRID]})
        def inst(ident, typ, uid, ents=(), csv=()):
            return {"__identifier": ident, "__type": typ, "__cWid": self.w, "__cHei": self.h, "__gridSize": G, "__opacity": 1,
                    "__pxTotalOffsetX": 0, "__pxTotalOffsetY": 0, "__tilesetDefUid": None, "__tilesetRelPath": None,
                    "iid": f"layer-{ident.lower()}", "levelId": 0, "layerDefUid": uid, "pxOffsetX": 0, "pxOffsetY": 0,
                    "visible": True, "optionalRules": [], "intGridCsv": list(csv), "autoLayerTiles": [], "seed": 0,
                    "overrideTilesetUid": None, "gridTiles": [], "entityInstances": list(ents)}
        layers = [inst(n, "Entities", layer_uids[n], self.entities[n]) for n in ENTITY_LAYERS]
        layers.append(inst("Collision", "IntGrid", coll_uid, csv=self.cells))
        W, H = self.w * G, self.h * G
        return {
            "__header__": {"fileType": "LDtk Project JSON", "app": "LDtk", "doc": "https://ldtk.io/json",
                           "schema": "https://ldtk.io/files/JSON_SCHEMA.json", "appAuthor": "Sebastien 'deepnight' Benard",
                           "appVersion": "1.5.3", "url": "https://ldtk.io"},
            "iid": "gta-demo-" + self.level_name.lower(), "jsonVersion": "1.5.3", "appBuildId": 0, "nextUid": self._uid + 10,
            "identifierStyle": "Capitalize", "worldLayout": "Free", "worldGridWidth": W, "worldGridHeight": H,
            "defaultLevelWidth": W, "defaultLevelHeight": H, "defaultPivotX": 0, "defaultPivotY": 0, "defaultGridSize": G,
            "defaultEntityWidth": 16, "defaultEntityHeight": 16, "bgColor": "#40465B", "defaultLevelBgColor": "#141018",
            "minifyJson": False, "externalLevels": False, "exportTiled": False, "simplifiedExport": False, "imageExportMode": "None",
            "exportLevelBg": True, "pngFilePattern": None, "backupOnSave": False, "backupLimit": 10, "backupRelPath": None,
            "levelNamePattern": "Level_%idx", "tutorialDesc": None, "customCommands": [], "flags": [], "toc": [], "worlds": [],
            "dummyWorldIid": "world-0",
            "defs": {"layers": layer_defs, "entities": ent_defs, "tilesets": [], "enums": [], "externalEnums": [], "levelFields": []},
            "levels": [{"identifier": self.level_name, "iid": "level-0", "uid": 0, "worldX": 0, "worldY": 0, "worldDepth": 0,
                        "pxWid": W, "pxHei": H, "__bgColor": "#141018", "bgColor": None, "useAutoIdentifier": False,
                        "bgRelPath": None, "bgPos": None, "bgPivotX": 0.5, "bgPivotY": 0.5, "__smartColor": "#ADADB5",
                        "__bgPos": None, "externalRelPath": None, "fieldInstances": [], "__neighbours": [], "layerInstances": layers}],
        }

    def write(self, path):
        with open(path, "w") as f:
            json.dump(self.to_json(), f, indent=1)
