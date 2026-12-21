"""Starfall Hero Starship Builder (Blender 5.3 -> RealityKit USDZ + Studio Renders).

Builds all 5 catalog starships with crisp hard-surface aerospace detailing,
real packed 1024x1024 PBR panel/normal/metallic/roughness textures, exact
RealityKit anchor alignment (-Z forward, +Y up, 1 unit = 1 meter), and renders
dramatic dark-space studio showcase PNGs for visual critique.

Usage:
  blender --background --python Scripts/blender_assets/build_ships.py -- [render_dir] [ship_name...]
"""

import json
import math
import os
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import bpy
import bmesh
from mathutils import Vector, Matrix

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from starfall_anchors import SHIP_SPECS, ShipAnchorSpec
from starfall_textures import generate_ship_textures
from starfall_materials import build_material_library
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


class ShipBuilderContext:
    """Collects per-material bmeshes so every ship exports cleanly with few draw calls."""

    def __init__(self, name: str):
        self.name = name
        self.bms: Dict[str, bmesh.types.BMesh] = {}

    def bm(self, mat_key: str) -> bmesh.types.BMesh:
        if mat_key not in self.bms:
            self.bms[mat_key] = bmesh.new()
        return self.bms[mat_key]

    def finalize_all(
        self,
        mats: Dict[str, bpy.types.Material],
        collection: bpy.types.Collection,
        bevel_keys: Tuple[str, ...] = ("armor_titanium", "armor_dark_navy", "armor_industrial", "trim_ochre", "trim_vermilion", "trim_steel_blue", "trim_champagne"),
        bevel_width: float = 0.018,
    ) -> List[bpy.types.Object]:
        objs: List[bpy.types.Object] = []
        for key, mesh_bm in self.bms.items():
            if len(mesh_bm.faces) == 0:
                mesh_bm.free()
                continue
            bw = bevel_width if key in bevel_keys else 0.0
            sharp = 42.0 if key in ("nozzle_ceramic", "canopy_glass") else 32.0
            uv_s = 0.55 if key == "hazard_stripe" else 0.36
            obj = finalize_mesh(
                f"{self.name}_{key}",
                mesh_bm,
                mats[key],
                collection,
                bevel_width=bw,
                bevel_segments=1,
                sharp_angle_deg=sharp,
                uv_scale=uv_s,
            )
            objs.append(obj)
        return objs


def _attach_nav_beacons(sb: ShipBuilderContext, x: float, y: float, z: float, r: float = 0.065) -> None:
    add_box(sb.bm("gunmetal_frame"), (-x, y, z), (0.14, 0.09, 0.24))
    add_box(sb.bm("gunmetal_frame"), (x, y, z), (0.14, 0.09, 0.24))
    add_tube(sb.bm("beacon_port"), (-x - 0.04, y, z - 0.08), (-x - 0.04, y, z + 0.08), r, r, sides=10)
    add_tube(sb.bm("beacon_stbd"), (x + 0.04, y, z - 0.08), (x + 0.04, y, z + 0.08), r, r, sides=10)


def _add_canopy_frame_ribs(
    sb: ShipBuilderContext,
    rings_rk: List[List[Tuple[float, float, float]]],
    frame_key: str = "gunmetal_frame",
) -> None:
    """Adds crisp aerospace mullions over a faceted canopy loft."""
    for ring in rings_rk:
        pts = [ring[0], ring[1], ring[2], ring[7]]
        # Top bow arch connecting left/right shoulders over top
        add_tube(sb.bm(frame_key), ring[7], ring[0], 0.024, 0.024, sides=6)
        add_tube(sb.bm(frame_key), ring[0], ring[1], 0.024, 0.024, sides=6)
        add_tube(sb.bm(frame_key), ring[1], ring[2], 0.024, 0.024, sides=6)
    for r in range(len(rings_rk) - 1):
        a, b = rings_rk[r], rings_rk[r + 1]
        for idx in (0, 1):
            add_tube(sb.bm(frame_key), a[idx], b[idx], 0.022, 0.022, sides=6)


# =============================================================================
# 1. SF-1V Kestrel — Light Multi-Role Scout
# =============================================================================

