#!/usr/bin/env python3
"""Writes res://data/missions/*.json (GTA 6 ground mission chain, gta6/03 spec)."""
import json, os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "missions") + os.sep
os.makedirs(D, exist_ok=True)
STD_FAIL = ["wasted", "busted"]

def m1(vc):
    m = {
        "id": "gta6_m1_vc" if vc else "gta6_m1",
        "title": "扣押场夺车",
        "source": "GTA VI #6 Unwanted Attention（调研 03 §3 M1）",
        "milestone": "G2" if vc else "G1",
        "maps": ["vice_city"] if vc else ["harbor_west"],
        "giver": "impound" if vc else "brian",
        "giver_name": "Cal",
        "protagonist": "jason",
        "partner": {"npc_id": "npc_cal", "role": "TextOnly"},
        "briefing": {"speaker": "Cal", "portrait": "jason", "text": "Cal：Brian 的红色肌肉车被扣在警局停车场，咱去捞出来。"},
        "trigger": ({"point_id": "TRIG_IMPOUND"} if vc else {"tile": [24, 60]}) | {"radius_px": 24, "requires_on_foot": True, "requires_wanted_clear": True},
        "setup": [
            ({"action": "spawn_vehicle", "point_id": "CAR_IMPOUND_TARGET"} if vc else {"action": "spawn_vehicle", "tile": [28, 28], "angle_deg": 180})
            | {"vehicle_id": "muscle", "color_variant": 0, "tag": "mission_car"}
        ],
        "steps": [
            {"id": "s1", "type": "enter_vehicle", "vehicle_tag": "mission_car", "text": "潜进扣押场，偷走那辆红色肌肉车",
             "complete_text": "警报响了！去快喷车坊把车喷掉！",
             "on_complete": [
                 {"action": "set_min_wanted", "stars": 2},
                 {"action": "activate_parked_police", **({"zone_id": "ZN_POLICE_LOT"} if vc else {"rect": [12, 22, 33, 29]})},
                 {"action": "force_police_spawn", "count": 1, "distance": 400},
                 {"action": "start_timer", "seconds": 120}]},
            {"id": "s2", "type": "spray_vehicle", "vehicle_tag": "mission_car", "cost_override": 0, "text": "把车开进快喷车坊（甩开视线才能喷）",
             "complete_text": "车换了个颜色，条子认不出了。",
             "on_complete": [{"action": "set_flag", "key": "flag_sprayed", "value": True}]},
            {"id": "s3", "type": "reach_zone", "target": ({"zone_id": "ZN_STORAGE_D"} if vc else {"rect": [50, 13, 52, 15]}),
             "require_vehicle_tag": "mission_car", "require_wanted_clear": True, "require_flags": ["flag_sprayed"], "flags_hint": "先去喷漆！",
             "stop_speed": 20, "text": "把车交到 Brian 的车库", "complete_text": "Cal：Brian 会满意的……大概。"}
        ],
        "fail_conditions": STD_FAIL + ["timer_zero", "vehicle_destroyed:mission_car", "vehicle_abandoned:mission_car:15"],
        "reward": {"base": 1000, "per_second_left": 5, "vehicle_hp_bonus_max": 300},
        "success_text": "Brian：车不错。钱拿去。",
        "replay_cooldown_sec": 60, "fail_retry_cooldown_sec": 10
    }
    return m

