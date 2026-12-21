"""Exact RealityKit metric anchors and budgets for Starfall Blender hero assets.

Coordinate contract (RealityKit / USDZ exported space):
  +X = starboard (right wing)
  -X = port (left wing)
  +Y = dorsal (up)
  -Y = ventral (belly)
  -Z = forward (nose)
  +Z = aft (engines)

Blender modeling space uses standard Z-up, -Y-forward:
  (x_b, y_b, z_b) = (x_rk, z_rk, y_rk) -> verified against Blender 5.3 usd_export.
"""

from dataclasses import dataclass
from typing import Dict, Tuple


@dataclass(frozen=True)
class ShipAnchorSpec:
    asset_name: str
    display_name: str
    role: str
    hull_id: str
    # RealityKit engine nozzle rear exit coordinates (+X starboard; -X mirrored)
    engine_exit_rk: Tuple[float, float, float]
    beacon_rk: Tuple[float, float, float]
    target_tris_min: int
    target_tris_max: int
    max_file_bytes: int = 1_500_000


SHIP_SPECS: Dict[str, ShipAnchorSpec] = {
    "ship_kestrel": ShipAnchorSpec(
        asset_name="ship_kestrel",
        display_name="SF-1V Kestrel",
        role="Light Multi-Role Scout",
        hull_id="sf1v_kestrel",
        engine_exit_rk=(0.86, -0.02, 2.86),
        beacon_rk=(3.52, -0.11, 1.72),
        target_tris_min=3_500,
        target_tris_max=7_500,
    ),
    "ship_viper": ShipAnchorSpec(
        asset_name="ship_viper",
        display_name="SF-2A Viper",
        role="Heavy Combat Interceptor",
        hull_id="sf2a_viper",
        engine_exit_rk=(0.74, 0.00, 3.04),
        beacon_rk=(3.14, -0.05, -1.10),
        target_tris_min=3_500,
        target_tris_max=7_500,
    ),
    "ship_cobra": ShipAnchorSpec(
        asset_name="ship_cobra",
        display_name="SF-4C Cobra",
        role="Multi-Role Cruiser",
        hull_id="sf4c_cobra",
        engine_exit_rk=(1.12, 0.00, 3.00),
        beacon_rk=(4.00, -0.04, 1.55),
        target_tris_min=3_500,
        target_tris_max=7_500,
    ),
    "ship_atlas": ShipAnchorSpec(
        asset_name="ship_atlas",
        display_name="SF-7T Atlas",
        role="Industrial Miner & Heavy Freighter",
        hull_id="sf7t_atlas",
        engine_exit_rk=(1.48, -0.04, 3.46),
        beacon_rk=(3.14, 0.14, 0.20),
        target_tris_min=3_500,
        target_tris_max=7_500,
    ),
    "ship_astrolabe": ShipAnchorSpec(
        asset_name="ship_astrolabe",
        display_name="SF-9X Astrolabe",
        role="Command Corvette",
        hull_id="sf9x_astrolabe",
        engine_exit_rk=(1.24, 0.02, 3.66),
        beacon_rk=(3.44, 0.08, 1.75),
        target_tris_min=3_500,
        target_tris_max=7_500,
    ),
}