def build_kestrel(sb: ShipBuilderContext, spec: ShipAnchorSpec) -> None:
    armor = sb.bm("armor_titanium")
    frame = sb.bm("gunmetal_frame")
    ceramic = sb.bm("nozzle_ceramic")
    trim = sb.bm("trim_ochre")
    ice = sb.bm("trim_ice_white")
    canopy = sb.bm("canopy_glass")
    glow = sb.bm("engine_glow_cool")
    aglow = sb.bm("accent_glow_ice")

    # Main chined angular delta fuselage
    add_loft(armor, [
        chine_ring(z=-4.30, y=-0.03, rx=0.09, ry_top=0.06, ry_bot=0.06, shoulder_x=0.60, chine_y=-0.01),
        chine_ring(z=-3.10, y=-0.01, rx=0.52, ry_top=0.26, ry_bot=0.19, shoulder_x=0.62, chine_y=-0.02),
        chine_ring(z=-1.40, y=0.03, rx=1.00, ry_top=0.44, ry_bot=0.29, shoulder_x=0.60, chine_y=-0.04),
        chine_ring(z=0.90, y=0.04, rx=1.38, ry_top=0.48, ry_bot=0.33, shoulder_x=0.62, chine_y=-0.04),
        chine_ring(z=2.55, y=0.01, rx=1.24, ry_top=0.38, ry_bot=0.28, shoulder_x=0.66, chine_y=-0.02),
    ])

    # Armored nose radar cap & forward pitot/sensor probe
    add_loft(frame, [
        oct_ring(z=-4.62, y=-0.03, rx=0.045, ry_top=0.04, ry_bot=0.04),
        oct_ring(z=-4.22, y=-0.03, rx=0.15, ry_top=0.10, ry_bot=0.09),
    ])
    add_box(trim, (0.0, 0.25, -2.55), (0.20, 0.04, 1.35))
    add_box(ice, (0.0, 0.14, -3.55), (0.14, 0.035, 0.52))

    # Swept multi-section delta wings with anhedral drop & control surface seams
    add_mirrored_loft(armor, [
        hex_wing_ring(x=0.88, y=0.02, z_front=-1.55, z_back=2.36, thick=0.24),
        hex_wing_ring(x=2.05, y=-0.03, z_front=-0.22, z_back=2.24, thick=0.16),
        hex_wing_ring(x=3.46, y=-0.10, z_front=1.30, z_back=2.08, thick=0.08),
    ])
    # Leading-edge ochre tactical stripe (seated flush along swept wing leading edge!)
    add_mirrored_loft(trim, [
        [(0.96, 0.02, -1.52), (1.22, 0.02, -1.24), (1.22, 0.10, -1.10), (0.96, 0.10, -1.36)],
        [(3.28, -0.10, 1.24), (3.44, -0.10, 1.40), (3.44, -0.05, 1.50), (3.28, -0.05, 1.34)],
    ])
    # Raised wingtip vertical winglets / sensor fences
    for side in (-1.0, 1.0):
        add_box(armor, (side * 3.45, -0.02, 1.68), (0.07, 0.42, 0.88), rot_euler_rk=(0.0, 0.0, -side * 0.22))
        add_box(trim, (side * 3.49, 0.12, 1.72), (0.05, 0.10, 0.62), rot_euler_rk=(0.0, 0.0, -side * 0.22))
        # Under-wing hardpoint pylons & compact pulse blaster pods
        add_box(frame, (side * 1.95, -0.22, 0.62), (0.14, 0.22, 1.10))
        add_tube(frame, (side * 1.95, -0.34, -0.25), (side * 1.95, -0.34, 1.18), 0.12, 0.14, sides=10)
        add_tube(ceramic, (side * 1.95, -0.34, -0.92), (side * 1.95, -0.34, -0.22), 0.048, 0.065, sides=8)
        add_box(aglow, (side * 1.95, -0.34, -0.26), (0.09, 0.04, 0.06))
        # Forward cheek intakes flanking the canopy
        add_loft(armor, [
            oct_ring(z=-1.85, y=-0.03, rx=0.22, ry_top=0.14, ry_bot=0.14, x_offset=side * 0.94),
            oct_ring(z=0.35, y=0.00, rx=0.30, ry_top=0.20, ry_bot=0.18, x_offset=side * 1.24),
            oct_ring(z=1.55, y=0.00, rx=0.26, ry_top=0.18, ry_bot=0.16, x_offset=side * 1.26),
        ])
        add_box(ceramic, (side * 0.94, -0.03, -1.87), (0.30, 0.18, 0.08))
        # Aft wing trailing elevon accent strips
        add_box(frame, (side * 2.15, -0.04, 2.24), (1.35, 0.06, 0.22), rot_euler_rk=(0.0, -side * 0.08, 0.0))

    # Dorsal avionics spine + recessed heat-sink radiator vents
    add_loft(armor, [
        oct_ring(z=-0.08, y=0.47, rx=0.32, ry_top=0.19, ry_bot=0.06),
        oct_ring(z=0.68, y=0.56, rx=0.44, ry_top=0.24, ry_bot=0.08),
        oct_ring(z=2.30, y=0.42, rx=0.34, ry_top=0.16, ry_bot=0.06),
    ])
    for z_louver in (0.95, 1.22, 1.49, 1.76):
        add_box(frame, (0.0, 0.72, z_louver), (0.44, 0.05, 0.12))
    add_box(glow, (0.0, 0.69, 1.98), (0.18, 0.04, 0.34))

    # Ventral chin sensor pod & landing skids
    add_loft(frame, [
        oct_ring(z=-2.50, y=-0.34, rx=0.18, ry_top=0.10, ry_bot=0.12),
        oct_ring(z=-1.35, y=-0.38, rx=0.30, ry_top=0.13, ry_bot=0.16),
        oct_ring(z=-0.10, y=-0.30, rx=0.24, ry_top=0.10, ry_bot=0.12),
    ])
    add_tube(aglow, (0.0, -0.36, -2.56), (0.0, -0.36, -2.46), 0.075, 0.075, sides=12)

    # Multi-pane faceted armored cockpit canopy with framing ribs
    canopy_rings = [
        oct_ring(z=-2.18, y=0.28, rx=0.18, ry_top=0.09, ry_bot=0.02, top_flat=0.52),
        oct_ring(z=-1.45, y=0.42, rx=0.44, ry_top=0.20, ry_bot=0.04, top_flat=0.50),
        oct_ring(z=-0.62, y=0.49, rx=0.49, ry_top=0.22, ry_bot=0.04, top_flat=0.48),
        oct_ring(z=0.06, y=0.46, rx=0.42, ry_top=0.16, ry_bot=0.04, top_flat=0.52),
    ]
    add_loft(canopy, canopy_rings)
    _add_canopy_frame_ribs(sb, canopy_rings)

    # Canted twin tail stabilizers with ochre tips & ice strobes
    for side in (-1.0, 1.0):
        # Canted twin tail stabilizers with flush ochre upper tip caps
        fin_rings = [
            [(side * 1.18, 0.14, 0.85), (side * 1.24, 0.14, 0.85), (side * 1.26, 0.14, 2.38), (side * 1.18, 0.14, 2.38)],
            [(side * 1.50, 0.88, 1.58), (side * 1.56, 0.88, 1.58), (side * 1.56, 0.88, 2.48), (side * 1.50, 0.88, 2.48)],
        ]
        tip_rings = [
            [(side * 1.50, 0.88, 1.58), (side * 1.56, 0.88, 1.58), (side * 1.56, 0.88, 2.48), (side * 1.50, 0.88, 2.48)],
            [(side * 1.56, 1.03, 1.72), (side * 1.62, 1.03, 1.72), (side * 1.62, 1.03, 2.52), (side * 1.56, 1.03, 2.52)],
        ]
        if side < 0:
            add_loft(armor, [list(reversed(r)) for r in fin_rings])
            add_loft(trim, [list(reversed(r)) for r in tip_rings])
        else:
            add_loft(armor, fin_rings)
            add_loft(trim, tip_rings)
        add_rcs_pod(frame, aglow, (side * 0.92, -0.14, -2.10), scale=0.85)
        add_rcs_pod(frame, aglow, (side * 1.46, 0.02, 1.65), scale=0.90)

    # Twin detailed fusion engine nacelles at exact Swift anchor (±0.86, -0.02, +2.86)
    ex, ey, ez = spec.engine_exit_rk
    for side in (-1.0, 1.0):
        add_detailed_thruster(
            armor, frame, ceramic, glow,
            x=side * ex, y=ey, z_start=1.20, z_exit=ez,
            shroud_r=0.47, bell_r=0.39, sides=20, cooling_vanes=6,
        )
    # Central aft APU exhaust slit between nacelles
    add_box(frame, (0.0, 0.02, 2.58), (0.72, 0.32, 0.42))
    add_box(ceramic, (0.0, 0.02, 2.74), (0.48, 0.16, 0.18))
    _attach_nav_beacons(sb, *spec.beacon_rk)