M5 = {
    "id": "gta6_m5", "title": "集装箱里的车", "source": "GTA VI #38 Meet the Heders（后半）",
    "milestone": "G2", "maps": ["vice_city"], "giver": "brian", "giver_name": "Raul",
    "protagonist": "jason", "partner": {"npc_id": "lucia", "role": "Gunner"},
    "briefing": {"speaker": "Raul", "portrait": "jason", "text": "Raul：港口有个 Scoop 集装箱，里面的车归你们了。开过去，撬开，送到 Big House Storage。"},
    "trigger": {"point_id": "TRIG_ROOFBAR", "radius_px": 24, "requires_on_foot": True, "requires_wanted_clear": True},
    "setup": [{"action": "story_card", "card_id": "card_ch3_open"},
              {"action": "spawn_vehicle", "point_id": "CAR_ROOFBAR_VAN", "tag": "van"}],
    "steps": [
        {"id": "s1", "type": "reach_zone", "target": {"zone_id": "ZN_PORT_APRON"}, "require_vehicle_tag": "any_vehicle",
         "text": "开车去港口码头", "complete_text": "找带 Scoop 标志的集装箱"},
        {"id": "s2", "type": "interact_hold", "hold_sec": 2.0, "radius_px": 16, "count": 1, "hide_nav": True,
         "hold_label": "撬开集装箱", "text": "找到带 Scoop 标志的集装箱并撬开",
         "targets": [{"id": "C4", "tile": [42, 68], "car_tile": [43, 68], "car_angle": 0},
                     {"id": "C6", "tile": [30, 69], "car_tile": [31, 69], "car_angle": 0},
                     {"id": "C7", "tile": [23, 70], "car_tile": [22, 70], "car_angle": 180}],
         "pick_random": 1, "rest_are_decoys": True, "decoy_text": "空的",
         "decoys": [{"id": "C1", "tile": [36, 67], "text": "不是 Scoop 的箱子"},
                    {"id": "C2", "tile": [42, 67], "text": "不是 Scoop 的箱子"},
                    {"id": "C3", "tile": [36, 68], "text": "不是 Scoop 的箱子"},
                    {"id": "C5", "tile": [24, 69], "text": "不是 Scoop 的箱子"},
                    {"id": "C8", "tile": [30, 70], "text": "不是 Scoop 的箱子"}],
         "on_each": [{"action": "spawn_vehicle", "at_last_hold": True, "vehicle_id": "muscle", "color_variant": 4, "tag": "mission_car"}],
         "complete_text": "箱子里真有辆车！"},
        {"id": "s3", "type": "enter_vehicle", "vehicle_tag": "mission_car", "text": "开走箱子里的车",
         "complete_text": "港口保安报警了！",
         "on_complete": [{"action": "set_min_wanted", "stars": 2},
                         {"action": "force_police_spawn", "count": 2, "distance": 400},
                         {"action": "start_timer", "seconds": 150}]},
        {"id": "s4", "type": "reach_zone", "target": {"zone_id": "ZN_STORAGE_D"}, "require_vehicle_tag": "mission_car",
         "require_wanted_clear": True, "stop_speed": 20, "text": "甩掉警察，把车送到 Big House Storage",
         "complete_text": "Lucia：……后备箱里那是颗人头吗？"}
    ],
    "fail_conditions": STD_FAIL + ["timer_zero", "vehicle_destroyed:mission_car", "vehicle_abandoned:mission_car:15"],
    "reward": {"base": 1200, "per_second_left": 5, "vehicle_hp_bonus_max": 300},
    "success_text": "Raul：考试通过。", "story_cards_after": ["card_38_44"],
    "replay_cooldown_sec": 60, "fail_retry_cooldown_sec": 10
}

