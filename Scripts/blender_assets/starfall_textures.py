"""Deterministic NumPy PBR texture generator for Starfall aerospace assets.

Generates crisp tileable 1024x1024 panel-line albedo, metallic, roughness, normal,
and industrial hazard PNG maps into `_tex_cache/` for packing into USDZ exports.
Uses Blender's bundled NumPy and bpy.data.images (zero external pip dependencies).
"""

import os
from typing import Dict
import numpy as np
import bpy


def _hash2d(ix: np.ndarray, iy: np.ndarray, seed: int) -> np.ndarray:
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 1442695041)
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return ((n & 0xFFFFFF).astype(np.float32)) / float(0xFFFFFF)


def _value_noise(res: int, freq: int, seed: int) -> np.ndarray:
    coords = np.linspace(0.0, float(freq), res, endpoint=False, dtype=np.float32)
    gx, gy = np.meshgrid(coords, coords)
    ix = np.floor(gx).astype(np.int64)
    iy = np.floor(gy).astype(np.int64)
    fx = gx - ix
    fy = gy - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    ix0 = ix % freq
    iy0 = iy % freq
    ix1 = (ix + 1) % freq
    iy1 = (iy + 1) % freq

    v00 = _hash2d(ix0, iy0, seed)
    v10 = _hash2d(ix1, iy0, seed)
    v01 = _hash2d(ix0, iy1, seed)
    v11 = _hash2d(ix1, iy1, seed)
    return (v00 * (1 - ux) + v10 * ux) * (1 - uy) + (v01 * (1 - ux) + v11 * ux) * uy


def _fbm(res: int, seed: int, octaves: int = 4) -> np.ndarray:
    acc = np.zeros((res, res), dtype=np.float32)
    amp = 0.5
    norm = 0.0
    for o in range(octaves):
        freq = 4 * (2 ** o)
        acc += amp * _value_noise(res, freq, seed + o * 31)
        norm += amp
        amp *= 0.5
    return acc / max(norm, 1e-5)