# =============================================================================
# 2. SF-2A Viper — Heavy Combat Interceptor
# =============================================================================

def build_viper(sb: ShipBuilderContext, spec: ShipAnchorSpec) -> None:
    armor = sb.bm("armor_dark_navy")
    ti = sb.bm("armor_titanium")
    frame = sb.bm("gunmetal_frame")
    ceramic = sb.bm("nozzle_ceramic")
    trim = sb.bm("trim_vermilion")
    ice = sb.bm("trim_ice_white")
    canopy = sb.bm("canopy_glass")
    glow = sb.bm("engine_glow_cool")
    vglow = sb.bm("accent_glow_vermilion")

    # Razor needle-nose interceptor fuselage
    add_loft(armor, [
        chine_ring(z=-5.05, y=-0.03, rx=0.07, ry_top=0.05, ry_bot=0.05, shoulder_x=0.55),
        chine_ring(z=-3.55, y=-0.01, rx=0.40, ry_top=0.21, ry_bot=0.16, shoulder_x=0.56),
        chine_ring(z=-1.60, y=0.03, rx=0.84, ry_top=0.37, ry_bot=0.25, shoulder_x=0.58),
        chine_ring(z=0.90, y=0.05, rx=1.18, ry_top=0.42, ry_bot=0.28, shoulder_x=0.60),
        chine_ring(z=2.76, y=0.02, rx=1.08, ry_top=0.36, ry_bot=0.25, shoulder_x=0.64),
    ])
    # Nose rail sensor spike & vermilion kill-stripe
    add_tube(frame, (0.0, -0.03, -5.05), (0.0, -0.03, -5.45), 0.045, 0.018, sides=8)
    add_box(trim, (0.0, 0.21, -3.45), (0.20, 0.04, 1.80))
    add_box(ice, (0.0, 0.22, -2.18), (0.26, 0.035, 0.16))

    # Forward-swept aggressive combat strakes
    add_mirrored_loft(armor, [
        hex_wing_ring(x=0.80, y=-0.02, z_front=-0.70, z_back=2.12, thick=0.21),
        hex_wing_ring(x=1.95, y=-0.03, z_front=-1.18, z_back=0.85, thick=0.14),
        hex_wing_ring(x=3.14, y=-0.05, z_front=-1.78, z_back=-0.52, thick=0.08),
    ])
    # Swept aft delta stabilizers & canted vertical blades
    add_mirrored_loft(ti, [
        hex_wing_ring(x=0.92, y=0.04, z_front=1.35, z_back=2.72, thick=0.18),
        hex_wing_ring(x=2.24, y=0.16, z_front=2.04, z_back=2.84, thick=0.09),
    ])

    for side in (-1.0, 1.0):
        # Forward-strake vermilion tip caps & glowing intake vents
        add_box(trim, (side * 3.00, -0.03, -1.18), (0.30, 0.10, 1.16))
        add_box(frame, (side * 2.15, -0.02, -0.68), (0.14, 0.24, 1.12))
        add_rcs_pod(frame, vglow, (side * 0.68, -0.10, -2.70), scale=0.85)
        add_rcs_pod(frame, vglow, (side * 1.18, 0.02, 2.08), scale=0.90)

        # Twin over-wing armored railgun pods with dual fluted gunmetal barrels
        px = side * 1.38
        add_loft(ti, [
            oct_ring(z=-1.60, y=0.30, rx=0.24, ry_top=0.15, ry_bot=0.14, x_offset=px),
            oct_ring(z=-0.20, y=0.33, rx=0.32, ry_top=0.19, ry_bot=0.16, x_offset=px),
            oct_ring(z=1.38, y=0.28, rx=0.26, ry_top=0.15, ry_bot=0.14, x_offset=px),
        ])
        add_box(trim, (px, 0.49, -0.25), (0.18, 0.04, 1.25))
        add_box(vglow, (px, 0.34, -1.62), (0.28, 0.06, 0.05))
        for bx_off, length in ((-0.09, -2.95), (0.09, -2.72)):
            add_tube(frame, (px + side * bx_off, 0.30, -1.42), (px + side * bx_off, 0.30, length), 0.062, 0.048, sides=10)
            # Barrel cooling jacket ring
            add_tube(ceramic, (px + side * bx_off, 0.30, -2.25), (px + side * bx_off, 0.30, -2.02), 0.075, 0.075, sides=10)

        # Ventral knife-edge strake fin
        add_box(armor, (side * 0.92, -0.34, 1.80), (0.08, 0.42, 1.28), rot_euler_rk=(0.0, 0.0, side * 0.38))
        # Upper angled combat fin + flush tip cap
        add_box(armor, (side * 1.18, 0.56, 2.02), (0.08, 0.72, 1.22), rot_euler_rk=(0.0, 0.0, -side * 0.42))
        add_box(trim, (side * 1.31, 0.86, 2.10), (0.09, 0.14, 0.90), rot_euler_rk=(0.0, 0.0, -side * 0.42))

    # Dorsal armored spine ridge + crimson radiator slit
    add_loft(ti, [
        oct_ring(z=0.10, y=0.45, rx=0.22, ry_top=0.18, ry_bot=0.06),
        oct_ring(z=1.35, y=0.48, rx=0.26, ry_top=0.20, ry_bot=0.08),
        oct_ring(z=2.55, y=0.38, rx=0.22, ry_top=0.14, ry_bot=0.06),
    ])
    for z_v in (0.75, 1.05, 1.35, 1.65, 1.95):
        add_box(vglow, (0.0, 0.62, z_v), (0.14, 0.03, 0.10))

    # Sleek low-profile interceptor canopy
    canopy_rings = [
        oct_ring(z=-2.35, y=0.25, rx=0.14, ry_top=0.07, ry_bot=0.02, top_flat=0.50),
        oct_ring(z=-1.30, y=0.40, rx=0.42, ry_top=0.19, ry_bot=0.04, top_flat=0.46),
        oct_ring(z=-0.35, y=0.43, rx=0.40, ry_top=0.18, ry_bot=0.04, top_flat=0.48),
        oct_ring(z=0.20, y=0.40, rx=0.34, ry_top=0.12, ry_bot=0.04, top_flat=0.52),
    ]
    add_loft(canopy, canopy_rings)
    _add_canopy_frame_ribs(sb, canopy_rings)

    ex, ey, ez = spec.engine_exit_rk
    for side in (-1.0, 1.0):
        add_detailed_thruster(
            armor, frame, ceramic, glow,
            x=side * ex, y=ey, z_start=1.35, z_exit=ez,
            shroud_r=0.45, bell_r=0.37, sides=20, cooling_vanes=8,
        )
    add_box(frame, (0.0, 0.0, 2.75), (0.58, 0.28, 0.44))
    _attach_nav_beacons(sb, *spec.beacon_rk)


