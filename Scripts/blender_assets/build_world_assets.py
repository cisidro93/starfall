"""Starfall World Asset Builder (Blender 5.3 -> RealityKit USDZ + Cycles Previews).

Builds, exports, and renders:
  1. station_gagarin.usdz    (Centrifuge ring station, aperture at exact z=+48m)
  2. nav_beacon.usdz         (Orbital comms & navigation satellite)
  3. derelict_relay.usdz     (Shattered deep-space relay hulk)
  4. loot_canister.usdz      (Pressurized industrial salvage pod)
  5. asteroid_titanium.usdz  (Displaced cratered basalt + titanium seams)
  6. asteroid_crystal.usdz   (Fractured basalt + crimson-amber crystal clusters)
  7. asteroid_opal.usdz      (Carbonaceous rock + ice-teal opal spires)
  8. drone_raider.usdz       (Pirate hunter-killer gunship)
  9. drone_dread.usdz        (Heavy armored boss gunship)
 10. freighter_hauler.usdz   (Expanse-style spine-frame container freighter)
 11. cockpit_canopy.usdz     (Pilot-eye-verified Naval Titanium armored cockpit)
"""

import json
import math
import random
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import bpy
import bmesh
from mathutils import Vector, Matrix

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from starfall_textures import generate_ship_textures
from world_textures import generate_world_textures
from starfall_materials import build_material_library, _load_image, _make_solid_pbr
from hard_surface_ops import (
    rk,
    ensure_collection,
    finalize_mesh,
    oct_ring,
    chine_ring,
    hex_wing_ring,
    add_loft,
    add_mirrored_loft,
    add_box,
    add_tube,
    add_detailed_thruster,
    add_rcs_pod,
    add_truss_beam,
)

REPO_ROOT = SCRIPT_DIR.parent.parent
MODELS_DIR = REPO_ROOT / "StarfallApp" / "Models"
TEX_CACHE_DIR = SCRIPT_DIR / "_tex_cache"


