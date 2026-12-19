import bpy
import bmesh
import math
import random

def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    for block in [bpy.data.meshes, bpy.data.materials, bpy.data.textures, bpy.data.images, bpy.data.worlds]:
        for item in block:
            block.remove(item)

def create_pbr_material(name, color, roughness, noise_scale=5.0, type='STONE'):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    for n in nodes: nodes.remove(n)
    
    output = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    bsdf.inputs['Base Color'].default_value = color
    bsdf.inputs['Roughness'].default_value = roughness
    
    tex_coord = nodes.new('ShaderNodeTexCoord')
    noise = nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = noise_scale
    
    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.2 if type == 'STONE' else 0.05
    
    links.new(tex_coord.outputs['Generated'], noise.inputs['Vector'])
    links.new(noise.outputs['Fac'], bump.inputs['Height'])
    links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])
    links.new(bsdf.outputs['BSDF'], output.inputs['Surface'])
    
    color_ramp = nodes.new('ShaderNodeValToColorRamp')
    color_ramp.color_ramp.elements[0].color = [c*0.8 for c in color]
    color_ramp.color_ramp.elements[1].color = [min(1.0, c*1.2) for c in color]
    links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
    links.new(color_ramp.outputs['Color'], bsdf.inputs['Base Color'])
    
    return mat

def create_cube(name, location, scale, material):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if material:
        obj.data.materials.append(material)
    return obj

def build_house():
    mat_wall = create_pbr_material("WallMat", (0.7, 0.7, 0.7, 1), 0.8, 10.0, 'STONE')
    mat_floor = create_pbr_material("FloorMat", (0.2, 0.1, 0.05, 1), 0.4, 20.0, 'WOOD')
    mat_roof = create_pbr_material("RoofMat", (0.1, 0.05, 0.05, 1), 0.6, 5.0, 'TILE')
    mat_window = create_pbr_material("WindowMat", (0.8, 0.9, 1.0, 1), 0.05, 1.0, 'GLASS')

    create_cube("Floor", (0, 0, -0.1), (10, 10, 0.1), mat_floor)
    create_cube("Wall_Back", (0, 5, 1.5), (10, 0.2, 3), mat_wall)
    create_cube("Wall_Front", (0, -5, 1.5), (10, 0.2, 3), mat_wall)
    create_cube("Wall_Left", (-5, 0, 1.5), (0.2, 10, 3), mat_wall)
    create_cube("Wall_Right", (5, 0, 1.5), (0.2, 10, 3), mat_wall)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -5, 1))
    door_cutter = bpy.context.active_object
    door_cutter.scale = (1.2, 0.5, 2)
    
    bpy.ops.mesh.primitive_cube_add(size=1, location=(-3, -5, 1.5))
    win_cutter1 = bpy.context.active_object
    win_cutter1.scale = (1.5, 0.5, 1)
    
    bpy.ops.mesh.primitive_cube_add(size=1, location=(3, -5, 1.5))
    win_cutter2 = bpy.context.active_object
    win_cutter2.scale = (1.5, 0.5, 1)

    front_wall = bpy.data.objects["Wall_Front"]
    for cutter in [door_cutter, win_cutter1, win_cutter2]:
        bool_mod = front_wall.modifiers.new(name="Hole", type='BOOLEAN')
        bool_mod.object = cutter
        bool_mod.operation = 'DIFFERENCE'
        bpy.context.view_layer.objects.active = front_wall
        bpy.ops.object.modifier_apply(modifier=bool_mod.name)
        bpy.data.objects.remove(cutter, do_unlink=True)

    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=7.5, radius2=0, depth=2, location=(0, 0, 4))
    roof = bpy.context.active_object
    roof.name = "Roof"
    roof.rotation_euler[2] = math.radians(45)
    roof.scale[2] = 0.8
    roof.data.materials.append(mat_roof)

    bpy.ops.object.light_add(type='SUN', location=(5, 5, 10))
    sun = bpy.context.active_object
    sun.data.energy = 5.0
    sun.rotation_euler = (math.radians(45), 0, math.radians(45))

    bpy.ops.object.light_add(type='AREA', location=(0, 0, 5))
    area_light = bpy.context.active_object
    area_light.data.energy = 100.0
    area_light.scale = (5, 5, 5)

    bpy.ops.mesh.primitive_plane_add(size=50, location=(0,0,0))
    ground = bpy.context.active_object
    ground.name = "Ground"
    ground.data.materials.append(create_pbr_material("GroundMat", (0.1, 0.3, 0.1, 1), 0.9, 2.0, 'GRASS'))

def main():
    clear_scene()
    build_house()
    bpy.context.scene.render.engine = 'CYCLES'
    bpy.context.scene.cycles.device = 'CPU'
    bpy.ops.wm.save_as_mainfile(filepath="house.blend")
    bpy.ops.export_scene.gltf(filepath="house.glb", export_format='GLB')
    print("Procedural House Generation Complete.")

if __name__ == "__main__":
    main()