# =============================================================================
# 3. SF-4C Cobra — Multi-Role Cruiser
# =============================================================================

def build_cobra(sb: ShipBuilderContext, spec: ShipAnchorSpec) -> None:
    armor = sb.bm("armor_titanium")
    dk = sb.bm("armor_dark_navy")
    frame = sb.bm("gunmetal_frame")
    ceramic = sb.bm("nozzle_ceramic")
    trim = sb.bm("trim_steel_blue")
    ice = sb.bm("trim_ice_white")
    canopy = sb.bm("canopy_glass")
    glow = sb.bm("engine_glow_cool")
    aglow = sb.bm("accent_glow_ice")

    # Iconic broad faceted stealth-wedge hull (aft bulkhead stops at z=2.56 so engine bells emerge cleanly!)
    add_loft(armor, [
        chine_ring(z=-3.95, y=-0.02, rx=0.58, ry_top=0.16, ry_bot=0.14, shoulder_x=0.72),
        chine_ring(z=-2.20, y=0.02, rx=1.88, ry_top=0.38, ry_bot=0.30, shoulder_x=0.74),
        chine_ring(z=0.30, y=0.06, rx=3.12, ry_top=0.58, ry_bot=0.44, shoulder_x=0.76),
        chine_ring(z=2.12, y=0.04, rx=2.68, ry_top=0.48, ry_bot=0.38, shoulder_x=0.78),
        chine_ring(z=2.56, y=0.02, rx=2.02, ry_top=0.38, ry_bot=0.30, shoulder_x=0.80),
    ])
    # Armored sloped prow bumper & steel-blue naval chevron
    add_box(trim, (0.0, 0.16, -3.55), (1.08, 0.08, 0.42))
    add_box(frame, (0.0, -0.14, -3.86), (0.86, 0.12, 0.24))
    add_box(aglow, (0.0, -0.02, -3.96), (0.48, 0.06, 0.06))
    add_box(ice, (0.0, 0.42, -2.55), (0.58, 0.04, 0.14))

    # Outer beveled stealth wingtips + vertical winglets
    add_mirrored_loft(armor, [
        hex_wing_ring(x=2.74, y=0.02, z_front=-0.42, z_back=2.28, thick=0.36),
        hex_wing_ring(x=3.98, y=-0.04, z_front=0.92, z_back=2.08, thick=0.14),
    ])
    for side in (-1.0, 1.0):
        add_box(dk, (side * 3.96, 0.10, 1.52), (0.08, 0.50, 1.10), rot_euler_rk=(0.0, 0.0, -side * 0.25))
        add_box(trim, (side * 4.00, 0.24, 1.52), (0.05, 0.10, 0.84), rot_euler_rk=(0.0, 0.0, -side * 0.25))

        # Heavy armored cargo sponsons with clamped steel rib bands
        sx = side * 2.25
        add_loft(dk, [
            oct_ring(z=-1.68, y=-0.06, rx=0.54, ry_top=0.30, ry_bot=0.32, top_flat=0.70, x_offset=sx),
            oct_ring(z=0.32, y=-0.06, rx=0.66, ry_top=0.36, ry_bot=0.36, top_flat=0.72, x_offset=sx),
            oct_ring(z=2.22, y=-0.06, rx=0.54, ry_top=0.30, ry_bot=0.32, top_flat=0.70, x_offset=sx),
        ])
        for z_rib in (-0.95, 0.32, 1.55):
            add_box(frame, (sx, -0.06, z_rib), (1.36, 0.78, 0.15))
        add_box(trim, (sx, 0.28, 0.32), (0.48, 0.055, 2.65))
        add_rcs_pod(frame, aglow, (side * 1.98, 0.16, -1.95), scale=1.0)
        add_rcs_pod(frame, aglow, (side * 2.75, 0.08, 2.20), scale=1.0)

        # Forward recessed sensor bay & twin maneuvering thrusters
        add_box(ceramic, (side * 1.48, 0.06, -2.55), (0.50, 0.16, 0.32))
        add_box(aglow, (side * 1.48, 0.06, -2.72), (0.36, 0.05, 0.05))

    # Dorsal utility twin-barrel turret housing on armored ring
    add_tube(frame, (0.0, 0.56, 0.70), (0.0, 0.76, 0.70), 0.58, 0.46, sides=14)
    add_loft(dk, [
        oct_ring(z=0.22, y=0.84, rx=0.36, ry_top=0.14, ry_bot=0.12),
        oct_ring(z=1.18, y=0.84, rx=0.40, ry_top=0.16, ry_bot=0.12),
    ])
    for bx in (-0.18, 0.18):
        add_tube(frame, (bx, 0.84, 0.25), (bx, 0.84, -0.68), 0.062, 0.050, sides=10)
        add_tube(ceramic, (bx, 0.84, -0.78), (bx, 0.84, -0.58), 0.078, 0.068, sides=10)
    add_box(aglow, (0.0, 1.00, 0.46), (0.28, 0.05, 0.12))

    # Aft deck radiator bank & comms blade
    for z_l in (1.58, 1.82, 2.06, 2.30):
        add_box(frame, (0.0, 0.58, z_l), (1.35, 0.06, 0.12))
    add_box(frame, (0.68, 0.72, 1.92), (0.06, 0.42, 0.36))
    add_box(frame, (-0.68, 0.72, 1.92), (0.06, 0.42, 0.36))

    # Wide twin-seat armored cruiser bridge canopy
    canopy_rings = [
        oct_ring(z=-2.80, y=0.35, rx=0.56, ry_top=0.14, ry_bot=0.02, top_flat=0.72),
        oct_ring(z=-1.60, y=0.52, rx=0.88, ry_top=0.22, ry_bot=0.04, top_flat=0.72),
        oct_ring(z=-0.45, y=0.55, rx=0.84, ry_top=0.18, ry_bot=0.04, top_flat=0.74),
    ]
    add_loft(canopy, canopy_rings)
    _add_canopy_frame_ribs(sb, canopy_rings)

    ex, ey, ez = spec.engine_exit_rk
    for side in (-1.0, 1.0):
        add_detailed_thruster(
            armor, frame, ceramic, glow,
            x=side * ex, y=ey, z_start=1.65, z_exit=ez,
            shroud_r=0.56, bell_r=0.46, sides=20, cooling_vanes=8,
        )
    # Recessed twin center reaction vents emerging cleanly aft of z=2.56 bulkhead
    for vx in (-0.32, 0.32):
        add_tube(frame, (vx, 0.0, 2.35), (vx, 0.0, 2.86), 0.22, 0.20, sides=12)
        add_tube(glow, (vx, 0.0, 2.74), (vx, 0.0, 2.83), 0.14, 0.15, sides=12)
    _attach_nav_beacons(sb, *spec.beacon_rk)