M4 = {
    "id": "gta6_m4", "title": "拆车厂偷车", "source": "GTA VI #45 Car Service",
    "milestone": "G2", "maps": ["vice_city"], "requires": ["gta6_m5"], "giver": "randy", "giver_name": "Randy",
    "protagonist": "lucia", "partner": {},
    "briefing": {"speaker": "Randy", "portrait": "lucia", "text": "Randy：Salton 拆车厂里有辆黑色豪车，弄来。院子里有人看着，小心点。"},
    "trigger": {"point_id": "TRIG_AUTOWORLD", "radius_px": 24, "requires_on_foot": True, "requires_wanted_clear": True},
    "setup": [{"action": "spawn_vehicle", "point_id": "CAR_CHOP_TARGET", "tag": "mission_car"},
              {"action": "spawn_hostiles", "tiles": [[16, 40], [19, 40], [15, 43], [19, 43]], "faction": "gang_salton",
               "weapon": "pistol", "hp": 60, "vision_deg": 90, "vision_range": 160}],
    "steps": [
        {"id": "s1", "type": "reach_zone", "target": {"zone_id": "ZN_CHOP_YARD"}, "text": "Randy：Salton 拆车厂里有辆黑色豪车，弄来",
         "on_complete": [{"action": "notify", "text": "打手在巡逻……别被看见", "seconds": 2.0}]},
        {"id": "s2", "type": "enter_vehicle", "vehicle_tag": "mission_car", "text": "偷走那辆黑色豪车",
         "complete_text": "Salton 的人追来了！",
         "on_complete": [{"action": "spawn_chase", "count": 1, "count_if_flag": {"flag": "gang_alerted", "count": 2},
                          "from": [[17, 48], [16, 35]], "vehicle_id": "compact", "faction": "gang_salton",
                          "shooter_weapon": "pistol", "max_speed": 190, "color_variant": 4},
                         {"action": "start_timer", "seconds": 180}]},
        {"id": "s3", "type": "lose_gang", "text": "甩掉帮派的追车", "complete_text": "甩掉了！"},
        {"id": "s4", "type": "reach_zone", "target": {"zone_id": "ZN_AUTOWORLD_D"}, "require_vehicle_tag": "mission_car",
         "require_wanted_clear": True, "require_no_gang": True, "stop_speed": 20, "text": "把车开进 Randy 的车行",
         "complete_text": "Randy：车况不错，钱照付。",
         "on_complete": [{"action": "secure_vehicle", "tag": "mission_car", "seconds": 4.0}]}
    ],
    "fail_conditions": STD_FAIL + ["timer_zero", "vehicle_destroyed:mission_car", "vehicle_abandoned:mission_car:15"],
    "reward": {"base": 1500, "per_second_left": 5, "vehicle_hp_bonus_max": 500},
    "success_text": "Randy：车况不错，钱照付。", "story_cards_after": ["card_46_47"],
    "replay_cooldown_sec": 60, "fail_retry_cooldown_sec": 10
}

M7 = {
    "id": "gta6_m7", "title": "诱饵车", "source": "GTA VI #48 First Impressions",
    "milestone": "G3", "maps": ["vice_city"], "requires": ["gta6_m4"], "giver": "waxman", "giver_name": "Raul",
    "protagonist": "lucia", "partner": {"npc_id": "jason", "role": "Gunner"},
    "briefing": {"speaker": "Raul", "portrait": "lucia", "text": "Raul：开车到 Waxman 停车场接我。我手上有点“热”的东西。"},
    "trigger": {"point_id": "TRIG_WAXMAN", "radius_px": 40, "requires_on_foot": False, "requires_wanted_clear": True},
    "setup": [{"action": "spawn_vehicle", "point_id": "CAR_RIALTO_VAN", "tag": "van"}],
    "steps": [
        {"id": "s1", "type": "reach_zone", "target": {"zone_id": "ZN_WAXMAN"}, "require_vehicle_tag": "any_vehicle",
         "require_wanted_clear": True, "stop_speed": 20, "text": "开车到 Waxman 停车场接人",
         "complete_text": "Raul 冲上车——条子来了！",
         "on_complete": [{"action": "tag_player_vehicle", "tag": "getaway"},
                         {"action": "spawn_npc", "npc_id": "raul", "faction": "crew", "role": "Gunner", "weapon": "pistol", "board": True, "tag": "raul"},
                         {"action": "partner_board", "tags": ["partner"]},
                         {"action": "set_min_wanted", "stars": 2},
                         {"action": "force_police_spawn", "count": 2, "points": [[42, 21], [56, 21]]},
                         {"action": "start_timer", "seconds": 120}]},
        {"id": "s2", "type": "reach_zone", "target": {"zone_id": "ZN_RIALTO"}, "require_vehicle_tag": "any_vehicle",
         "text": "甩开尾巴，开到 Rialto 停车场换车"},
        {"id": "s3", "type": "swap_vehicle", "vehicle_tag": "van", "text": "趁没人看见，换上那辆面包车",
         "seen_text": "被看见了，先甩开！", "complete_text": "换车成功，条子跟丢了。",
         "on_complete": [{"action": "stop_timer"}, {"action": "partner_board", "tags": ["raul", "partner"]}]},
        {"id": "s4", "type": "reach_zone", "target": {"zone_id": "ZN_RAUL_YARD"}, "require_vehicle_tag": "van",
         "require_wanted_clear": True, "stop_speed": 20, "text": "把 Raul 送回 Stockyard"}
    ],
    "fail_conditions": STD_FAIL + ["timer_zero", "vehicle_destroyed:van", "vehicle_abandoned:van:15"],
    "reward": {"base": 3000},
    "success_text": "Raul：真正的活儿在别处——你们只是诱饵。",
    "replay_cooldown_sec": 60, "fail_retry_cooldown_sec": 10
}

