import bpy
import os

# Ensure working directory is C:\MyVibeGame
os.chdir(r"C:\MyVibeGame")

# Color map matching manifest IDs (flat RGB hex converted to linear RGBA)
def hex_to_linear(hex_str, alpha=1.0):
    hex_str = hex_str.lstrip('#')
    r_srgb = int(hex_str[0:2], 16) / 255.0
    g_srgb = int(hex_str[2:4], 16) / 255.0
    b_srgb = int(hex_str[4:6], 16) / 255.0
    
    def srgb_to_linear(c):
        if c <= 0.04045:
            return c / 12.92
        else:
            return ((c + 0.055) / 1.055) ** 2.4
            
    return (srgb_to_linear(r_srgb), srgb_to_linear(g_srgb), srgb_to_linear(b_srgb), alpha)

color_map = {
    "env_courtyard_ground": "#D2B48C", # sandstone
    "char_kid_proxy": "#2A9D8F",       # teal tunic
    "prop_trash_bin": "#4A7C59",       # muted green
    "prop_bench": "#6B4226"            # wood brown
}

asset_info = {
    "CourtyardGround": {
        "id": "env_courtyard_ground",
        "export_filename": "env_courtyard_ground.glb"
    },
    "KidProxy": {
        "id": "char_kid_proxy",
        "export_filename": "char_kid_proxy.glb"
    },
    "TrashBin": {
        "id": "prop_trash_bin",
        "export_filename": "prop_trash_bin.glb"
    },
    "Bench": {
        "id": "prop_bench",
        "export_filename": "prop_bench.glb"
    }
}

blend_path = os.path.abspath("blender_src/starter_pack.blend")
print(f"Opening {blend_path}")
bpy.ops.wm.open_mainfile(filepath=blend_path)

# Ensure all 4 objects exist in starter_pack.blend
existing_names = [o.name for o in bpy.data.objects]
print("Existing objects in blend:", existing_names)

for obj_name, info in asset_info.items():
    if obj_name not in existing_names:
        print(f"Creating missing object: {obj_name}")
        if obj_name == "CourtyardGround":
            bpy.ops.mesh.primitive_plane_add(size=20.0, location=(0, 0, 0))
        elif obj_name == "KidProxy":
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.55))
            bpy.context.active_object.scale = (0.6, 0.4, 1.1)
        elif obj_name == "TrashBin":
            bpy.ops.mesh.primitive_cylinder_add(radius=0.25, depth=0.8, location=(2, 2, 0.4))
        elif obj_name == "Bench":
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-2, 2, 0.25))
            bpy.context.active_object.scale = (1.6, 0.5, 0.5)
        bpy.context.active_object.name = obj_name

export_dir = os.path.abspath("godot_project/assets/ready")
os.makedirs(export_dir, exist_ok=True)
os.makedirs(os.path.abspath("godot_project/assets/ready"), exist_ok=True)

exported_files = []

for obj in list(bpy.data.objects):
    if obj.type != 'MESH':
        continue
    
    obj_name = obj.name
    info = asset_info.get(obj_name)
    if not info:
        print(f"Warning: Object '{obj_name}' has no corresponding manifest info mapping.")
        continue
        
    manifest_id = info["id"]
    hex_color = color_map.get(manifest_id, "#FFFFFF")
    linear_color = hex_to_linear(hex_color)
    
    print(f"Processing object: {obj_name} (ID: {manifest_id}), Color: {hex_color} -> Linear: {linear_color}")
    
    # Clear existing materials / procedural nodes
    obj.data.materials.clear()
    
    # Create clean named Principled BSDF material
    mat_name = f"Mat_{manifest_id}"
    mat = bpy.data.materials.new(name=mat_name)
    mat.use_nodes = True
    
    nodes = mat.node_tree.nodes
    principled = None
    for node in nodes:
        if node.type == 'BSDF_PRINCIPLED':
            principled = node
            break
            
    if not principled:
        principled = nodes.new(type='ShaderNodeBsdfPrincipled')
        
    principled.inputs['Base Color'].default_value = linear_color
    if 'Roughness' in principled.inputs:
        principled.inputs['Roughness'].default_value = 0.8
        
    obj.data.materials.append(mat)

# Save blender file first
bpy.ops.wm.save_mainfile(filepath=blend_path)
print(f"Saved updated blend file to {blend_path}")

# Now export each mesh via glTF exporter with export_materials='EXPORT'
for obj in list(bpy.data.objects):
    if obj.type != 'MESH':
        continue
    obj_name = obj.name
    info = asset_info.get(obj_name)
    if not info:
        continue
    
    export_filename = info["export_filename"]
    export_path = os.path.abspath(f"godot_project/assets/ready/{export_filename}")
    
    # Select only this object and its children/armature if any
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    
    print(f"Exporting GLB for {obj_name} to {export_path}")
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_apply=True
    )
    if export_path not in exported_files:
        exported_files.append(export_path)

print("=== EXPORT VERIFICATION ===")
for path in exported_files:
    exists = os.path.exists(path)
    size = os.path.getsize(path) if exists else 0
    print(f"Exported: {path} (Exists: {exists}, Size: {size} bytes)")

for obj_name, info in asset_info.items():
    ob = bpy.data.objects.get(obj_name)
    if ob and ob.data.materials:
        print(f"Object {obj_name} material: {ob.data.materials[0].name}")