# =============================================================================
# 4. SF-7T Atlas — Industrial Miner & Heavy Freighter (*The Expanse* Workhorse)
# =============================================================================

def build_atlas(sb: ShipBuilderContext, spec: ShipAnchorSpec) -> None:
    armor = sb.bm("armor_industrial")
    dk = sb.bm("armor_dark_navy")
    frame = sb.bm("gunmetal_frame")
    ceramic = sb.bm("nozzle_ceramic")
    trim = sb.bm("trim_ochre")
    haz = sb.bm("hazard_stripe")
    canopy = sb.bm("canopy_glass")
    glow = sb.bm("engine_glow_warm")
    oglow = sb.bm("accent_glow_ochre")

    # Heavy industrial central spine core
    add_loft(armor, [
        oct_ring(z=-2.45, y=0.05, rx=0.98, ry_top=0.58, ry_bot=0.52, top_flat=0.76),
        oct_ring(z=0.20, y=0.05, rx=1.16, ry_top=0.68, ry_bot=0.58, top_flat=0.76),
        oct_ring(z=2.95, y=0.05, rx=1.28, ry_top=0.70, ry_bot=0.60, top_flat=0.78),
    ])

    # Exposed space-frame cross-truss girders (Belter / Tycho engineering vibe)
    for z_beam in (-1.50, -0.25, 1.00, 2.25):
        add_box(frame, (0.0, 0.10, z_beam), (4.85, 0.22, 0.24))
        add_box(frame, (0.0, -0.28, z_beam), (4.60, 0.18, 0.20))
    # Diagonal truss cross-bracing between ore pods
    for side in (-1.0, 1.0):
        add_truss_beam(frame, (side * 1.15, 0.42, -1.50), (side * 2.35, 0.42, -0.25), 0.065)
        add_truss_beam(frame, (side * 1.15, 0.42, 1.00), (side * 2.35, 0.42, 2.25), 0.065)
        add_truss_beam(frame, (side * 1.15, -0.42, -1.50), (side * 2.35, -0.42, 1.00), 0.065)

        # Twin heavy forward mining & magnetic tractor prongs
        px = side * 1.38
        add_loft(armor, [
            oct_ring(z=-4.68, y=-0.08, rx=0.28, ry_top=0.28, ry_bot=0.28, top_flat=0.70, x_offset=px),
            oct_ring(z=-3.20, y=-0.05, rx=0.44, ry_top=0.36, ry_bot=0.36, top_flat=0.72, x_offset=px),
            oct_ring(z=-1.75, y=0.02, rx=0.58, ry_top=0.46, ry_bot=0.44, top_flat=0.74, x_offset=px),
        ])
        # Hazard-striped docking bumper cuffs
        add_box(haz, (px, 0.28, -4.18), (0.64, 0.14, 0.78))
        add_box(haz, (px, -0.38, -4.18), (0.64, 0.14, 0.78))
        # Inner magnetic tractor emitter rails
        add_box(frame, (px - side * 0.34, -0.06, -3.55), (0.14, 0.26, 2.15))
        add_box(oglow, (px - side * 0.42, -0.06, -3.65), (0.04, 0.10, 1.72))
        # Forward floodlight emitter pod
        add_box(frame, (px, 0.16, -4.68), (0.28, 0.16, 0.14))
        add_box(sb.bm("accent_glow_ice"), (px, 0.16, -4.76), (0.18, 0.08, 0.04))

        # Two modular octagonal pressurized ore pods per side (4 total)
        ox = side * 2.42
        for z_pod in (-0.75, 1.15):
            add_tube(armor, (ox, 0.02, z_pod - 0.72), (ox, 0.02, z_pod + 0.72), 0.64, 0.64, sides=8)
            add_tube(haz, (ox, 0.02, z_pod - 0.18), (ox, 0.02, z_pod + 0.18), 0.67, 0.67, sides=8)
            # Heavy reinforced end bulkheads & tie-down rings
            add_tube(dk, (ox, 0.02, z_pod - 0.80), (ox, 0.02, z_pod - 0.66), 0.60, 0.66, sides=8)
            add_tube(dk, (ox, 0.02, z_pod + 0.66), (ox, 0.02, z_pod + 0.80), 0.66, 0.60, sides=8)
            add_box(frame, (ox, 0.02, z_pod - 0.74), (1.16, 1.16, 0.11))
            add_box(frame, (ox, 0.02, z_pod + 0.74), (1.16, 1.16, 0.11))
        # Outer protective fender rail + RCS clusters
        add_box(frame, (side * 3.12, 0.02, 0.20), (0.14, 0.26, 3.82))
        add_rcs_pod(frame, oglow, (side * 3.12, 0.24, -1.35), scale=1.25)
        add_rcs_pod(frame, oglow, (side * 3.12, 0.24, 1.80), scale=1.25)

    # Lower mining crane cross-bar & ore collector mouth
    add_box(frame, (0.0, -0.34, -2.92), (2.55, 0.18, 0.30))
    add_box(haz, (0.0, -0.44, -2.92), (1.90, 0.08, 0.22))

    # Raised armored industrial bridge cab with framed panoramic visor & roof rack
    add_loft(dk, [
        oct_ring(z=-2.10, y=0.80, rx=0.78, ry_top=0.34, ry_bot=0.22, top_flat=0.80),
        oct_ring(z=-0.25, y=0.86, rx=0.90, ry_top=0.40, ry_bot=0.24, top_flat=0.82),
        oct_ring(z=0.55, y=0.82, rx=0.82, ry_top=0.32, ry_bot=0.20, top_flat=0.82),
    ])
    add_box(canopy, (0.0, 0.90, -2.12), (1.30, 0.34, 0.14))
    for mx in (-0.42, 0.0, 0.42):
        add_box(frame, (mx, 0.90, -2.18), (0.055, 0.38, 0.08))
    add_box(trim, (0.0, 1.24, -1.25), (1.38, 0.07, 0.48))
    # Bridge roof comms whip & workbeacon
    add_tube(frame, (0.58, 1.26, -0.35), (0.58, 2.08, -0.25), 0.035, 0.015, sides=6)
    add_tube(oglow, (-0.52, 1.32, -0.42), (-0.52, 1.44, -0.42), 0.075, 0.075, sides=8)

    # Dorsal utility fuel tanks
    for tx in (-0.52, 0.52):
        add_tube(armor, (tx, 0.86, 0.85), (tx, 0.86, 2.45), 0.34, 0.34, sides=10)
        add_tube(trim, (tx, 0.86, 1.45), (tx, 0.86, 1.75), 0.36, 0.36, sides=10)

    # Massive twin industrial fusion bells at exact Swift anchor (±1.48, -0.04, +3.46)
    ex, ey, ez = spec.engine_exit_rk
    for side in (-1.0, 1.0):
        add_detailed_thruster(
            armor, frame, ceramic, glow,
            x=side * ex, y=ey, z_start=1.95, z_exit=ez,
            shroud_r=0.68, bell_r=0.56, sides=22, cooling_vanes=8,
        )
    add_box(frame, (0.0, 0.02, 3.00), (1.42, 0.88, 0.62))
    _attach_nav_beacons(sb, *spec.beacon_rk, r=0.08)