RB4 = ["RB_CW1_W", "RB_CW1_E", "RB_CW2_W", "RB_CW2_E"]

M3 = {
    "id": "gta6_m3", "max_wanted": 3, "title": "三连 Fleeca", "source": "GTA VI #51 Credit Check",
    "milestone": "G2", "maps": ["vice_city"], "requires": ["gta6_m7"], "giver": "raul", "giver_name": "Raul",
    "protagonist": "jason", "partner": {"npc_id": "lucia", "role": "Follow"},
    "briefing": {"speaker": "Raul", "portrait": "jason", "text": "Raul：三家 Fleeca，一家都不能漏。车停门口，进去，出来，走人。"},
    "trigger": {"point_id": "TRIG_RAUL", "radius_px": 24, "requires_on_foot": True, "requires_wanted_clear": True},
    "setup": [{"action": "spawn_vehicle", "point_id": "CAR_RAUL_COMPACT", "tag": "mission_car"}],
    "steps": [
        {"id": "s1", "type": "leave_zone", "target": {"zone_id": "ZN_RAUL_YARD"}, "vehicle_tag": "mission_car",
         "text": "坐进低调车，驶出院子", "on_complete": [{"action": "start_timer", "seconds": 240}]},
        {"id": "s2", "type": "robbery", "target_type": "fleeca", "count": 3, "hold_sec": 4.0, "radius_px": 16,
         "cash_each": 1500, "star_floors": [1, 2, 3], "car_within_px": 64, "vehicle_tag": "mission_car",
         "text": "抢劫 Fleeca（{count}/3）",
         "on_count": {"3": [{"action": "activate_roadblocks", "ids": RB4},
                            {"action": "notify", "text": "堤道被封了！冲卡或者先去快喷", "seconds": 3.0}]},
         "complete_text": "三家到手！"},
        {"id": "s3", "type": "reach_zone", "target": {"point_id": "LM_SAFEHOUSE_ENTRY", "size_tiles": 3},
         "require_wanted_clear": True, "text": "甩掉警察，回公寓",
         "on_complete": [{"action": "release_roadblocks"}]}
    ],
    "fail_conditions": STD_FAIL + ["timer_zero"],
    "reward": {"base": 1500, "per_second_left": 5, "cash_bag": True},
    "success_text": "Andrea：干净利落。下次玩大的。", "story_cards_after": ["card_52_59"],
    "replay_cooldown_sec": 60, "fail_retry_cooldown_sec": 10
}

M8 = {
    "id": "gta6_m8", "max_wanted": 3, "title": "公寓突袭", "source": "GTA VI #60 Bricked Up",
    "milestone": "G3", "maps": ["vice_city"], "requires": ["gta6_m3"], "giver": "boobie", "giver_name": "Boobie",
    "protagonist": "jason", "partner": {"npc_id": "lucia", "role": "Idle"},
    "briefing": {"speaker": "Boobie", "portrait": "jason", "text": "Boobie：去 Venture 公寓把货取回来。Lucia 在停车场等你。"},
    "trigger": {"point_id": "TRIG_JOH", "radius_px": 24, "requires_on_foot": True, "requires_wanted_clear": True},
    "setup": [{"action": "place_partner", "point_id": "NPC_LUCIA_M8"}],
    "steps": [
        {"id": "s1", "type": "interact_hold", "target": {"point_id": "VENTURE_DOOR"}, "radius_px": 20, "hold_sec": 1.0,
         "hold_label": "进门取货", "text": "Boobie：去 Venture 公寓把货取回来",
         "complete_text": "货到手——门被撞开了！Méndez 的人！",
         "on_complete": [{"action": "give_armor", "amount": 50, "if_hp_below": 50},
                         {"action": "set_busted_enabled", "value": False},
                         {"action": "set_police_faction", "faction": "vcpd_corrupt"},
                         {"action": "spawn_surround", "points": ["M8_COP_1", "M8_COP_2", "M8_COP_3", "M8_COP_4"],
                          "faction": "vcpd_corrupt", "foot_per_car": 1, "foot_weapon": "cop_pistol"},
                         {"action": "lock_wanted", "stars": 3, "seconds": 20},
                         {"action": "spray_shop_refuse", "shop_id": "LM_SPRAY_W", "text": "Méndez 的人刚来过，今天不接！"}]},
        {"id": "s2", "type": "reach_npc", "npc_tag": "partner", "radius_px": 24, "text": "冲出包围，找到 Lucia！",
         "complete_text": "Lucia：走！",
         "on_complete": [{"action": "set_partner_mode", "mode": "Gunner", "weapon": "smg"}]},
        {"id": "s3", "type": "lose_wanted", "timeout": 180, "timeout_text": "被 Méndez 堵死了", "text": "抢辆车，甩掉 Méndez 的人"},
        {"id": "s4", "type": "reach_zone", "target": {"point_id": "LM_JOH_ENTRY", "size_tiles": 3}, "require_wanted_clear": True,
         "text": "回 Jack of Hearts 交货"}
    ],
    "fail_conditions": ["wasted"],
    "reward": {"base": 4000},
    "on_success": [{"action": "set_busted_enabled", "value": True}],
    "success_text": "Dre'Quan：你们俩还活着就好。",
    "replay_cooldown_sec": 60, "fail_retry_cooldown_sec": 10
}

