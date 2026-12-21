"""Deterministic NumPy PBR texture generators for Starfall world & planetary assets.

Uses 3D unit-sphere coordinates for all planetary equirectangular maps so there are
zero polar pinch artifacts and zero longitudinal seam lines. Writes crisp PNGs into
`Scripts/blender_assets/_tex_cache/` for packing into USDZ exports.
"""

import os
from typing import Dict
import numpy as np
import bpy

from starfall_textures import _fbm, _height_to_normal, _save_png, _value_noise


def _hash3d(ix: np.ndarray, iy: np.ndarray, iz: np.ndarray, seed: int) -> np.ndarray:
    n = (
        ix.astype(np.int64) * 374761393
        + iy.astype(np.int64) * 668265263
        + iz.astype(np.int64) * 2147483647
        + seed * 1442695041
    )
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return ((n & 0xFFFFFF).astype(np.float32)) / float(0xFFFFFF)


def _noise3d(x: np.ndarray, y: np.ndarray, z: np.ndarray, seed: int) -> np.ndarray:
    ix = np.floor(x).astype(np.int64)
    iy = np.floor(y).astype(np.int64)
    iz = np.floor(z).astype(np.int64)
    fx = (x - ix).astype(np.float32)
    fy = (y - iy).astype(np.float32)
    fz = (z - iz).astype(np.float32)
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    uz = fz * fz * (3.0 - 2.0 * fz)

    def c(dx, dy, dz):
        return _hash3d(ix + dx, iy + dy, iz + dz, seed)

    x00 = c(0, 0, 0) * (1 - ux) + c(1, 0, 0) * ux
    x10 = c(0, 1, 0) * (1 - ux) + c(1, 1, 0) * ux
    x01 = c(0, 0, 1) * (1 - ux) + c(1, 0, 1) * ux
    x11 = c(0, 1, 1) * (1 - ux) + c(1, 1, 1) * ux
    y0 = x00 * (1 - uy) + x10 * uy
    y1 = x01 * (1 - uy) + x11 * uy
    return y0 * (1 - uz) + y1 * uz


def _fbm3d(x: np.ndarray, y: np.ndarray, z: np.ndarray, seed: int, octaves: int = 5, base_freq: float = 2.4) -> np.ndarray:
    acc = np.zeros_like(x, dtype=np.float32)
    amp = 0.5
    freq = base_freq
    norm = 0.0
    for o in range(octaves):
        acc += amp * _noise3d(x * freq, y * freq, z * freq, seed + o * 53)
        norm += amp
        amp *= 0.5
        freq *= 2.03
    return acc / max(norm, 1e-5)


def _sphere_coords(w: int, h: int):
    u = (np.arange(w, dtype=np.float32) + 0.5) / w
    v = (np.arange(h, dtype=np.float32) + 0.5) / h
    uu, vv = np.meshgrid(u, v)
    lon = uu * (2.0 * np.pi)
    lat = (0.5 - vv) * np.pi
    clat = np.cos(lat)
    sx = clat * np.cos(lon)
    sy = np.sin(lat)
    sz = clat * np.sin(lon)
    return sx, sy, sz, lat, lon


