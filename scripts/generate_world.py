import bpy
import bmesh
import math
import random

def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    for mesh in bpy.data.meshes:
        bpy.data.meshes.remove(mesh)
    for mat in bpy.data.materials:
        bpy.data.materials.remove(mat)
    for tex in bpy.data.textures:
        bpy.data.textures.remove(tex)
    for img in bpy.data.images:
        bpy.data.images.remove(img)
    for w in bpy.data.worlds:
        bpy.data.worlds.remove(w)
    for l in bpy.data.lights:
        bpy.data.lights.remove(l)

def find_ramp_node_type():
    # Dynamic search for ColorRamp node type to avoid version mismatch
    for node_type in bpy.types.Node:
        if "Ramp" in node_type.__name__ and "Color" in node_type.__name__:
            return node_type.__name__
    # Fallback to common names
    for name in ["ShaderNodeValToColorRamp", "ShaderNodeColorRamp", "ShaderNodeRamp"]:
        if hasattr(bpy.types, name):
            return name
    return None

def create_pbr_material(name, color, roughness, metallic=0.0, noise_scale=10.0, pattern='NOISE'):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    for n in nodes: nodes.remove(n)
    
    output = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    bsdf.inputs['Base Color'].default_value = color
    bsdf.inputs['Roughness'].default_value = roughness
    bsdf.inputs['Metallic'].default_value = metallic
    
    if pattern == 'NOISE':
        tex_coord = nodes.new('ShaderNodeTexCoord')
        noise = nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = noise_scale
        bump = nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = 0.1
        
        links.new(tex_coord.outputs['Generated'], noise.inputs['Vector'])
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])
        
        ramp_type = find_ramp_node_type()
        if ramp_type:
            color_ramp = nodes.new(ramp_type)
            color_ramp.color_ramp.elements[0].color = [c*0.5 for c in color]
            color_ramp.color_ramp.elements[1].color = [c*1.1 for c in color]
            links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
            links.new(color_ramp.outputs['Color'], bsdf.inputs['Base Color'])
        else:
            print("WARNING: ColorRamp node not found. Using flat color.")
            
    links.new(bsdf.outputs['BSDF'], output.inputs['Surface'])
    return mat

def create_terrain(size=50, subdivisions=64):
    bpy.ops.mesh.primitive_grid_add(size=size, x_subdivisions=subdivisions, y_subdivisions=subdivisions)
    terrain = bpy.context.active_object
    terrain.name = "Terrain"
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.subdivide(number_cuts=subdivisions//2)
    bpy.ops.object.mode_set(mode='OBJECT')
    mesh = terrain.data
    for vert in mesh.vertices:
        noise_val = math.sin(vert.co.x * 0.2) * math.cos(vert.co.y * 0.2) * 2.0
        vert.co.z += noise_val
    mat_grass = create_pbr_material("GrassMat", (0.05, 0.2, 0.05, 1), 0.9, 0.0, 5.0)
    terrain.data.materials.append(mat_grass)
    return terrain

def create_structure(location, scale, color):
    bpy.ops.mesh.primitive_cube_add(location=location)
    struct = bpy.context.active_object
    struct.name = "Structure"
    struct.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    mat = create_pbr_material("StructMat", color, 0.5, 0.2)
    struct.data.materials.append(mat)
    return struct

def build_world():
    clear_scene()
    create_terrain(size=60, subdivisions=32)
    for _ in range(15):
        x = random.uniform(-25, 25)
        y = random.uniform(-25, 25)
        create_structure((x, y, 2), (random.uniform(1,3), random.uniform(1,3), random.uniform(2,5)), 
                         (random.random(), random.random(), random.random(), 1))
    bpy.ops.object.light_add(type='SUN', location=(10, 10, 20))
    sun = bpy.context.active_object
    sun.data.energy = 4.0
    sun.rotation_euler = (math.radians(45), 0, math.radians(45))
    bpy.ops.object.light_add(type='AREA', location=(0, 0, 10))
    area = bpy.context.active_object
    area.data.energy = 50.0
    area.scale = (20, 20, 20)
    bpy.ops.wm.save_as_mainfile(filepath="world.blend")
    bpy.ops.export_scene.gltf(filepath="world.glb", export_format='GLB')
    print("Advanced Procedural World Generation Complete.")

if __name__ == '__main__':
    build_world()