TOWERS = [{"id": "W", "tile": [11, 41]}, {"id": "S", "tile": [41, 66]}, {"id": "E", "tile": [74, 28]}]
M6 = {
    "id": "gta6_m6", "title": "三座基站", "source": "GTA VI #61 Hidden Charges",
    "milestone": "G3", "maps": ["vice_city"], "requires": ["gta6_m8"], "giver": "raul", "giver_name": "Karim",
    "protagonist": "lucia", "partner": {"npc_id": "jason", "role": "Gunner"},
    "briefing": {"speaker": "Karim", "portrait": "lucia", "text": "Karim：三座基站，炸药装好，劫案时就能拖住警察。每少一座，警察就早到一分钟。"},
    "trigger": {"point_id": "TRIG_RAUL", "radius_px": 24, "requires_on_foot": True, "requires_wanted_clear": True},
    "setup": [{"action": "spawn_vehicle", "point_id": "CAR_RAUL_VAN", "tag": "van"}],
    "steps": [
        {"id": "s1", "type": "enter_vehicle", "vehicle_tag": "van", "text": "坐进 Karim 的 van",
         "on_complete": [{"action": "start_timer", "seconds": 180}, {"action": "partner_board", "tags": ["partner"]}]},
        {"id": "s2", "type": "interact_hold", "targets": TOWERS, "count": 3, "hold_sec": 3.0, "radius_px": 24,
         "seen_crime": "plant_seen", "timeout_completes": True, "hold_label": "安放炸药",
         "text": "安放炸药（{count}/3）", "each_text": "Karim：{count} 座装好了。",
         "on_each": [{"action": "add_flag_count", "key": "towers", "value": 1}],
         "on_complete": [{"action": "stop_timer"}, {"action": "set_var_max", "key": "heist_towers", "from_flag": "towers", "value": 0}],
         "complete_text": "炸药就位。"},
        {"id": "s3", "type": "reach_zone", "target": {"zone_id": "ZN_RAUL_YARD"}, "require_vehicle_tag": "van",
         "require_wanted_clear": True, "text": "把 van 开回规划室",
         "on_start": [{"action": "fail_if_var_below", "key": "heist_towers", "value": 1, "text": "一座基站都没装上"}]}
    ],
    "fail_conditions": STD_FAIL + ["vehicle_destroyed:van"],
    "reward": {"per_var": {"key": "heist_towers", "mult": 1000, "max": 3, "max_bonus": 500}},
    "success_text": "Raul：{towers} 座。够用了。",
    "replay_cooldown_sec": 30, "fail_retry_cooldown_sec": 10
}

