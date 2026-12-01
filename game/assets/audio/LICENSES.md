# Audio licences

All sound effects in `assets/audio/sfx/` are **procedurally synthesised by `tools/gen_sfx.py`**
(square / triangle / sine oscillators + seeded sample-and-hold noise, 22.05 kHz mono 16-bit WAV).
No third-party samples, recordings or GTA-series audio are used. They are original works of this
project and may be used commercially without attribution (equivalent to CC0 for this repo).

| File | Use | Source |
|---|---|---|
| pistol / smg / shotgun | player + AI gunfire | gen_sfx.py (original) |
| punch / swing | melee hit / miss | gen_sfx.py (original) |
| explosion | grenade / vehicle explosion | gen_sfx.py (original) |
| crash_light / crash_heavy / glass | vehicle impacts, first SCRATCHED+ hit | gen_sfx.py (original) |
| siren_loop | police pursuit loop | gen_sfx.py (original) |
| horn | player horn (siren key in civilian car) / traffic honk | gen_sfx.py (original) |
| engine_start / engine_loop / drift_loop | ignition, speed-pitched engine, tyre squeal | gen_sfx.py (original) |
| pickup / cash | pickups, cash, purchases | gen_sfx.py (original) |
| ui_confirm / ui_cancel | menus, shop refusals | gen_sfx.py (original) |
| mission_passed / mission_failed / wasted / busted | result jingles | gen_sfx.py (original) |
| wanted_up / hurt / heartbeat | wanted level up, player hit, HP < 30 | gen_sfx.py (original) |

Regenerate: `python3 tools/gen_sfx.py` (deterministic).
