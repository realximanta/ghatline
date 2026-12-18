extends Node3D
## Two shared draw batches for the whole traffic pool; no per-car nodes,
## rigid bodies or texture assets. Geometry is visible to the cockpit mirrors.
const PAINT := [Color("ba5438"),Color("6694b7"),Color("b9aaa1"),Color("388579"),Color("d0a953"),Color("697783")]
const BODY_COUNT := 6
const GLASS := Color("426071")
const LAMP := Color("cdc69f")
const TYRE := Color("202425")
var bodies: MultiMesh
var wheels: MultiMesh
var count := -1
var _tick := 0
var mesh_box := BoxMesh.new()
var mesh_wheel := CylinderMesh.new()

func _ready() -> void:
	mesh_wheel.radial_segments=8
	mesh_wheel.rings=1
	mesh_wheel.top_radius=0.30
	mesh_wheel.bottom_radius=0.30
	mesh_wheel.height=0.20
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=0.95
	mesh_box.material=mat
	mesh_wheel.material=mat
	bodies=_batch(mesh_box)
	wheels=_batch(mesh_wheel)

func _batch(mesh:Mesh) -> MultiMesh:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	var vis:=MultiMeshInstance3D.new()
	vis.multimesh=mm
	vis.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vis)
	return mm

func _box(idx:int, base:Transform3D, offset:Vector3, size:Vector3, color:Color) -> void:
	bodies.set_instance_transform(idx,base*Transform3D(Basis.from_scale(size),offset))
	bodies.set_instance_color(idx,color)

func sync(model, player_station := 0.0) -> void:
	if bodies==null:
		return
	var cars:Array=model.cars
	var rebuilt:=count!=cars.size()
	_tick+=1
	if rebuilt:
		count=cars.size()
		bodies.instance_count=count*BODY_COUNT
		wheels.instance_count=count*4
	for i in count:
		var c:Dictionary=cars[i]
		var along:=absf(wrapf(float(c.s)-player_station,-6000.0,6000.0))
		if not rebuilt and along>180.0 and (_tick+i)%4!=0:
			continue
		var t:Transform3D=model.world_transform(c)
		var ix:=i*BODY_COUNT
		var paint:Color=PAINT[i%PAINT.size()]
		_box(ix,t,Vector3(0,0.57,0),Vector3(1.60,0.50,3.75),paint)
		_box(ix+1,t,Vector3(0,1.01,0.15),Vector3(1.40,0.55,1.80),GLASS)
		_box(ix+2,t,Vector3(0,1.31,0.15),Vector3(1.38,0.08,1.79),paint)
		_box(ix+3,t,Vector3(0,0.53,1.88),Vector3(1.32,0.15,0.03),Color("ff4d36") if c.braking else Color("7b302c"))
		_box(ix+4,t,Vector3(-0.55,0.56,-1.88),Vector3(0.35,0.15,0.04),LAMP)
		_box(ix+5,t,Vector3(0.55,0.56,-1.88),Vector3(0.35,0.15,0.04),LAMP)
		for j in 4:
			var p:=Vector3(0.78 if j%2==0 else -0.78,0.31,1.15 if j>1 else -1.18)
			wheels.set_instance_transform(i*4+j,t*Transform3D(Basis(Vector3.BACK,PI*0.5),p))
			wheels.set_instance_color(i*4+j,TYRE)