M10 = {
    "id": "gta6_m10", "max_wanted": 3, "title": "卡特尔银行大劫案", "source": "GTA VI #62 The Cartel Heist",
    "milestone": "G3", "maps": ["vice_city"], "requires": ["gta6_m6"], "requires_var": {"heist_towers": 1},
    "locked_text": "先装好基站", "giver": "raul", "giver_name": "Raul",
    "protagonist": "jason", "partner": {"npc_id": "lucia", "role": "Gunner"},
    "briefing": {"speaker": "Raul", "portrait": "jason", "text": "Raul：Sinfrontera 国民银行。Nicole 搞定安保，Felipe 开车。基站 {towers} 座——警察会慢 {towers} 分钟。"},
    "trigger": {"point_id": "TRIG_RAUL", "radius_px": 24, "requires_on_foot": True, "requires_wanted_clear": True},
    "setup": [{"action": "spawn_vehicle", "point_id": "CAR_RAUL_VAN", "tag": "van"},
              {"action": "spawn_vehicle", "point_id": "CAR_BANK_ESCAPE", "tag": "escape"}],
    "steps": [
        {"id": "s1", "type": "enter_vehicle", "vehicle_tag": "van", "text": "Karim：基站已起爆——{towers} 座，警察会慢 {towers} 分钟",
         "on_complete": [{"action": "story_card", "card_id": "heist_go"}, {"action": "partner_board", "tags": ["partner"]}]},
        {"id": "s2", "type": "reach_zone", "target": {"zone_id": "ZN_BANK_PLAZA"}, "require_vehicle_tag": "van",
         "stop_speed": 20, "fail_if_wanted": "你把条子带来了，Raul 取消行动", "text": "把车停到 Sinfrontera 银行门口"},
        {"id": "s3", "type": "interact_hold", "target": {"point_id": "BANK_DOOR"}, "radius_px": 24, "hold_sec": 0.5,
         "hold_label": "进银行", "text": "进银行",
         "on_complete": [{"action": "start_timer", "seconds_per": 60, "seconds_per_var": "heist_towers"}]},
        {"id": "s4", "type": "heist_overlay", "text": "金库", "on_start": [{"action": "open_heist"}]},
        {"id": "s5", "type": "branch", "var": "heist_outcome", "cases": {"perfect": "s5a", "emergency": "s5b"}, "default": "s5b"},
        {"id": "s5a", "type": "reach_zone", "target": {"point_id": "LM_YHOTEL_ENTRY", "size_tiles": 3}, "require_vehicle_tag": "escape",
         "require_wanted_clear": True, "stop_speed": 20, "text": "上逃跑车，去 Y Hotel 找 Valentina",
         "on_start": [{"action": "stop_timer"}, {"action": "set_min_wanted", "stars": 1}], "next": "end"},
        {"id": "s5b", "type": "reach_zone", "target": {"point_id": "LM_YHOTEL_ENTRY", "size_tiles": 3}, "require_vehicle_tag": "bus",
         "require_wanted_clear": True, "stop_speed": 20, "text": "Felipe 跑了！抢巴士冲出去！",
         "on_start": [{"action": "stop_timer"},
                      {"action": "vehicle_drive_away", "tag": "escape"},
                      {"action": "remove_tag", "tag": "van"},
                      {"action": "spawn_vehicle", "point_id": "CAR_BANK_BUS", "tag": "bus"},
                      {"action": "set_min_wanted", "stars": 3},
                      {"action": "activate_roadblocks", "ids": RB4},
                      {"action": "swat_at_three_stars", "value": True},
                      {"action": "force_police_spawn", "count": 1, "vehicle_id": "swat_van", "distance": 360},
                      {"action": "notify", "text": "SWAT 突入！", "seconds": 2.5}], "next": "end"}
    ],
    "fail_conditions": STD_FAIL + ["vehicle_destroyed:escape@s5a", "vehicle_destroyed:bus@s5b", "vehicle_abandoned:bus:15"],
    "reward": {"by_var": {"key": "heist_outcome", "values": {"perfect": 150000, "emergency": 100000}}},
    "success_text": "Raul：完美。",
    "success_text_by_var": {"key": "heist_outcome", "values": {"perfect": "Raul：完美。", "emergency": "Raul：钱还在，人也在——走。"}},
    "story_cards_after": ["card_ch4_ocean_beach"],
    "replay_cooldown_sec": 60, "fail_retry_cooldown_sec": 10
}

for m in [m1(False), m1(True), M5, M4, M7, M3, M8, M6, M10]:
    with open(D + m["id"] + ".json", "w", encoding="utf-8") as f:
        json.dump(m, f, ensure_ascii=False, indent=1)
print(sorted(os.listdir(D)))