# =============================================================================
# 5. SF-9X Astrolabe — Command Corvette (Flagship)
# =============================================================================

def build_astrolabe(sb: ShipBuilderContext, spec: ShipAnchorSpec) -> None:
    armor = sb.bm("armor_dark_navy")
    ti = sb.bm("armor_titanium")
    frame = sb.bm("gunmetal_frame")
    ceramic = sb.bm("nozzle_ceramic")
    champ = sb.bm("trim_champagne")
    steel = sb.bm("trim_steel_blue")
    canopy = sb.bm("canopy_glass")
    glow = sb.bm("engine_glow_cool")
    aglow = sb.bm("accent_glow_ice")

    # Multi-deck naval warship hull with sloped battleship prow
    add_loft(armor, [
        chine_ring(z=-5.35, y=-0.02, rx=0.40, ry_top=0.17, ry_bot=0.15, shoulder_x=0.72),
        chine_ring(z=-3.30, y=0.02, rx=1.28, ry_top=0.46, ry_bot=0.40, shoulder_x=0.72),
        chine_ring(z=-0.60, y=0.06, rx=1.94, ry_top=0.64, ry_bot=0.54, shoulder_x=0.74),
        chine_ring(z=2.15, y=0.06, rx=2.12, ry_top=0.68, ry_bot=0.56, shoulder_x=0.76),
        chine_ring(z=3.36, y=0.04, rx=1.86, ry_top=0.58, ry_bot=0.48, shoulder_x=0.78),
    ])

    # Swept armored flank decks & naval winglets
    add_mirrored_loft(ti, [
        hex_wing_ring(x=1.74, y=0.04, z_front=-1.52, z_back=2.82, thick=0.44),
        hex_wing_ring(x=2.76, y=0.05, z_front=0.08, z_back=2.66, thick=0.26),
        hex_wing_ring(x=3.44, y=0.08, z_front=1.10, z_back=2.42, thick=0.14),
    ])

    # Twin recessed spinal railgun channels flanking the battleship bow
    for side in (-1.0, 1.0):
        rx = side * 0.78
        add_box(frame, (rx, 0.25, -3.22), (0.28, 0.20, 3.65))
        add_box(ti, (rx + side * 0.16, 0.26, -3.16), (0.12, 0.26, 3.72))
        add_box(aglow, (rx, 0.36, -3.26), (0.07, 0.03, 3.22))
        # Champagne naval trim stripes seated flush along shoulder deck
        add_box(champ, (side * 1.88, 0.28, 0.65), (0.18, 0.06, 2.95))
        add_box(steel, (side * 2.48, 0.14, 1.25), (0.44, 0.05, 1.72))
        # Flank PDC defensive turrets
        add_tube(frame, (side * 2.38, 0.32, 0.45), (side * 2.38, 0.44, 0.45), 0.22, 0.18, sides=10)
        add_tube(frame, (side * 2.38, 0.46, 0.45), (side * 2.38, 0.46, -0.05), 0.042, 0.036, sides=8)
        # Forward & aft armored RCS clusters
        add_rcs_pod(frame, aglow, (side * 1.28, 0.04, -3.05), scale=1.15)
        add_rcs_pod(frame, aglow, (side * 2.96, 0.08, 2.25), scale=1.20)
        # Wingtip naval stabilizer blades
        add_box(armor, (side * 3.44, 0.12, 1.76), (0.08, 0.68, 1.26), rot_euler_rk=(0.0, 0.0, -side * 0.20))
        add_box(champ, (side * 3.48, 0.34, 1.82), (0.06, 0.12, 0.90), rot_euler_rk=(0.0, 0.0, -side * 0.20))

    # Tiered recessed dorsal bridge citadel + command comms mast
    add_loft(ti, [
        oct_ring(z=-0.72, y=0.78, rx=0.90, ry_top=0.32, ry_bot=0.14, top_flat=0.76),
        oct_ring(z=0.55, y=0.94, rx=0.98, ry_top=0.38, ry_bot=0.18, top_flat=0.76),
        oct_ring(z=2.12, y=0.88, rx=0.84, ry_top=0.32, ry_bot=0.16, top_flat=0.78),
    ])
    # Armored observation bridge viewport with structural mullions
    add_box(canopy, (0.0, 0.98, -0.52), (1.42, 0.24, 0.42))
    for mx in (-0.46, 0.0, 0.46):
        add_box(frame, (mx, 0.98, -0.74), (0.055, 0.26, 0.07))
    add_box(champ, (0.0, 1.28, 0.65), (0.68, 0.06, 1.72))
    # Command sensor mast + cross-arm dipole array
    add_box(frame, (0.0, 1.56, 1.15), (0.10, 0.66, 0.86))
    add_box(frame, (0.0, 1.78, 1.22), (0.92, 0.055, 0.075))
    add_tube(frame, (0.0, 1.88, 1.18), (0.0, 2.38, 1.28), 0.032, 0.014, sides=6)
    add_box(aglow, (0.0, 1.88, 1.25), (0.14, 0.07, 0.20))

    # Prominent ventral naval keel fin + bottom docking bay recess
    add_loft(armor, [
        [(-0.14, -0.50, -1.25), (0.14, -0.50, -1.25), (0.16, -0.76, -1.00), (-0.16, -0.76, -1.00)],
        [(-0.10, -0.56, 0.85), (0.10, -0.56, 0.85), (0.12, -1.28, 1.05), (-0.12, -1.28, 1.05)],
        [(-0.09, -0.54, 2.65), (0.09, -0.54, 2.65), (0.10, -1.10, 2.75), (-0.10, -1.10, 2.75)],
    ])
    add_box(champ, (0.0, -1.22, 1.38), (0.20, 0.07, 2.15))

    # Twin main fusion bells at exact Swift anchor (±1.24, +0.02, +3.66) + center auxiliary thruster
    ex, ey, ez = spec.engine_exit_rk
    for side in (-1.0, 1.0):
        add_detailed_thruster(
            armor, frame, ceramic, glow,
            x=side * ex, y=ey, z_start=1.95, z_exit=ez,
            shroud_r=0.66, bell_r=0.54, sides=22, cooling_vanes=8,
        )
    add_detailed_thruster(
        ti, frame, ceramic, glow,
        x=0.0, y=0.06, z_start=2.45, z_exit=3.54,
        shroud_r=0.40, bell_r=0.33, sides=16, cooling_vanes=6,
    )
    _attach_nav_beacons(sb, *spec.beacon_rk, r=0.075)