def _make_tex_mat(name: str, alb: str, rgh: str = None, nrm: str = None, met: str = None, em: str = None, em_str: float = 0.0, uv_scale: float = 1.0, met_val: float = 0.2, rgh_val: float = 0.85, nrm_str: float = 0.7) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    i_alb = nt.nodes.new("ShaderNodeTexImage")
    i_alb.image = _load_image(alb, "sRGB")
    nt.links.new(mp.outputs["Vector"], i_alb.inputs["Vector"])
    nt.links.new(i_alb.outputs["Color"], bsdf.inputs["Base Color"])

    if met:
        i_m = nt.nodes.new("ShaderNodeTexImage")
        i_m.image = _load_image(met, "Non-Color")
        nt.links.new(mp.outputs["Vector"], i_m.inputs["Vector"])
        nt.links.new(i_m.outputs["Color"], bsdf.inputs["Metallic"])
    else:
        bsdf.inputs["Metallic"].default_value = met_val

    if rgh:
        i_r = nt.nodes.new("ShaderNodeTexImage")
        i_r.image = _load_image(rgh, "Non-Color")
        nt.links.new(mp.outputs["Vector"], i_r.inputs["Vector"])
        nt.links.new(i_r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = rgh_val

    if nrm:
        i_n = nt.nodes.new("ShaderNodeTexImage")
        i_n.image = _load_image(nrm, "Non-Color")
        nt.links.new(mp.outputs["Vector"], i_n.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nrm_str
        nt.links.new(i_n.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    if em and em_str > 0.0:
        i_e = nt.nodes.new("ShaderNodeTexImage")
        i_e.image = _load_image(em, "sRGB")
        nt.links.new(mp.outputs["Vector"], i_e.inputs["Vector"])
        nt.links.new(i_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def _build_all_mats(ship_tex: Dict[str, str], world_tex: Dict[str, str]) -> Dict[str, bpy.types.Material]:
    mats = build_material_library(ship_tex)
    mats["station_windows"] = _make_tex_mat(
        "StationWindows", world_tex["station_win_albedo"], em=world_tex["station_win_emissive"],
        em_str=6.5, met_val=0.1, rgh_val=0.25, uv_scale=1.0,
    )
    mats["solar_panel"] = _make_tex_mat(
        "SolarArray", world_tex["solar_albedo"], rgh=world_tex["solar_roughness"],
        nrm=world_tex["solar_normal"], met=world_tex["solar_metallic"], uv_scale=0.65, nrm_str=0.55,
    )
    mats["asteroid_rock"] = _make_tex_mat(
        "AsteroidRock", world_tex["rock_albedo"], rgh=world_tex["rock_roughness"],
        nrm=world_tex["rock_normal"], met_val=0.06, uv_scale=0.85, nrm_str=0.85,
    )
    mats["gold_foil"] = _make_solid_pbr("GoldThermalFoil", (0.82, 0.60, 0.18, 1.0), metallic=0.94, roughness=0.26)
    mats["radiator_copper"] = _make_solid_pbr("RadiatorCopper", (0.48, 0.25, 0.16, 1.0), metallic=0.82, roughness=0.38)
    mats["dock_field"] = _make_solid_pbr(
        "DockApertureField", (0.42, 0.78, 0.94, 1.0), metallic=0.0, roughness=0.15,
        emission=(0.40, 0.80, 0.98, 1.0), emission_strength=9.0,
    )
    mats["crystal_crimson"] = _make_solid_pbr(
        "CrystalCrimson", (0.95, 0.26, 0.14, 1.0), metallic=0.12, roughness=0.12, coat_weight=1.0,
        emission=(0.95, 0.32, 0.12, 1.0), emission_strength=5.5,
    )
    mats["crystal_opal"] = _make_solid_pbr(
        "CrystalOpal", (0.28, 0.86, 0.82, 1.0), metallic=0.12, roughness=0.10, coat_weight=1.0,
        emission=(0.24, 0.88, 0.84, 1.0), emission_strength=6.5,
    )
    mats["salvage_jade"] = _make_solid_pbr(
        "SalvageJade", (0.30, 0.90, 0.58, 1.0), metallic=0.0, roughness=0.15,
        emission=(0.26, 0.92, 0.58, 1.0), emission_strength=10.0,
    )
    mats["dash_matte"] = _make_solid_pbr("DashMatte", (0.045, 0.055, 0.070, 1.0), metallic=0.20, roughness=0.72)
    return mats


class AssetCtx:
    def __init__(self, name: str):
        self.name = name
        self.bms: Dict[str, bmesh.types.BMesh] = {}

    def bm(self, key: str) -> bmesh.types.BMesh:
        if key not in self.bms:
            self.bms[key] = bmesh.new()
        return self.bms[key]

    def finalize_all(self, mats: Dict[str, bpy.types.Material], col: bpy.types.Collection, uv_scale: float = 0.35, bevel_w: float = 0.0) -> List[bpy.types.Object]:
        objs: List[bpy.types.Object] = []
        for k, mesh_bm in self.bms.items():
            if len(mesh_bm.faces) == 0:
                mesh_bm.free()
                continue
            us = 0.12 if self.name == "station_gagarin" and k in ("armor_titanium", "armor_dark_navy", "hazard_stripe") else uv_scale
            if k == "station_windows":
                us = 0.045
            elif k == "solar_panel":
                us = 0.28
            elif k == "asteroid_rock":
                us = 0.55
            bw = bevel_w if k in ("armor_titanium", "armor_dark_navy", "armor_industrial", "dash_matte") else 0.0
            sharp = 75.0 if k == "asteroid_rock" else 36.0
            objs.append(finalize_mesh(f"{self.name}_{k}", mesh_bm, mats[k], col, bevel_width=bw, sharp_angle_deg=sharp, uv_scale=us))
        return objs


# =============================================================================
# 1. station_gagarin — Industrial Centrifuge Ring Station (exact z=+48m aperture)
# =============================================================================

def build_station_gagarin(ctx: AssetCtx) -> None:
    ti = ctx.bm("armor_titanium")
    dk = ctx.bm("armor_dark_navy")
    frame = ctx.bm("gunmetal_frame")
    haz = ctx.bm("hazard_stripe")
    rad = ctx.bm("radiator_copper")
    win = ctx.bm("station_windows")
    field = ctx.bm("dock_field")
    port = ctx.bm("beacon_port")
    stbd = ctx.bm("beacon_stbd")
    ice = ctx.bm("accent_glow_ice")

    # Heavy octagonal central docking hub (ends at z=+48m so docking trigger matches!)
    add_tube(dk, (0, 0, -52.0), (0, 0, 46.5), 29.0, 29.0, sides=8)
    for zc in (-36.0, -10.0, 10.0, 36.0):
        add_tube(ti, (0, 0, zc - 4.5), (0, 0, zc + 4.5), 32.5, 32.5, sides=8)
    # Axial spine structural ribbing trusses
    for i in range(8):
        th = i * math.pi * 0.25
        add_box(frame, (math.cos(th) * 29.6, math.sin(th) * 29.6, -2.0), (3.6, 4.8, 88.0), rot_euler_rk=(0, 0, th))

    # Recessed Docking Aperture Bay centered at z = +48.0 m
    add_box(frame, (0, 0, 43.2), (26.0, 8.8, 9.6))
    add_box(field, (0, 0, 47.4), (22.6, 6.0, 0.5))
    # Armored aperture blast-door lintels & proud ochre hazard framing (zero coplanar z-fighting!)
    for y in (-5.4, 5.4):
        add_box(ti, (0, y, 48.0), (35.0, 3.6, 4.4))
        add_box(haz, (0, y * 0.72, 50.4), (26.0, 1.3, 1.2))
    for x in (-15.4, 15.4):
        add_box(ti, (x, 0, 48.0), (3.8, 10.6, 4.4))
        add_box(haz, (x * 0.84, 0, 50.4), (1.4, 7.6, 1.2))
    # Port vermilion / starboard jade approach beacons
    add_tube(port, (-18.5, 0, 48.5), (-18.5, 0, 50.8), 1.8, 1.8, sides=10)
    add_tube(stbd, (18.5, 0, 48.5), (18.5, 0, 50.8), 1.8, 1.8, sides=10)
    for lx in (-22.0, -14.0, 14.0, 22.0):
        add_box(ice, (lx, 0, 50.4), (1.6, 5.4, 0.8))

    # 4 skeletal cross-truss centrifuge spokes out to R=155m
    ring_r = 155.0
    for s in range(4):
        ang = s * math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        px, py = -sa, ca
        for off in (-4.8, 4.8):
            add_truss_beam(ti, (ca * 30.0 + px * off, sa * 30.0 + py * off, -4.5), (ca * (ring_r - 12.0) + px * off, sa * (ring_r - 12.0) + py * off, -4.5), 1.6, sides=6)
            add_truss_beam(ti, (ca * 30.0 + px * off, sa * 30.0 + py * off, 4.5), (ca * (ring_r - 12.0) + px * off, sa * (ring_r - 12.0) + py * off, 4.5), 1.6, sides=6)
        # Diagonal bracing struts & central elevator tube
        add_tube(frame, (ca * 30.0, sa * 30.0, 0.0), (ca * (ring_r - 10.0), sa * (ring_r - 10.0), 0.0), 3.4, 3.4, sides=8)
        for r_step in (55.0, 88.0, 120.0):
            add_box(frame, (ca * r_step, sa * r_step, 0.0), (4.2, 12.8, 12.0), rot_euler_rk=(0, 0, ang))

    # 16-segment beveled habitat centrifuge ring with lit window decks (clean non-overlapping joints!)
    segs = 16
    chord = 2.0 * ring_r * math.sin(math.pi / segs) * 0.96
    for i in range(segs):
        th = (i / segs) * 2.0 * math.pi
        cx, cy = math.cos(th) * ring_r, math.sin(th) * ring_r
        rz = th + math.pi * 0.5
        add_box(ti, (cx, cy, 0.0), (chord, 22.0, 34.0), rot_euler_rk=(0, 0, rz))
        # Raised collar joint module at midpoint between segments (zero z-fighting!)
        th_j = ((i + 0.5) / segs) * 2.0 * math.pi
        jx, jy = math.cos(th_j) * ring_r, math.sin(th_j) * ring_r
        add_box(dk, (jx, jy, 0.0), (chord * 0.22, 25.0, 37.6), rot_euler_rk=(0, 0, th_j + math.pi * 0.5))
        if i % 4 == 0:
            add_box(haz, (cx, cy, 18.0), (chord * 0.65, 18.0, 1.6), rot_euler_rk=(0, 0, rz))
        # Recessed lit multi-deck window bands facing inward & forward
        in_r = ring_r - 11.4
        add_box(win, (math.cos(th) * in_r, math.sin(th) * in_r, 0.0), (chord * 0.84, 1.2, 18.0), rot_euler_rk=(0, 0, rz))
        add_box(win, (cx, cy, 17.5), (chord * 0.72, 10.0, 0.8), rot_euler_rk=(0, 0, rz))

    # Aft engineering drum & 4 radial copper-slate thermal radiator fins
    add_tube(dk, (0, 0, -96.0), (0, 0, -52.0), 18.0, 24.0, sides=10)
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        ca, sa = math.cos(ang), math.sin(ang)
        add_box(rad, (ca * 46.0, sa * 46.0, -76.0), (54.0, 1.6, 26.0), rot_euler_rk=(0, 0, ang))
        add_box(frame, (ca * 46.0, sa * 46.0, -63.0), (56.0, 2.6, 2.2), rot_euler_rk=(0, 0, ang))
        add_box(frame, (ca * 46.0, sa * 46.0, -89.0), (56.0, 2.6, 2.2), rot_euler_rk=(0, 0, ang))

    # Aft comms spire & twin parabolic deep-space dishes
    add_truss_beam(frame, (0, 0, -96.0), (0, 0, -142.0), 2.8, sides=8)
    add_tube(ice, (0, 0, -146.0), (0, 0, -140.0), 2.2, 2.2, sides=10)
    for sx in (-16.0, 16.0):
        add_tube(ti, (sx, 0, -110.0), (sx * 1.15, 0, -116.0), 11.0, 3.0, sides=14)


# =============================================================================
# 2. nav_beacon — Orbital Comms & Navigation Satellite (~9m tall)
# =============================================================================

def build_nav_beacon(ctx: AssetCtx) -> None:
    ti = ctx.bm("armor_titanium")
    foil = ctx.bm("gold_foil")
    frame = ctx.bm("gunmetal_frame")
    solar = ctx.bm("solar_panel")
    ice = ctx.bm("accent_glow_ice")
    ochre = ctx.bm("trim_ochre")

    # Octagonal gold-foil wrapped satellite bus
    add_tube(foil, (0, -1.6, 0), (0, 1.6, 0), 1.05, 1.05, sides=8)
    add_tube(ti, (0, 1.6, 0), (0, 2.1, 0), 1.12, 0.92, sides=8)
    add_tube(ti, (0, -2.1, 0), (0, -1.6, 0), 0.92, 1.12, sides=8)
    # Central beacon spire & glowing transponder ring
    add_truss_beam(frame, (0, 2.1, 0), (0, 4.4, 0), 0.14, sides=8)
    add_tube(ice, (0, 4.15, 0), (0, 4.75, 0), 0.34, 0.34, sides=14)
    add_tube(ochre, (0, 2.75, 0), (0, 2.95, 0), 0.62, 0.62, sides=12)
    # Angled high-gain parabolic dish + tripod feed horn
    dish_pos = (0, 0.25, -1.55)
    add_tube(ti, (0, 0.25, -0.95), (0, 0.25, -1.55), 0.22, 0.18, sides=8)
    add_tube(ti, (0, 0.25, -1.50), (0, 0.25, -2.02), 0.22, 1.38, sides=20, cap=False)
    add_tube(frame, (0, 0.25, -2.02), (0, 0.25, -1.54), 1.36, 0.26, sides=20, cap=False)
    for k in range(3):
        a = k * (2.0 * math.pi / 3.0)
        add_truss_beam(frame, (math.cos(a) * 1.18, 0.25 + math.sin(a) * 1.18, -1.96), (0, 0.25, -2.75), 0.032, sides=6)
    add_tube(ice, (0, 0.25, -2.72), (0, 0.25, -2.92), 0.11, 0.06, sides=10)
    # Twin deployed photovoltaic solar-wing arrays on truss booms
    for side in (-1.0, 1.0):
        add_truss_beam(frame, (side * 1.05, 0.0, 0.0), (side * 5.2, 0.0, 0.0), 0.09, sides=6)
        add_box(frame, (side * 3.55, 0.0, 0.0), (3.65, 0.09, 1.62))
        add_box(solar, (side * 3.55, 0.06, 0.0), (3.52, 0.04, 1.50))
        add_box(solar, (side * 3.55, -0.06, 0.0), (3.52, 0.04, 1.50))
    # Lower RCS / attitude stabilizer ring
    add_tube(frame, (0, -2.8, 0), (0, -2.1, 0), 0.55, 0.72, sides=8)


# =============================================================================
# 3. derelict_relay — Shattered Deep-Space Relay Hulk (~44m span)
# =============================================================================

def build_derelict_relay(ctx: AssetCtx) -> None:
    dk = ctx.bm("armor_dark_navy")
    ind = ctx.bm("armor_industrial")
    frame = ctx.bm("gunmetal_frame")
    solar = ctx.bm("solar_panel")
    rad = ctx.bm("radiator_copper")
    jade = ctx.bm("salvage_jade")
    ochre = ctx.bm("trim_ochre")

    # Fractured central relay spine (two slightly skewed segments!)
    add_tube(ind, (0, 0, -18.0), (0.6, -0.4, 2.5), 3.6, 3.8, sides=8)
    add_tube(dk, (1.4, -0.8, 4.5), (3.2, -1.6, 18.5), 3.3, 2.8, sides=8)
    # Exposed torn interior girder ribs spanning the breach
    for a in (0.4, 1.9, 3.5, 5.1):
        ox, oy = math.cos(a) * 2.8, math.sin(a) * 2.8
        add_truss_beam(frame, (ox, oy, 1.5), (ox + 1.8, oy - 0.8, 6.2), 0.24, sides=6)
    # Salvage core beacon pulsing inside the cracked hull breach
    add_tube(jade, (0.9, -0.5, 2.6), (1.3, -0.7, 4.8), 1.45, 1.45, sides=14)
    # Twisted/snapped photovoltaic solar wings attached cleanly via bent steel truss booms!
    add_truss_beam(frame, (-3.4, 0.6, -5.8), (-11.5, 2.2, -6.5), 0.36, sides=6)
    add_box(frame, (-11.5, 2.2, -6.5), (16.5, 0.45, 6.8), rot_euler_rk=(0.18, -0.22, 0.28))
    add_box(solar, (-11.5, 2.55, -6.5), (15.8, 0.16, 6.2), rot_euler_rk=(0.18, -0.22, 0.28))
    add_truss_beam(frame, (3.6, -1.2, 7.2), (12.8, -3.4, 7.2), 0.36, sides=6)
    add_box(frame, (12.8, -3.4, 7.2), (17.2, 0.45, 6.4), rot_euler_rk=(-0.28, 0.34, -0.42))
    add_box(solar, (12.8, -3.05, 7.2), (16.4, 0.16, 5.8), rot_euler_rk=(-0.28, 0.34, -0.42))
    # Torn thermal radiator panels & hazard collar
    add_box(rad, (0.0, 5.8, -11.5), (0.6, 7.5, 8.2), rot_euler_rk=(0.0, 0.0, 0.24))
    add_tube(ochre, (0.0, 0.0, -13.0), (0.0, 0.0, -10.8), 4.05, 4.05, sides=8)
    # Bent comms dish
    add_tube(dk, (0.0, 0.0, -18.0), (-0.8, 1.2, -22.2), 1.4, 5.8, sides=16, cap=False)


# =============================================================================
# 4. loot_canister — Pressurized Industrial Salvage Pod (~3.8m)
# =============================================================================

def build_loot_canister(ctx: AssetCtx) -> None:
    ti = ctx.bm("armor_titanium")
    haz = ctx.bm("hazard_stripe")
    frame = ctx.bm("gunmetal_frame")
    jade = ctx.bm("salvage_jade")

    add_tube(ti, (0, 0, -1.65), (0, 0, 1.65), 0.92, 0.92, sides=8)
    add_tube(frame, (0, 0, -1.92), (0, 0, -1.55), 0.72, 0.98, sides=8)
    add_tube(frame, (0, 0, 1.55), (0, 0, 1.92), 0.98, 0.72, sides=8)
    for zc in (-0.92, 0.92):
        add_tube(haz, (0, 0, zc - 0.24), (0, 0, zc + 0.24), 1.00, 1.00, sides=8)
    add_tube(jade, (0, 0, -0.18), (0, 0, 0.18), 0.98, 0.98, sides=12)
    # 4 protective outer roll-cage bumper rails welded cleanly to octagonal end caps
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        rx, ry = math.cos(ang) * 1.12, math.sin(ang) * 1.12
        add_truss_beam(frame, (rx, ry, -1.62), (rx, ry, 1.62), 0.085, sides=6)
        add_truss_beam(frame, (math.cos(ang) * 0.85, math.sin(ang) * 0.85, -1.62), (rx, ry, -1.62), 0.085, sides=6)
        add_truss_beam(frame, (math.cos(ang) * 0.85, math.sin(ang) * 0.85, 1.62), (rx, ry, 1.62), 0.085, sides=6)


# =============================================================================
# 5–7. Sculpted Displaced Ore Asteroids (normalized radius ~ 1.0 m)
# =============================================================================

def build_asteroid(ctx: AssetCtx, seed: int, crystal_key: str, crystal_count: int, vein_only: bool = False) -> None:
    rock = ctx.bm("asteroid_rock")
    rng = random.Random(seed)
    bmesh.ops.create_icosphere(rock, subdivisions=4, radius=1.0)

    # Organic asymmetric multi-lobe displacement + flattened crater basins
    craters = []
    for _ in range(9):
        d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
        craters.append((d, rng.uniform(0.32, 0.58), rng.uniform(0.16, 0.30)))

    ax, ay, az = rng.uniform(0.88, 1.22), rng.uniform(0.76, 1.06), rng.uniform(0.84, 1.18)
    p1, p2, p3 = rng.uniform(0, 6.28), rng.uniform(0, 6.28), rng.uniform(0, 6.28)
    for v in rock.verts:
        n = v.co.normalized()
        disp = 1.0 + 0.17 * math.sin(n.x * 3.4 + p1) * math.cos(n.y * 3.1 + p2)
        disp += 0.10 * math.cos(n.z * 5.2 + n.x * 2.8 + p3)
        disp += 0.055 * math.sin(n.y * 9.0 - n.z * 7.5 + p1)
        for cd, cr, cdepth in craters:
            ang = math.acos(max(-1.0, min(1.0, n.dot(cd))))
            if ang < cr:
                t = ang / cr
                disp -= (1.0 - t * t) * cdepth
        v.co = Vector((n.x * ax * disp, n.y * ay * disp, n.z * az * disp))

    if vein_only:
        seam = ctx.bm("armor_titanium")
        for _ in range(crystal_count):
            d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
            p0 = d * 0.72
            p1_v = d * 1.14
            add_box(seam, (p0.x, p0.z, -p0.y), (0.34, 0.16, 0.24), rot_euler_rk=(rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3)))
            add_tube(seam, (p0.x, p0.z, -p0.y), (p1_v.x, p1_v.z, -p1_v.y), 0.14, 0.06, sides=6)
    else:
        crys = ctx.bm(crystal_key)
        for _ in range(crystal_count):
            d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
            perp = d.orthogonal().normalized()
            for sub in range(2):
                dir_c = (d + perp * rng.uniform(-0.35, 0.35)).normalized()
                base_r = dir_c * 0.62
                tip_r = dir_c * rng.uniform(1.18, 1.48)
                add_tube(
                    crys,
                    (base_r.x, base_r.z, -base_r.y),
                    (tip_r.x, tip_r.z, -tip_r.y),
                    rng.uniform(0.11, 0.17),
                    0.02,
                    sides=6,
                )


# =============================================================================
# 8 & 9. drone_raider & drone_dread — Autonomous Enemy Gunships
# =============================================================================

def build_drone_raider(ctx: AssetCtx) -> None:
    armor = ctx.bm("armor_dark_navy")
    ti = ctx.bm("armor_titanium")
    frame = ctx.bm("gunmetal_frame")
    ceramic = ctx.bm("nozzle_ceramic")
    verm = ctx.bm("trim_vermilion")
    eye = ctx.bm("accent_glow_vermilion")
    glow = ctx.bm("engine_glow_warm")

    # Angular aggressive drone hull
    add_loft(armor, [
        chine_ring(z=-3.10, y=0.0, rx=0.65, ry_top=0.38, ry_bot=0.32),
        chine_ring(z=-1.00, y=0.08, rx=1.35, ry_top=0.62, ry_bot=0.46),
        chine_ring(z=2.10, y=0.04, rx=1.18, ry_top=0.52, ry_bot=0.40),
    ])
    # Glowing recessed crimson optic sensor visor
    add_box(frame, (0, 0.08, -3.02), (1.18, 0.42, 0.36))
    add_box(eye, (0, 0.08, -3.22), (0.86, 0.18, 0.08))
    # Splayed aggressive swept knife-wings
    add_mirrored_loft(ti, [
        hex_wing_ring(x=1.15, y=0.02, z_front=-0.95, z_back=1.75, thick=0.22),
        hex_wing_ring(x=3.95, y=-0.38, z_front=-0.10, z_back=1.15, thick=0.09),
    ])
    for side in (-1.0, 1.0):
        add_box(verm, (side * 3.45, -0.28, 0.52), (0.85, 0.08, 0.45), rot_euler_rk=(0, 0, -side * 0.14))
        # Twin underslung autocannons
        add_tube(frame, (side * 1.15, -0.32, -0.45), (side * 1.15, -0.32, -2.95), 0.14, 0.09, sides=8)
        add_tube(ceramic, (side * 1.15, -0.32, -3.05), (side * 1.15, -0.32, -2.75), 0.11, 0.11, sides=8)
    # Open glowing center fusion drive
    add_detailed_thruster(armor, frame, ceramic, glow, x=0.0, y=0.0, z_start=1.35, z_exit=2.65, shroud_r=0.72, bell_r=0.58, sides=16, cooling_vanes=6)


def build_drone_dread(ctx: AssetCtx) -> None:
    armor = ctx.bm("armor_dark_navy")
    ti = ctx.bm("armor_titanium")
    frame = ctx.bm("gunmetal_frame")
    ceramic = ctx.bm("nozzle_ceramic")
    verm = ctx.bm("trim_vermilion")
    eye = ctx.bm("accent_glow_vermilion")
    glow = ctx.bm("engine_glow_warm")

    # Heavy brutalist boss chassis
    add_loft(armor, [
        chine_ring(z=-3.80, y=0.0, rx=1.15, ry_top=0.58, ry_bot=0.46),
        chine_ring(z=-0.90, y=0.14, rx=2.05, ry_top=0.88, ry_bot=0.64),
        chine_ring(z=2.40, y=0.08, rx=1.82, ry_top=0.76, ry_bot=0.58),
    ])
    add_box(verm, (0, 0.86, -1.65), (1.45, 0.10, 1.95))
    add_box(frame, (0, 0.12, -3.72), (1.92, 0.56, 0.42))
    add_box(eye, (0, 0.12, -3.94), (1.52, 0.22, 0.08))
    # Armored quad weapon pods & heavy angled armored radiator shields (no spindly rods!)
    for side in (-1.0, 1.0):
        add_box(ti, (side * 2.75, 0.05, 0.25), (2.25, 0.36, 2.25))
        # Framed vermilion combat wing-shield
        add_box(frame, (side * 3.78, 0.20, 0.25), (0.34, 1.48, 2.55), rot_euler_rk=(0, 0, -side * 0.16))
        add_box(verm, (side * 3.92, 0.20, 0.25), (0.14, 1.12, 2.05), rot_euler_rk=(0, 0, -side * 0.16))
        for ry in (-0.36, 0.42):
            add_tube(ti, (side * 2.75, ry, 1.05), (side * 2.75, ry, -0.95), 0.24, 0.22, sides=8)
            add_tube(frame, (side * 2.75, ry, -0.85), (side * 2.75, ry, -2.65), 0.14, 0.095, sides=10)
            add_tube(ceramic, (side * 2.75, ry, -2.35), (side * 2.75, ry, -2.02), 0.17, 0.17, sides=10)
            add_box(eye, (side * 2.75, ry, -2.68), (0.12, 0.12, 0.06))
        add_detailed_thruster(armor, frame, ceramic, glow, x=side * 1.10, y=0.05, z_start=1.45, z_exit=3.05, shroud_r=0.72, bell_r=0.58, sides=18, cooling_vanes=8)


# =============================================================================
# 10. freighter_hauler — Heavy Spine-Frame Container Hauler (CSV-DEMETER)
# =============================================================================

def build_freighter_hauler(ctx: AssetCtx) -> None:
    ti = ctx.bm("armor_titanium")
    ind = ctx.bm("armor_industrial")
    dk = ctx.bm("armor_dark_navy")
    frame = ctx.bm("gunmetal_frame")
    ceramic = ctx.bm("nozzle_ceramic")
    ochre = ctx.bm("trim_ochre")
    steel = ctx.bm("trim_steel_blue")
    haz = ctx.bm("hazard_stripe")
    canopy = ctx.bm("canopy_glass")
    glow = ctx.bm("engine_glow_warm")
    ice = ctx.bm("accent_glow_ice")

    # Long exposed industrial spine truss
    for cx in (-0.95, 0.95):
        for cy in (-0.75, 0.75):
            add_truss_beam(frame, (cx, cy, -5.8), (cx, cy, 5.2), 0.16, sides=6)
    for zb in (-4.4, -1.8, 0.8, 3.4):
        add_box(frame, (0, 0, zb), (2.25, 1.85, 0.24))

    # 6 modular ISO orbital cargo containers strapped solidly around an armored core spine
    add_box(dk, (0, 0, -0.5), (1.75, 1.35, 9.6))
    pod_mats = [ind, steel, ochre]
    for idx, zp in enumerate((-3.1, -0.5, 2.1)):
        for side in (-1.0, 1.0):
            pm = pod_mats[(idx + (0 if side < 0 else 1)) % len(pod_mats)]
            add_box(pm, (side * 1.78, 0.0, zp), (1.38, 1.52, 2.18))
            add_box(frame, (side * 1.78, 0.0, zp - 1.06), (1.46, 1.62, 0.16))
            add_box(frame, (side * 1.78, 0.0, zp + 1.06), (1.46, 1.62, 0.16))
            add_box(frame, (side * 1.78, 0.0, zp), (1.42, 1.58, 0.12))

    # Armored forward command bridge tower & comms mast
    add_loft(dk, [
        oct_ring(z=-7.2, y=0.25, rx=1.18, ry_top=0.82, ry_bot=0.72),
        oct_ring(z=-5.2, y=0.25, rx=1.55, ry_top=1.08, ry_bot=0.92),
    ])
    add_box(canopy, (0, 0.62, -7.18), (1.68, 0.42, 0.18))
    add_box(haz, (0, -0.35, -7.20), (1.92, 0.24, 0.18))
    add_box(ice, (-0.88, 0.62, -7.28), (0.28, 0.12, 0.06))
    add_box(ice, (0.88, 0.62, -7.28), (0.28, 0.12, 0.06))
    add_truss_beam(frame, (0, 1.25, -5.8), (0, 2.85, -5.6), 0.08, sides=6)

    # Heavy aft engineering block & twin massive fusion bells
    add_box(ti, (0, 0, 5.2), (3.65, 2.20, 1.65))
    for side in (-1.0, 1.0):
        add_detailed_thruster(ind, frame, ceramic, glow, x=side * 1.15, y=0.0, z_start=4.8, z_exit=6.85, shroud_r=0.92, bell_r=0.76, sides=20, cooling_vanes=8)


# =============================================================================
# 11. cockpit_canopy — Pilot-Eye Armored Naval Titanium Cockpit
# =============================================================================

def build_cockpit_canopy(ctx: AssetCtx) -> None:
    dk = ctx.bm("armor_dark_navy")
    ti = ctx.bm("armor_titanium")
    dash = ctx.bm("dash_matte")
    frame = ctx.bm("gunmetal_frame")
    ice = ctx.bm("accent_glow_ice")
    ochre = ctx.bm("accent_glow_ochre")
    jade = ctx.bm("salvage_jade")

    # Recessed lower glare-shield coaming (strictly below y = -0.28 for unobstructed view!)
    add_loft(dash, [
        oct_ring(z=-1.38, y=-0.46, rx=1.18, ry_top=0.14, ry_bot=0.22, top_flat=0.82),
        oct_ring(z=-0.82, y=-0.44, rx=1.08, ry_top=0.15, ry_bot=0.20, top_flat=0.82),
        oct_ring(z=-0.20, y=-0.48, rx=1.02, ry_top=0.12, ry_bot=0.18, top_flat=0.84),
    ])
    # Machined titanium upper lip rail & subtle recessed instrument glow bars (zero neon cyan!)
    add_box(ti, (0, -0.31, -1.04), (1.42, 0.032, 0.08))
    add_box(ice, (0, -0.305, -0.98), (0.42, 0.012, 0.018))
    add_box(ochre, (-0.42, -0.31, -0.98), (0.18, 0.012, 0.018))
    add_box(jade, (0.42, -0.31, -0.98), (0.18, 0.012, 0.018))
    # Side console rails hugging pilot shoulders
    for side in (-1.0, 1.0):
        add_box(dash, (side * 0.86, -0.36, -0.58), (0.28, 0.24, 1.28))
        add_box(frame, (side * 0.72, -0.25, -0.58), (0.04, 0.04, 1.22))
        # Multi-angle armored A-pillar struts (outside x = +-0.64 sightline!)
        add_truss_beam(dk, (side * 0.82, -0.32, -1.08), (side * 0.64, 0.50, -0.84), 0.048, sides=8)
        # Outer diagonal canopy brace tucked cleanly into the overhead brow bar
        add_truss_beam(frame, (side * 0.84, -0.28, -0.72), (side * 0.68, 0.48, -0.82), 0.034, sides=6)
        # Machined corner reinforcement gussets
        add_box(ti, (side * 0.67, 0.44, -0.82), (0.13, 0.09, 0.09))
        add_box(ti, (side * 0.80, -0.27, -1.04), (0.12, 0.08, 0.10))
    # Contoured overhead instrument brow bar
    add_box(dk, (0, 0.52, -0.82), (1.42, 0.075, 0.14))
    add_box(frame, (0, 0.48, -0.88), (1.28, 0.035, 0.06))
    add_box(ochre, (0, 0.475, -0.84), (0.24, 0.012, 0.018))


ASSET_BUILDERS = {
    "station_gagarin": (build_station_gagarin, 0.0),
    "nav_beacon": (build_nav_beacon, 0.0),
    "derelict_relay": (build_derelict_relay, 0.0),
    "loot_canister": (build_loot_canister, 0.0),
    "asteroid_titanium": (lambda c: build_asteroid(c, 101, "armor_titanium", 6, vein_only=True), 0.0),
    "asteroid_crystal": (lambda c: build_asteroid(c, 202, "crystal_crimson", 5), 0.0),
    "asteroid_opal": (lambda c: build_asteroid(c, 303, "crystal_opal", 5), 0.0),
    "drone_raider": (build_drone_raider, 0.012),
    "drone_dread": (build_drone_dread, 0.015),
    "freighter_hauler": (build_freighter_hauler, 0.016),
    "cockpit_canopy": (build_cockpit_canopy, 0.008),
}


def _render_asset(name: str, objs: List[bpy.types.Object], render_dir: Path) -> List[str]:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.sample_clamp_indirect = 3.0
    try:
        scene.cycles.use_denoising = False
    except Exception:
        pass
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = 0.40

    world = bpy.data.worlds.new("WorldStudio")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.012, 0.018, 0.030, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    deps = bpy.context.evaluated_depsgraph_get()
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for obj in objs:
        ev = obj.evaluated_get(deps)
        for corner in ev.bound_box:
            wc = ev.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x); mins.y = min(mins.y, wc.y); mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x); maxs.y = max(maxs.y, wc.y); maxs.z = max(maxs.z, wc.z)
    center = (mins + maxs) * 0.5
    radius = max(0.5, (maxs - mins).length * 0.5)

    def add_area(lname, loc_rk, energy, size, color):
        ld = bpy.data.lights.new(lname, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(lname, ld)
        lo.location = rk(*loc_rk)
        lo.rotation_euler = (center - lo.location).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lo)

    s_scale = (radius / 4.5) ** 2
    add_area("Key", (radius * 2.1, radius * 1.4, radius * 1.9), 2600.0 * s_scale, radius * 1.5, (1.0, 0.96, 0.90))
    add_area("Rim", (-radius * 2.0, radius * 0.9, -radius * 1.9), 1850.0 * s_scale, radius * 1.3, (0.58, 0.78, 1.0))
    add_area("Fill", (-radius * 1.6, -radius * 0.8, radius * 1.2), 620.0 * s_scale, radius * 1.8, (0.72, 0.82, 0.95))

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.clip_end = max(1000.0, radius * 12.0)
    cam_d.lens = 45.0
    cam = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    out_paths: List[str] = []
    if name == "cockpit_canopy":
        cam_d.lens = 18.0
        cam.location = rk(0.0, 0.04, 0.24)
        cam.rotation_euler = (rk(0.0, 0.02, -4.0) - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = render_dir / "cockpit_canopy_hero.png"
        scene.render.filepath = str(p)
        bpy.ops.render.render(write_still=True)
        out_paths.append(str(p))
    elif name == "station_gagarin":
        p1 = render_dir / "station_gagarin_hero.png"
        cam.location = rk(340.0, 185.0, 445.0)
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(p1)
        bpy.ops.render.render(write_still=True)
        out_paths.append(str(p1))

        p2 = render_dir / "station_gagarin_dock.png"
        cam.location = rk(52.0, 22.0, 128.0)
        cam.rotation_euler = (rk(0.0, 0.0, 44.0) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(p2)
        bpy.ops.render.render(write_still=True)
        out_paths.append(str(p2))
    else:
        d = radius * 2.55
        sign_z = 1.0 if name in ("derelict_relay", "nav_beacon", "loot_canister") else -1.0
        cam.location = rk(d * 0.72, d * 0.36, sign_z * d * 0.74)
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = render_dir / f"{name}_hero.png"
        scene.render.filepath = str(p)
        bpy.ops.render.render(write_still=True)
        out_paths.append(str(p))
    return out_paths


def _count_tris(objs: List[bpy.types.Object]) -> int:
    deps = bpy.context.evaluated_depsgraph_get()
    total = 0
    for o in objs:
        ev = o.evaluated_get(deps)
        m = ev.to_mesh()
        m.calc_loop_triangles()
        total += len(m.loop_triangles)
        ev.to_mesh_clear()
    return total


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    render_dir = Path(argv[0]) if argv else (REPO_ROOT / "Scripts" / "blender_assets" / "_renders")
    selected = argv[1:] if len(argv) > 1 else list(ASSET_BUILDERS.keys())
    render_dir.mkdir(parents=True, exist_ok=True)
    MODELS_DIR.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    ship_tex = generate_ship_textures(str(TEX_CACHE_DIR), res=1024)
    world_tex = generate_world_textures(str(TEX_CACHE_DIR))

    report_path = SCRIPT_DIR / "build_report.json"
    report = json.loads(report_path.read_text(encoding="utf-8")) if report_path.is_file() else {}

    for name in selected:
        fn, bevel_w = ASSET_BUILDERS[name]
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = _build_all_mats(ship_tex, world_tex)
        col = ensure_collection(name)
        ctx = AssetCtx(name)
        fn(ctx)
        objs = ctx.finalize_all(mats, col, bevel_w=bevel_w)
        tris = _count_tris(objs)

        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        usdz_path = MODELS_DIR / f"{name}.usdz"
        bpy.ops.wm.usd_export(
            filepath=str(usdz_path),
            selected_objects_only=True,
            convert_orientation=True,
            export_global_forward_selection="NEGATIVE_Z",
            export_global_up_selection="Y",
            meters_per_unit=1.0,
            export_materials=True,
            generate_preview_surface=True,
            export_textures_mode="NEW",
            triangulate_meshes=True,
            usdz_downscale_size="512",
            export_uvmaps=True,
            export_normals=True,
        )

        renders = _render_asset(name, objs, render_dir)
        size_b = usdz_path.stat().st_size
        report[name] = {"tris": tris, "size_bytes": size_b, "renders": renders}
        print(f"[BUILT] {name}: {tris} tris, {size_b / 1024.0:.1f} KB -> {usdz_path.name}")

    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
