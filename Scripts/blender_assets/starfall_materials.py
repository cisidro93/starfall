"""UsdPreviewSurface-compatible Blender 5.3 PBR material library for Starfall."""

from typing import Dict
import bpy


def _load_image(path: str, colorspace: str) -> bpy.types.Image:
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    try:
        img.pack()
    except Exception:
        pass
    return img


def _make_pbr_textured(
    name: str,
    albedo_path: str,
    metallic_path: str,
    roughness_path: str,
    normal_path: str,
    tint=(1.0, 1.0, 1.0, 1.0),
    uv_scale: float = 1.0,
    normal_strength: float = 0.85,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    # Blender 5.3 always creates node trees by default on new materials; guard for safety
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-850, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-650, 0)
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    # Albedo
    img_col = nt.nodes.new("ShaderNodeTexImage")
    img_col.location = (-360, 260)
    img_col.image = _load_image(albedo_path, "sRGB")
    nt.links.new(mapping.outputs["Vector"], img_col.inputs["Vector"])

    if tint != (1.0, 1.0, 1.0, 1.0):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[7].default_value = tint
        mix.location = (-60, 260)
        nt.links.new(img_col.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(img_col.outputs["Color"], bsdf.inputs["Base Color"])

    # Metallic
    img_met = nt.nodes.new("ShaderNodeTexImage")
    img_met.location = (-360, 20)
    img_met.image = _load_image(metallic_path, "Non-Color")
    nt.links.new(mapping.outputs["Vector"], img_met.inputs["Vector"])
    nt.links.new(img_met.outputs["Color"], bsdf.inputs["Metallic"])

    # Roughness
    img_rgh = nt.nodes.new("ShaderNodeTexImage")
    img_rgh.location = (-360, -220)
    img_rgh.image = _load_image(roughness_path, "Non-Color")
    nt.links.new(mapping.outputs["Vector"], img_rgh.inputs["Vector"])
    nt.links.new(img_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    # Normal Map
    img_nrm = nt.nodes.new("ShaderNodeTexImage")
    img_nrm.location = (-360, -480)
    img_nrm.image = _load_image(normal_path, "Non-Color")
    nt.links.new(mapping.outputs["Vector"], img_nrm.inputs["Vector"])

    nrm_node = nt.nodes.new("ShaderNodeNormalMap")
    nrm_node.location = (-50, -480)
    nrm_node.inputs["Strength"].default_value = normal_strength
    nt.links.new(img_nrm.outputs["Color"], nrm_node.inputs["Color"])
    nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def _make_solid_pbr(
    name: str,
    color,
    metallic: float = 0.85,
    roughness: float = 0.30,
    coat_weight: float = 0.0,
    emission=None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Coat Weight"].default_value = coat_weight
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def build_material_library(tex_paths: Dict[str, str]) -> Dict[str, bpy.types.Material]:
    """Create the complete Naval Titanium & Ice-White ship material set."""
    mats: Dict[str, bpy.types.Material] = {}

    mats["armor_titanium"] = _make_pbr_textured(
        "ArmorTitanium",
        tex_paths["hull_albedo"],
        tex_paths["hull_metallic"],
        tex_paths["hull_roughness"],
        tex_paths["hull_normal"],
        uv_scale=0.45,
        normal_strength=0.42,
    )
    mats["armor_dark_navy"] = _make_pbr_textured(
        "ArmorDarkNavy",
        tex_paths["dark_navy_albedo"],
        tex_paths["hull_metallic"],
        tex_paths["hull_roughness"],
        tex_paths["hull_normal"],
        uv_scale=0.48,
        normal_strength=0.45,
    )
    mats["armor_industrial"] = _make_pbr_textured(
        "ArmorIndustrial",
        tex_paths["industrial_albedo"],
        tex_paths["hull_metallic"],
        tex_paths["hull_roughness"],
        tex_paths["hull_normal"],
        uv_scale=0.50,
        normal_strength=0.48,
    )
    mats["hazard_stripe"] = _make_pbr_textured(
        "HazardStripe",
        tex_paths["hazard_albedo"],
        tex_paths["hull_metallic"],
        tex_paths["hull_roughness"],
        tex_paths["hull_normal"],
        uv_scale=0.70,
        normal_strength=0.30,
    )
    mats["gunmetal_frame"] = _make_solid_pbr(
        "GunmetalFrame", (0.09, 0.11, 0.14, 1.0), metallic=0.92, roughness=0.42
    )
    mats["nozzle_ceramic"] = _make_solid_pbr(
        "NozzleCeramic", (0.05, 0.055, 0.065, 1.0), metallic=0.65, roughness=0.58
    )
    mats["trim_ochre"] = _make_solid_pbr(
        "TrimOchre", (0.760, 0.490, 0.140, 1.0), metallic=0.28, roughness=0.34
    )
    mats["trim_vermilion"] = _make_solid_pbr(
        "TrimVermilion", (0.680, 0.105, 0.060, 1.0), metallic=0.25, roughness=0.32
    )
    mats["trim_steel_blue"] = _make_solid_pbr(
        "TrimSteelBlue", (0.310, 0.460, 0.620, 1.0), metallic=0.58, roughness=0.28
    )
    mats["trim_champagne"] = _make_solid_pbr(
        "TrimChampagne", (0.760, 0.620, 0.360, 1.0), metallic=0.88, roughness=0.24
    )
    mats["trim_ice_white"] = _make_solid_pbr(
        "TrimIceWhite", (0.90, 0.93, 0.96, 1.0), metallic=0.25, roughness=0.32
    )
    mats["canopy_glass"] = _make_solid_pbr(
        "CanopyGlass", (0.04, 0.09, 0.14, 1.0), metallic=0.15, roughness=0.06, coat_weight=1.0
    )
    mats["engine_glow_cool"] = _make_solid_pbr(
        "EngineGlowCool", (0.55, 0.88, 1.0, 1.0), metallic=0.0, roughness=0.15,
        emission=(0.45, 0.86, 1.0, 1.0), emission_strength=24.0,
    )
    mats["engine_glow_warm"] = _make_solid_pbr(
        "EngineGlowWarm", (1.0, 0.72, 0.30, 1.0), metallic=0.0, roughness=0.15,
        emission=(1.0, 0.68, 0.22, 1.0), emission_strength=20.0,
    )
    mats["accent_glow_ice"] = _make_solid_pbr(
        "AccentGlowIce", (0.85, 0.93, 1.0, 1.0), metallic=0.0, roughness=0.2,
        emission=(0.82, 0.92, 1.0, 1.0), emission_strength=6.5,
    )
    mats["accent_glow_ochre"] = _make_solid_pbr(
        "AccentGlowOchre", (0.95, 0.68, 0.28, 1.0), metallic=0.0, roughness=0.2,
        emission=(0.95, 0.68, 0.28, 1.0), emission_strength=6.0,
    )
    mats["accent_glow_vermilion"] = _make_solid_pbr(
        "AccentGlowVermilion", (0.95, 0.28, 0.18, 1.0), metallic=0.0, roughness=0.2,
        emission=(0.95, 0.28, 0.18, 1.0), emission_strength=7.5,
    )
    mats["beacon_port"] = _make_solid_pbr(
        "BeaconPortVermilion", (0.95, 0.22, 0.14, 1.0), metallic=0.0, roughness=0.15,
        emission=(0.98, 0.20, 0.12, 1.0), emission_strength=10.0,
    )
    mats["beacon_stbd"] = _make_solid_pbr(
        "BeaconStbdJade", (0.28, 0.88, 0.56, 1.0), metallic=0.0, roughness=0.15,
        emission=(0.24, 0.92, 0.58, 1.0), emission_strength=10.0,
    )
    return mats