BUILDERS = {
    "ship_kestrel": build_kestrel,
    "ship_viper": build_viper,
    "ship_cobra": build_cobra,
    "ship_atlas": build_atlas,
    "ship_astrolabe": build_astrolabe,
}


# =============================================================================
# Studio Lighting & Render Harness
# =============================================================================

def _setup_studio_scene(objs: List[bpy.types.Object]) -> Tuple[bpy.types.Object, Vector, float]:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.025
    try:
        scene.cycles.use_denoising = False
    except Exception:
        pass
    scene.cycles.samples = 56
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.cycles.sample_clamp_indirect = 3.0

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.35

    # Deep dark space-studio backdrop with subtle steel gradient
    world = bpy.data.worlds.new("StarfallStudio")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.014, 0.020, 0.032, 1.0)
    bg.inputs["Strength"].default_value = 0.9
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Compute combined world bounding box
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
    radius = (maxs - mins).length * 0.5

    # Subtle dark brushed hangar turntable pedestal beneath ship for grounded scale/reflections
    ped_bm = bmesh.new()
    ped_z = mins.z - 0.55
    bmesh.ops.create_cone(
        ped_bm, cap_ends=True, cap_tris=False, segments=64,
        radius1=radius * 1.45, radius2=radius * 1.45, depth=0.06,
        matrix=Matrix.Translation((center.x, center.y, ped_z)),
    )
    ped_mesh = bpy.data.meshes.new("StudioFloor")
    ped_bm.to_mesh(ped_mesh)
    ped_bm.free()
    ped_obj = bpy.data.objects.new("StudioFloor", ped_mesh)
    ped_mat = bpy.data.materials.new("StudioFloorMat")
    if ped_mat.node_tree is None:
        ped_mat.use_nodes = True
    bsdf = ped_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.020, 0.026, 0.036, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.68
    bsdf.inputs["Roughness"].default_value = 0.48
    ped_obj.data.materials.append(ped_mat)
    scene.collection.objects.link(ped_obj)

    def add_area(name, loc_rk, energy, size, color):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        lo.location = rk(*loc_rk)
        direction = center - lo.location
        lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lo)

    # 3-point hard-space cinematic rig (Key warm-white, Rim cool steel-blue, Soft under-fill)
    add_area("KeyLight", (9.5, 7.5, -8.5), energy=2200.0, size=6.5, color=(1.0, 0.96, 0.90))
    add_area("RimLight", (-9.0, 4.8, 9.0), energy=1750.0, size=5.5, color=(0.56, 0.76, 1.0))
    add_area("SideFill", (-8.5, 2.2, -5.0), energy=520.0, size=7.0, color=(0.74, 0.84, 0.96))
    add_area("BellyKick", (0.0, -4.5, 1.5), energy=320.0, size=6.5, color=(0.68, 0.80, 0.96))

    # Camera
    cam_data = bpy.data.cameras.new("StudioCam")
    cam_data.lens = 48.0
    cam_obj = bpy.data.objects.new("StudioCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    return cam_obj, center, radius


def _aim_and_render(cam_obj: bpy.types.Object, loc_rk: Tuple[float, float, float], target: Vector, out_path: Path) -> None:
    cam_obj.location = rk(*loc_rk)
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)


