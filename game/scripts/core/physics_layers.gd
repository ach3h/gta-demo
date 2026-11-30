class_name PhysicsLayers
extends RefCounted
## Shared collision layer bit values (see project.godot [layer_names]).

const WORLD := 1        # layer 1: SOLID cells, buildings (blocks police line of sight)
const VEHICLE := 2      # layer 2: all cars
const PLAYER := 4       # layer 3: player on foot (+ AI partner on foot)
const PEDESTRIAN := 8   # layer 4: pedestrians / hostile NPCs on foot (only detected by vehicle hit areas)
const LOW_OBSTACLE := 16  # layer 5: WATER / BARRIER_LOW cells and props (do not block sight)
## layer 6: blocks vehicles only (BOARDWALK, gta6/04 §3.1 D4): walkers pass, cars bounce.
const VEHICLE_BLOCK := 32

const STATIC_ALL := WORLD | LOW_OBSTACLE
## Static geometry a car collides with.
const VEHICLE_STATIC := WORLD | LOW_OBSTACLE | VEHICLE_BLOCK