def _save_rgba_png(path: str, rgba: np.ndarray, colorspace: str = "sRGB") -> str:
    h, w = rgba.shape[:2]
    data = np.flipud(np.clip(rgba, 0.0, 1.0)).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=True)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(data.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


def _mix(a: np.ndarray, b: np.ndarray, t: np.ndarray) -> np.ndarray:
    return a * (1.0 - t) + b * t


def _add_craters(height: np.ndarray, albedo: np.ndarray, sx: np.ndarray, sy: np.ndarray, sz: np.ndarray, count: int, seed: int, min_r: float, max_r: float, dark_tint: float = 0.25):
    rng = np.random.default_rng(seed)
    for _ in range(count):
        # Uniform random unit direction
        z = float(rng.uniform(-1.0, 1.0))
        phi = float(rng.uniform(0.0, 2.0 * np.pi))
        rr = np.sqrt(max(0.0, 1.0 - z * z))
        cx, cy, cz = rr * np.cos(phi), z, rr * np.sin(phi)
        rad = float(rng.uniform(min_r, max_r))
        dot = np.clip(sx * cx + sy * cy + sz * cz, -1.0, 1.0)
        ang = np.arccos(dot)
        mask = ang < rad * 1.45
        if not np.any(mask):
            continue
        t = ang[mask] / rad
        bowl = np.clip(1.0 - t * t, 0.0, 1.0)
        rim = np.exp(-((t - 1.02) ** 2) / 0.055)
        depth = 0.28 * np.sqrt(rad)
        height[mask] = np.clip(height[mask] - bowl * depth + rim * depth * 0.42, 0.0, 1.0)
        # Subtle crater floor darkening & bright ejecta rim
        factor = 1.0 - bowl * dark_tint + rim * (dark_tint * 0.65)
        albedo[mask] = np.clip(albedo[mask] * factor[:, None], 0.0, 1.0)


def generate_world_textures(cache_dir: str) -> Dict[str, str]:
    os.makedirs(cache_dir, exist_ok=True)
    paths: Dict[str, str] = {}

    # 1. Station multi-deck habitat windows (512x256)
    res_w, res_h = 512, 256
    rng = np.random.default_rng(2049)
    win_alb = np.full((res_h, res_w, 3), [0.05, 0.06, 0.08], dtype=np.float32)
    win_em = np.zeros((res_h, res_w, 3), dtype=np.float32)
    for row in range(6):
        y0 = 18 + row * 40
        y1 = y0 + 16
        for col in range(32):
            x0 = 4 + col * 16
            x1 = x0 + 10
            roll = float(rng.random())
            if roll < 0.36:
                c = np.array([1.0, 0.84, 0.56], dtype=np.float32) * float(rng.uniform(0.65, 1.0))
                win_alb[y0:y1, x0:x1] = c
                win_em[y0:y1, x0:x1] = c
            elif roll < 0.52:
                c = np.array([0.64, 0.82, 0.98], dtype=np.float32) * float(rng.uniform(0.55, 0.90))
                win_alb[y0:y1, x0:x1] = c
                win_em[y0:y1, x0:x1] = c
    paths["station_win_albedo"] = _save_png(os.path.join(cache_dir, "station_win_albedo.png"), win_alb, "sRGB")
    paths["station_win_emissive"] = _save_png(os.path.join(cache_dir, "station_win_emissive.png"), win_em, "sRGB")

    # 2. Solar photovoltaic array grid (512x512)
    sres = 512
    yy, xx = np.mgrid[0:sres, 0:sres]
    cell_x = xx % 64
    cell_y = yy % 32
    border = (cell_x < 3) | (cell_y < 3)
    busbar = (xx % 16 == 0) & (~border)
    cell_var = _value_noise(sres, 16, 404)
    sol_alb = np.stack([
        0.04 + cell_var * 0.03,
        0.08 + cell_var * 0.05,
        0.22 + cell_var * 0.10,
    ], axis=-1).astype(np.float32)
    silver = np.array([0.74, 0.80, 0.88], dtype=np.float32)
    frame_c = np.array([0.16, 0.19, 0.23], dtype=np.float32)
    sol_alb[busbar] = silver
    sol_alb[border] = frame_c
    sol_h = np.where(border, 0.72, np.where(busbar, 0.60, 0.45)).astype(np.float32)
    sol_met = np.where(border | busbar, 0.88, 0.35).astype(np.float32)
    sol_rgh = np.where(border, 0.42, np.where(busbar, 0.25, 0.14)).astype(np.float32)
    paths["solar_albedo"] = _save_png(os.path.join(cache_dir, "solar_albedo.png"), sol_alb, "sRGB")
    paths["solar_metallic"] = _save_png(os.path.join(cache_dir, "solar_metallic.png"), sol_met, "Non-Color")
    paths["solar_roughness"] = _save_png(os.path.join(cache_dir, "solar_roughness.png"), sol_rgh, "Non-Color")
    paths["solar_normal"] = _save_png(os.path.join(cache_dir, "solar_normal.png"), _height_to_normal(sol_h, 2.8), "Non-Color")

    # 3. Asteroid basalt rock (512x512)
    rres = 512
    rn1 = _fbm(rres, 111, octaves=5)
    rn2 = _fbm(rres, 222, octaves=4)
    ridge = 1.0 - np.abs(rn2 * 2.0 - 1.0)
    rock_h = np.clip(rn1 * 0.68 + ridge * 0.32, 0.0, 1.0)
    rock_alb = np.stack([
        0.16 + rock_h * 0.18,
        0.15 + rock_h * 0.16,
        0.14 + rock_h * 0.14,
    ], axis=-1).astype(np.float32)
    rock_rgh = np.clip(0.82 + (1.0 - rock_h) * 0.15, 0.78, 0.98)
    paths["rock_albedo"] = _save_png(os.path.join(cache_dir, "rock_albedo.png"), rock_alb, "sRGB")
    paths["rock_roughness"] = _save_png(os.path.join(cache_dir, "rock_roughness.png"), rock_rgh, "Non-Color")
    paths["rock_normal"] = _save_png(os.path.join(cache_dir, "rock_normal.png"), _height_to_normal(rock_h, 5.2), "Non-Color")

    # 4. Hero Planet Textures (1024x512 equirectangular, zero polar seams!)
    pw, ph = 1024, 512
    sx, sy, sz, lat, lon = _sphere_coords(pw, ph)
    abs_lat = np.abs(sy)

    # 4a. TERRAN WORLD (Earth-like continents, ocean specular, clouds, night city lights)
    elev = _fbm3d(sx, sy, sz, seed=71, octaves=6, base_freq=2.3)
    moist = _fbm3d(sx, sy, sz, seed=193, octaves=4, base_freq=3.1)
    sea_level = 0.515
    is_land = elev > sea_level
    t_land = np.clip((elev - sea_level) / 0.30, 0.0, 1.0)
    t_sea = np.clip(elev / sea_level, 0.0, 1.0)

    ocean_deep = np.array([0.02, 0.08, 0.22], dtype=np.float32)
    ocean_shallow = np.array([0.05, 0.24, 0.42], dtype=np.float32)
    sea_col = _mix(ocean_deep, ocean_shallow, (t_sea ** 3.2)[:, :, None])

    forest = np.array([0.10, 0.25, 0.12], dtype=np.float32)
    desert = np.array([0.56, 0.46, 0.30], dtype=np.float32)
    alpine = np.array([0.48, 0.46, 0.44], dtype=np.float32)
    ice = np.array([0.90, 0.94, 0.97], dtype=np.float32)
    biome = _mix(desert, forest, np.clip((moist - 0.35) * 3.0, 0.0, 1.0)[:, :, None])
    biome = _mix(biome, alpine, np.clip((t_land - 0.52) * 3.2, 0.0, 1.0)[:, :, None])
    polar = np.clip((abs_lat - 0.78 + (elev - 0.5) * 0.18) * 8.0, 0.0, 1.0)

    terran_alb = np.where(is_land[:, :, None], biome, sea_col)
    terran_alb = _mix(terran_alb, ice, polar[:, :, None])
    terran_rgh = np.where(is_land, np.clip(0.76 + t_land * 0.18, 0.72, 0.95), 0.18).astype(np.float32)
    terran_rgh = np.where(polar > 0.5, 0.55, terran_rgh).astype(np.float32)
    terran_h = np.where(is_land, 0.5 + (elev - sea_level) * 1.4, 0.48).astype(np.float32)

    # Subtle coastal city-light clusters on temperate land
    coast_band = is_land & (elev < sea_level + 0.065) & (abs_lat < 0.72)
    city_n = _fbm3d(sx, sy, sz, seed=557, octaves=4, base_freq=14.0)
    city_mask = coast_band & (city_n > 0.56)
    city_em = np.zeros((ph, pw, 3), dtype=np.float32)
    city_em[city_mask] = np.array([1.0, 0.76, 0.42], dtype=np.float32) * ((city_n[city_mask] - 0.56) * 4.5)[:, None]

    # Swirling atmospheric cloud layer (RGBA PNG)
    swirl = _fbm3d(sx + 0.25 * np.sin(lat * 5.0), sy, sz + 0.25 * np.cos(lon * 3.0), seed=311, octaves=5, base_freq=2.8)
    cloud_a = np.clip((swirl - 0.50) * 3.4, 0.0, 0.92).astype(np.float32)
    cloud_rgba = np.ones((ph, pw, 4), dtype=np.float32)
    cloud_rgba[:, :, :3] = np.stack([0.94, 0.96, 0.99], axis=-1)
    cloud_rgba[:, :, 3] = cloud_a

    paths["terran_albedo"] = _save_png(os.path.join(cache_dir, "planet_terran_albedo.png"), terran_alb, "sRGB")
    paths["terran_roughness"] = _save_png(os.path.join(cache_dir, "planet_terran_roughness.png"), terran_rgh, "Non-Color")
    paths["terran_normal"] = _save_png(os.path.join(cache_dir, "planet_terran_normal.png"), _height_to_normal(terran_h, 3.6), "Non-Color")
    paths["terran_emissive"] = _save_png(os.path.join(cache_dir, "planet_terran_emissive.png"), city_em, "sRGB")
    paths["terran_clouds"] = _save_rgba_png(os.path.join(cache_dir, "planet_terran_clouds.png"), cloud_rgba, "sRGB")

    # 4b. RINGED GAS GIANT (turbulent zonal bands + storm eye + multi-band Cassini rings)
    turb = _fbm3d(sx, sy * 2.2, sz, seed=409, octaves=5, base_freq=2.9)
    band_coord = sy * 11.5 + (turb - 0.5) * 1.45
    b1 = 0.5 + 0.5 * np.sin(band_coord * 1.65)
    b2 = 0.5 + 0.5 * np.cos(band_coord * 3.1 + turb * 2.4)
    c_cream = np.array([0.84, 0.75, 0.60], dtype=np.float32)
    c_ochre = np.array([0.66, 0.44, 0.24], dtype=np.float32)
    c_slate = np.array([0.28, 0.36, 0.48], dtype=np.float32)
    gas_alb = _mix(c_ochre, c_cream, b1[:, :, None])
    gas_alb = _mix(gas_alb, c_slate, (b2 * 0.42 + np.clip(abs_lat - 0.62, 0.0, 1.0) * 0.9)[:, :, None])
    # Subtle anticyclonic storm oval
    ov_d = ((lon - 2.3) / 0.22) ** 2 + ((lat + 0.28) / 0.09) ** 2
    ov_mask = np.clip(1.0 - ov_d, 0.0, 1.0)
    gas_alb = _mix(gas_alb, np.array([0.78, 0.34, 0.18], dtype=np.float32), (ov_mask ** 1.4)[:, :, None])
    paths["gas_albedo"] = _save_png(os.path.join(cache_dir, "planet_gas_albedo.png"), gas_alb, "sRGB")

    # Concentric multi-band ring RGBA texture (U = radial inner->outer 0..1, V = azimuthal)
    rw, rh = 512, 64
    ru = np.linspace(0.0, 1.0, rw, dtype=np.float32)[None, :]
    fine = 0.5 + 0.5 * np.sin(ru * 170.0) * 0.4 + 0.5 * np.cos(ru * 68.0) * 0.35 + 0.25 * np.sin(ru * 320.0)
    ring_a = np.clip(0.32 + fine * 0.58, 0.0, 0.95)
    # Taper inner/outer edges + crisp Cassini & Encke divisions
    ring_a *= np.clip(ru * 14.0, 0.0, 1.0) * np.clip((1.0 - ru) * 14.0, 0.0, 1.0)
    ring_a *= np.where((ru > 0.56) & (ru < 0.63), 0.06, 1.0)
    ring_a *= np.where((ru > 0.84) & (ru < 0.87), 0.12, 1.0)
    ring_a = np.broadcast_to(ring_a, (rh, rw)).copy()
    r_inner = np.array([0.52, 0.48, 0.44], dtype=np.float32)
    r_mid = np.array([0.86, 0.80, 0.68], dtype=np.float32)
    r_ice = np.array([0.72, 0.78, 0.86], dtype=np.float32)
    ring_rgb = _mix(r_inner, r_mid, np.clip(ru * 1.6, 0.0, 1.0)[:, :, None])
    ring_rgb = _mix(ring_rgb, r_ice, np.clip((ru - 0.58) * 2.5, 0.0, 1.0)[:, :, None])
    ring_rgb = np.broadcast_to(ring_rgb, (rh, rw, 3)).copy()
    ring_rgba = np.concatenate([ring_rgb, ring_a[:, :, None]], axis=-1)
    paths["ring_rgba"] = _save_rgba_png(os.path.join(cache_dir, "planet_ring_rgba.png"), ring_rgba, "sRGB")

    # 4c. VOLCANIC WORLD (charred basalt crust + crisp glowing molten magma tectonic cracks)
    v_n1 = _fbm3d(sx, sy, sz, seed=601, octaves=5, base_freq=2.8)
    v_n2 = _fbm3d(sx, sy, sz, seed=709, octaves=5, base_freq=5.8)
    rift = 1.0 - np.abs(v_n2 * 2.0 - 1.0)
    magma = np.clip((rift - 0.89) / 0.10, 0.0, 1.0) ** 1.6
    magma_hot = np.clip((rift - 0.955) / 0.04, 0.0, 1.0)
    vol_alb = np.stack([
        0.07 + v_n1 * 0.12,
        0.06 + v_n1 * 0.09,
        0.055 + v_n1 * 0.08,
    ], axis=-1).astype(np.float32)
    vol_em = (
        np.array([1.0, 0.24, 0.05], dtype=np.float32) * magma[:, :, None]
        + np.array([1.0, 0.72, 0.22], dtype=np.float32) * magma_hot[:, :, None]
    )
    vol_h = np.clip(v_n1 * 0.75 + (1.0 - magma) * 0.25, 0.0, 1.0)
    vol_rgh = np.clip(0.84 - magma * 0.35, 0.45, 0.96).astype(np.float32)
    paths["volcanic_albedo"] = _save_png(os.path.join(cache_dir, "planet_volcanic_albedo.png"), vol_alb, "sRGB")
    paths["volcanic_emissive"] = _save_png(os.path.join(cache_dir, "planet_volcanic_emissive.png"), np.clip(vol_em, 0.0, 1.0), "sRGB")
    paths["volcanic_normal"] = _save_png(os.path.join(cache_dir, "planet_volcanic_normal.png"), _height_to_normal(vol_h, 4.8), "Non-Color")
    paths["volcanic_roughness"] = _save_png(os.path.join(cache_dir, "planet_volcanic_roughness.png"), vol_rgh, "Non-Color")

    # 4d. CRATERED MOON (Maria dark basins + multi-scale overlapping impact craters)
    maria = _fbm3d(sx, sy, sz, seed=821, octaves=5, base_freq=2.0)
    fine_reg = _fbm3d(sx, sy, sz, seed=941, octaves=4, base_freq=9.0)
    m_base = 0.26 + maria * 0.28 + (fine_reg - 0.5) * 0.08
    moon_alb = np.stack([m_base * 0.98, m_base * 0.99, m_base * 1.02], axis=-1).astype(np.float32)
    moon_h = np.clip(maria * 0.45 + fine_reg * 0.20 + 0.22, 0.0, 1.0).astype(np.float32)
    _add_craters(moon_h, moon_alb, sx, sy, sz, count=42, seed=1337, min_r=0.06, max_r=0.22, dark_tint=0.22)
    _add_craters(moon_h, moon_alb, sx, sy, sz, count=95, seed=2449, min_r=0.025, max_r=0.075, dark_tint=0.16)
    paths["moon_albedo"] = _save_png(os.path.join(cache_dir, "planet_moon_albedo.png"), moon_alb, "sRGB")
    paths["moon_normal"] = _save_png(os.path.join(cache_dir, "planet_moon_normal.png"), _height_to_normal(moon_h, 4.5), "Non-Color")

    return paths