def _count_tris(objs: List[bpy.types.Object]) -> int:
    deps = bpy.context.evaluated_depsgraph_get()
    total = 0
    for obj in objs:
        ev = obj.evaluated_get(deps)
        mesh = ev.to_mesh()
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        ev.to_mesh_clear()
    return total


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    render_dir = Path(argv[0]) if argv else (REPO_ROOT / "Scripts" / "blender_assets" / "_renders")
    selected = argv[1:] if len(argv) > 1 else list(SHIP_SPECS.keys())
    render_dir.mkdir(parents=True, exist_ok=True)
    MODELS_DIR.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    tex_paths = generate_ship_textures(str(TEX_CACHE_DIR), res=1024)

    report_path = SCRIPT_DIR / "build_report.json"
    report = json.loads(report_path.read_text(encoding="utf-8")) if report_path.is_file() else {}

    for name in selected:
        spec = SHIP_SPECS[name]
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = build_material_library(tex_paths)
        ship_col = ensure_collection(name)

        sb = ShipBuilderContext(name)
        BUILDERS[name](sb, spec)
        objs = sb.finalize_all(mats, ship_col)
        tris = _count_tris(objs)

        # Export RealityKit-ready USDZ (only ship objects, zero studio lights/floor!)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objs:
            obj.select_set(True)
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

        # Studio render: 3/4 Front Hero + 3/4 Rear Engine View
        cam_obj, center, radius = _setup_studio_scene(objs)
        dist = max(9.6, radius * 2.55)
        hero_path = render_dir / f"{name}_hero.png"
        rear_path = render_dir / f"{name}_rear.png"
        _aim_and_render(cam_obj, (dist * 0.72, dist * 0.34, -dist * 0.78), center, hero_path)
        _aim_and_render(cam_obj, (-dist * 0.68, dist * 0.30, dist * 0.80), center, rear_path)

        size_bytes = usdz_path.stat().st_size
        report[name] = {
            "display_name": spec.display_name,
            "role": spec.role,
            "tris": tris,
            "size_bytes": size_bytes,
            "engine_exit_rk": list(spec.engine_exit_rk),
            "hero_render": str(hero_path),
            "rear_render": str(rear_path),
        }
        print(f"[BUILT] {name}: {tris} tris, {size_bytes / 1024.0:.1f} KB -> {usdz_path.name}")

    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