def _build_panel_height_and_id(res: int, seed: int = 42):
    """Subdivided rectilinear hull plate layout with beveled seams & corner rivets."""
    rng = np.random.default_rng(seed)
    height = np.ones((res, res), dtype=np.float32) * 0.72
    panel_id = np.zeros((res, res), dtype=np.float32)
    seam_mask = np.zeros((res, res), dtype=np.float32)
    rivet_mask = np.zeros((res, res), dtype=np.float32)

    # Hierarchical BSP-like grid plates (guaranteed seamless across edges)
    rows = [0, 96, 224, 384, 512, 640, 768, 896, res]
    cols_sets = [
        [0, 192, 448, 704, 896, res],
        [0, 128, 320, 576, 832, res],
        [0, 256, 512, 768, res],
        [0, 160, 384, 640, 864, res],
    ]

    for r_idx in range(len(rows) - 1):
        y0, y1 = rows[r_idx], rows[r_idx + 1]
        cols = cols_sets[r_idx % len(cols_sets)]
        for c_idx in range(len(cols) - 1):
            x0, x1 = cols[c_idx], cols[c_idx + 1]
            # Subtle per-plate elevation & tone variation
            plate_tone = float(rng.uniform(0.0, 1.0))
            plate_h = float(rng.uniform(0.68, 0.84))
            panel_id[y0:y1, x0:x1] = plate_tone
            height[y0:y1, x0:x1] = plate_h

            # Recessed outer seam & chamfer bevel
            seam_w = 4
            bevel_w = 10
            sub_h = height[y0:y1, x0:x1]
            hh, ww = sub_h.shape
            yy, xx = np.mgrid[0:hh, 0:ww]
            edge_dist = np.minimum(np.minimum(xx, ww - 1 - xx), np.minimum(yy, hh - 1 - yy))

            seam = edge_dist < seam_w
            bevel = (edge_dist >= seam_w) & (edge_dist < bevel_w)
            sub_h[seam] = 0.10
            seam_mask[y0:y1, x0:x1][seam] = 1.0
            if np.any(bevel):
                t = (edge_dist[bevel] - seam_w) / float(bevel_w - seam_w)
                sub_h[bevel] = 0.18 + (plate_h - 0.18) * t

            # Corner and mid-edge fastener rivets
            if hh > 48 and ww > 48:
                rivet_pts = [
                    (14, 14), (14, ww - 15), (hh - 15, 14), (hh - 15, ww - 15),
                ]
                if ww > 140:
                    rivet_pts.extend([(14, ww // 2), (hh - 15, ww // 2)])
                if hh > 140:
                    rivet_pts.extend([(hh // 2, 14), (hh // 2, ww - 15)])
                for ry, rx in rivet_pts:
                    ry0, ry1 = max(0, ry - 4), min(hh, ry + 5)
                    rx0, rx1 = max(0, rx - 4), min(ww, rx + 5)
                    dy = (np.arange(ry0, ry1)[:, None] - ry).astype(np.float32)
                    dx = (np.arange(rx0, rx1)[None, :] - rx).astype(np.float32)
                    d = np.sqrt(dx * dx + dy * dy)
                    ring = d <= 3.2
                    sub_h[ry0:ry1, rx0:rx1][ring] = np.clip(plate_h - 0.22 * (1.0 - d[ring] / 3.2), 0.1, 1.0)
                    rivet_mask[y0:y1, x0:x1][ry0:ry1, rx0:rx1][d <= 2.4] = 1.0

            # Optional recessed service hatch inside large plates
            if hh >= 110 and ww >= 160 and (r_idx + c_idx) % 3 == 0:
                hy0, hy1 = y0 + 28, y1 - 28
                hx0, hx1 = x0 + 36, x1 - 36
                h_sub = height[hy0:hy1, hx0:hx1]
                eh, ew = h_sub.shape
                ey, ex = np.mgrid[0:eh, 0:ew]
                ed = np.minimum(np.minimum(ex, ew - 1 - ex), np.minimum(ey, eh - 1 - ey))
                h_seam = ed < 3
                h_sub[h_seam] = 0.22
                seam_mask[hy0:hy1, hx0:hx1][h_seam] = 0.7
                panel_id[hy0:hy1, hx0:hx1] = np.clip(plate_tone + 0.18, 0.0, 1.0)

    # Subtle brushed titanium micro-grain (kept whisper-soft so armor reads as milled aerospace alloy)
    streak = _value_noise(res, 64, seed + 77)
    streak = np.roll(streak, 1, axis=1) * 0.35 + streak * 0.35 + np.roll(streak, -1, axis=1) * 0.30
    height = np.clip(height + (streak - 0.5) * 0.008, 0.0, 1.0)
    return height, panel_id, seam_mask, rivet_mask, streak


def _height_to_normal(height: np.ndarray, strength: float = 5.5) -> np.ndarray:
    """OpenGL tangent-space normal map (+Y up, +Z out) via wrapped Sobel gradients."""
    h_l = np.roll(height, 1, axis=1)
    h_r = np.roll(height, -1, axis=1)
    h_u = np.roll(height, 1, axis=0)
    h_d = np.roll(height, -1, axis=0)
    dx = (h_r - h_l) * strength
    dy = (h_u - h_d) * strength
    nx = -dx
    ny = dy
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5], axis=-1)
    return np.clip(rgb, 0.0, 1.0)


def _save_png(path: str, rgb_or_gray: np.ndarray, colorspace: str = "sRGB") -> str:
    h, w = rgb_or_gray.shape[:2]
    if rgb_or_gray.ndim == 2:
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, 0] = rgb_or_gray
        rgba[:, :, 1] = rgb_or_gray
        rgba[:, :, 2] = rgb_or_gray
    else:
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = rgb_or_gray

    # Flip vertically because Blender image pixels start at bottom-left
    rgba = np.flipud(np.clip(rgba, 0.0, 1.0)).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


def generate_ship_textures(cache_dir: str, res: int = 1024) -> Dict[str, str]:
    """Generate and return absolute paths to all shared ship PBR PNG maps."""
    os.makedirs(cache_dir, exist_ok=True)
    paths = {
        "hull_albedo": os.path.join(cache_dir, "hull_albedo.png"),
        "hull_metallic": os.path.join(cache_dir, "hull_metallic.png"),
        "hull_roughness": os.path.join(cache_dir, "hull_roughness.png"),
        "hull_normal": os.path.join(cache_dir, "hull_normal.png"),
        "dark_navy_albedo": os.path.join(cache_dir, "dark_navy_albedo.png"),
        "industrial_albedo": os.path.join(cache_dir, "industrial_albedo.png"),
        "hazard_albedo": os.path.join(cache_dir, "hazard_albedo.png"),
    }

    height, panel_id, seam_mask, rivet_mask, streak = _build_panel_height_and_id(res, seed=2418)
    grime = _fbm(res, seed=907, octaves=4)
    wear = np.clip(seam_mask * 0.65 + (1.0 - height) * 0.45 + grime * 0.25, 0.0, 1.0)

    # 1. Naval Titanium Albedo (#6F7C8C base range with subtle plate variance & carbon seams)
    base_val = 0.48 + (panel_id - 0.5) * 0.14 + (streak - 0.5) * 0.025 - grime * 0.07
    albedo = np.stack([base_val * 0.88, base_val * 0.95, base_val * 1.06], axis=-1)
    seam_col = np.array([0.09, 0.11, 0.14], dtype=np.float32)
    rivet_col = np.array([0.20, 0.24, 0.29], dtype=np.float32)
    albedo = albedo * (1.0 - seam_mask[:, :, None]) + seam_col * seam_mask[:, :, None]
    albedo = albedo * (1.0 - rivet_mask[:, :, None] * 0.5) + rivet_col * (rivet_mask[:, :, None] * 0.5)
    _save_png(paths["hull_albedo"], albedo, "sRGB")

    # 2. Dark Naval Gunmetal Albedo (Corvette / Interceptor stealth armor)
    dk_val = 0.27 + (panel_id - 0.5) * 0.10 + (streak - 0.5) * 0.02 - grime * 0.04
    dk_albedo = np.stack([dk_val * 0.86, dk_val * 0.95, dk_val * 1.12], axis=-1)
    dk_albedo = dk_albedo * (1.0 - seam_mask[:, :, None]) + np.array([0.05, 0.06, 0.08], dtype=np.float32) * seam_mask[:, :, None]
    dk_albedo = dk_albedo * (1.0 - rivet_mask[:, :, None] * 0.45) + rivet_col * 0.5 * (rivet_mask[:, :, None] * 0.45)
    _save_png(paths["dark_navy_albedo"], dk_albedo, "sRGB")

    # 3. Industrial Slate-Ochre Weathered Hull (Atlas Miner / Hauler)
    ind_val = 0.42 + (panel_id - 0.5) * 0.13 - grime * 0.09
    ind_albedo = np.stack([ind_val * 1.08, ind_val * 0.96, ind_val * 0.82], axis=-1)
    ind_albedo = ind_albedo * (1.0 - seam_mask[:, :, None]) + np.array([0.09, 0.08, 0.07], dtype=np.float32) * seam_mask[:, :, None]
    _save_png(paths["industrial_albedo"], ind_albedo, "sRGB")

    # 4. Metallic & Roughness maps (Non-Color linear data)
    metallic = np.clip(0.84 - seam_mask * 0.55 - grime * 0.08 - rivet_mask * 0.12, 0.22, 0.94)
    _save_png(paths["hull_metallic"], metallic, "Non-Color")

    roughness = np.clip(0.32 + (1.0 - panel_id) * 0.14 + wear * 0.26 + (streak - 0.5) * 0.03, 0.24, 0.78)
    _save_png(paths["hull_roughness"], roughness, "Non-Color")

    # 5. Tangent-Space Normal map (Non-Color linear data — crisp beveled seams, smooth flats!)
    normal_rgb = _height_to_normal(height, strength=2.2)
    _save_png(paths["hull_normal"], normal_rgb, "Non-Color")

    # 6. Industrial Hazard Chevron Stripe map (Ochre #D8A24A & Charcoal #141A22)
    yy, xx = np.mgrid[0:res, 0:res]
    stripe = (((xx + yy) // 64) % 2).astype(np.float32)
    ochre = np.array([0.847, 0.635, 0.290], dtype=np.float32)
    charcoal = np.array([0.085, 0.105, 0.130], dtype=np.float32)
    haz = charcoal * (1.0 - stripe[:, :, None]) + ochre * stripe[:, :, None]
    # Apply subtle chipping & grime so hazard stripes look lived-in
    chip = np.clip((grime - 0.48) * 1.8, 0.0, 0.45)
    haz = haz * (1.0 - chip[:, :, None]) + np.array([0.22, 0.24, 0.27], dtype=np.float32) * chip[:, :, None]
    _save_png(paths["hazard_albedo"], haz, "sRGB")

    return paths
