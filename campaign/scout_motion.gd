extends "res://art_motion.gd"

# The training ground ladder is shorter than most campaign ladders. Keep
# hand and boot targets relative to this ladder's actual first rung.
var spacing := 0.39
var rail_height := 0.0
var braced := 0.0
var action := ""
var _car_phase := 0.0
var _car_depth := 0.0
var _stroke := 0.0
var _pace := 0.0


# The crew stays behind the tripod. Aim the torso at the moving spade
# grips or the fixed mortar controls, even when the mortar faces aft.
func operate(gun: Dictionary) -> void:
	var mortar: bool = gun.kind == "mortar_pit"
	var grip: Vector3 = gun.controls if mortar else gun.pos + gun.turret.basis * gun.grip
	var axis: Vector2 = gun.facing if mortar else gun.heading
	var right := Vector3(-axis.y,0,axis.x) * 0.17
	var delta := grip-global_position
	rotation.y = atan2(-delta.x,-delta.z)
	_arms.visible = false
	if _vault_arms.is_empty():
		_vault_arms = [Gear.vault_arm(self,-1,_uniform),Gear.vault_arm(self,1,_uniform)]
	var lean := clampf(delta.length()-0.59,0.1,0.49)
	_body.rotation.x -= lean
	_head.position.z -= lean*0.63
	for j in 2:
		var side := float(j*2-1)
		var shoulder := _body.transform*Vector3(0.29*side,0.50,0)
		_vault_arms[j].visible = true
		_place_arm(_vault_arms[j],side,shoulder,to_local(grip+right*side))


func paddle(delta: float, swimming: bool, pace: float) -> void:
	if action != "swim":
		_pace = 0.0
	_pace = move_toward(_pace, minf(1.0,pace) if swimming else 0.0, delta*3.2)
	_stroke = fposmod(_stroke + delta*lerpf(3.1,5.25,_pace), TAU)
	# The same empty hands handle climbing and swimming, keeping the
	# rifle on the pack for the whole stroke as the swimmer stands up.
	vault_phase = move_toward(vault_phase,float(swimming),delta*3.8)
	action = "swim" if vault_phase > 0 else ""


func swim_hand(index: int) -> Vector3:
	# The glove is also the contact point for the water surface.
	return _vault_arms[index].get_child(2).global_position


func _swim_pose() -> void:
	var weight := smoothstep(0.0,1.0,vault_phase)
	var roll := sin(_stroke - 0.37)
	var breath := smoothstep(0.4,1.0,roll) * _pace
	var bob := 0.035*sin(2.0*_stroke - 0.57) + 0.023*breath
	var hips := Vector3(-0.036*roll, 0.585 + 0.315*_pace + bob, 0.26*_pace)
	_body.position = _body.position.lerp(hips, weight)
	# Roll about the spine so the recovering shoulder clears the surface.
	var lean := Basis(Vector3.RIGHT, -0.32 - 0.93*_pace)
	var twist := Basis(Vector3.UP, -roll*lerpf(0.10,0.36,_pace))
	_body.quaternion = _body.quaternion.slerp((lean*twist).get_rotation_quaternion(),weight)
	_head.position = _head.position.lerp(_body.transform*Vector3(0,0.62,0.035),weight)
	_head.rotation = Vector3(-0.07-0.27*_pace+0.15*breath,-0.63*breath,-0.17*breath)*weight
	for j in 2:
		var side := float(2*j-1)
		var hip := _body.transform*Vector3(0.15*side,0,0)
		# Scissor kick at rest, six alternating beats per front crawl cycle.
		var kick := side*sin(3.0*_stroke + 0.42)
		var step := lerpf(-0.20+0.17*side*cos(_stroke), -0.73+0.024*kick, _pace)
		var reach := lerpf(0.48+0.10*side*sin(_stroke), 0.04+0.185*kick, _pace)
		_plant_leg(_legs[j],hip,side*0.12*weight,lerpf(0.046*side,step,weight),lerpf(hip.y-0.0525,reach,weight))
		var boot := _legs[j].get_child(0).get_child(0) as Node3D
		boot.rotation.x -= weight*lerpf(0.48,2.08+0.19*kick,_pace)
		var shoulder := _body.transform*Vector3(side*0.30,0.51,0)
		_swim_arm(_vault_arms[j],shoulder,side,_stroke + j*PI,weight)


func _swim_arm(arm: Node3D, shoulder: Vector3, side: float, angle: float, weight: float) -> void:
	# Hold the catch longer than the airborne return. The hand dips below
	# the surface during the pull, then clears it just beyond the hip.
	var water := 1.05 - shoulder.y
	var tread := Vector3(side*(0.39 + 0.085*sin(2.0*angle)),water - 0.02 - 0.08*sin(angle),0.34*cos(angle) - 0.12)
	angle -= 0.34*(1.0 - cos(angle))
	var pull := maxf(sin(angle),0.0)
	var lift := maxf(-sin(angle),0.0)
	var crawl := Vector3(side*(0.04 + 0.14*pull + 0.27*lift),
			water - 0.44*pull + 0.27*lift, -0.088 - 0.62*cos(angle) + 0.087*pull)
	var hand := Vector3(0,-0.24,-0.41).lerp(tread.lerp(crawl,_pace),weight)
	# Solve in a tilted plane, turning the elbow up first on recovery.
	var plane := Basis(Vector3.BACK, side*(0.34 + 1.5*lift*_pace)*weight)
	_place_arm(arm,side,Vector3.ZERO,plane.transposed()*hand)
	for i in 3:
		var link := arm.get_child(i) as Node3D
		link.position = shoulder + plane*link.position
		if i < 2:
			link.basis = plane*link.basis


# Go over the edge in reverse on the way down, then let go from a full
# hang. Only the last metre and a half is a fall, with the boots below us.
func car_motion(start: Vector3, end: Vector3) -> Vector3:
	var down := action == "dismount"
	var low := end if down else start
	var high := start if down else end
	var t := maxf(0.44,1.0-1.36*vault_phase) if down else vault_phase
	_car_phase = t
	_car_depth = (vault_grip-high).dot(basis.z)
	var hang := vault_grip+basis.z*0.46
	var p := low.lerp(hang,smoothstep(0,0.14,t)).lerp(high,smoothstep(0.67,0.94,t))
	# Plant on the board, then drive off the rubbing strip with the
	# other foot. The brief jump ends in a small dip as both hands catch.
	var board := vault_grip.y-rail_height+0.65
	var push := lerpf(low.y,board,smoothstep(0.10,0.24,t))+0.51*smoothstep(0.22,0.31,t)
	var catch := lerpf(push,vault_grip.y-1.77,smoothstep(0.29,0.38,t))-0.08*smoothstep(0.38,0.44,t)
	p.y = lerpf(catch,high.y,smoothstep(0.46,0.78,t))+0.08*sin(PI*smoothstep(0.66,0.90,t))
	if down:
		var fall := clampf((vault_phase-0.48)/0.36,0,1)
		p = p.lerp(low,fall*fall)
	return p


func _car_pose() -> void:
	var t := _car_phase
	var lip := to_local(vault_grip)
	var down := action == "dismount"
	var release := smoothstep(0.46,0.64,vault_phase) if down else 0.0
	var land := smoothstep(0.79,0.87,vault_phase)*(1.0-smoothstep(0.87,1,vault_phase)) if down else 0.0
	var brace := smoothstep(0,0.11,t)*(1.0-smoothstep(0.80,1,t))*(1.0-release)
	var drive := smoothstep(0,0.10,t)*(1.0-smoothstep(0.23,0.33,t))
	var fold := smoothstep(0.48,0.73,t)*(1.0-smoothstep(0.81,0.98,t))
	_body.position.y -= 0.14*drive+0.39*fold+0.29*land
	_body.rotation = Vector3(-0.16*brace-0.28*drive-0.95*fold-0.49*land,0,0)
	_head.position = _body.transform*Vector3(0,0.625,0.045)
	_head.rotation.x = 0.19*brace-0.45*fold-0.28*land
	for j in 2:
		var side := float(2*j-1)
		var hip := _body.transform*Vector3(0.15*side,0,0)
		var plant := smoothstep(0.05+0.12*j,0.14+0.10*j,t)*(1.0-smoothstep(0.21+0.10*j,0.29+0.10*j,t))
		var ankle := lip+Vector3(0,0.705+0.51*j-rail_height,0.21-0.10*j)
		var heel := lerpf(0.0525+0.16*brace*(1.0-drive),ankle.y,plant)
		var step := lerpf(0.046*side-0.08*brace,hip.z-ankle.z,plant)
		# Transfer weight from the gloves to a boot hooked over the edge.
		# Anchor each sole to the roof while the opposite leg swings through.
		var hook := smoothstep(0.62+0.06*j,0.735+0.075*j,t)
		var stride := smoothstep(0.82+0.09*j,0.92+0.07*j,t)
		var depth := lerpf(0.14 if j==0 else 0.68*_car_depth,_car_depth+0.046*side,stride)
		heel = lerpf(heel,lip.y+0.055+0.12*sin(PI*stride),hook)
		step = lerpf(step,hip.z-lip.z+depth,hook)
		_plant_leg(_legs[j],hip,0,step,hip.y-heel)
		var shoulder := _body.transform*Vector3(0.30*side,0.51,0)
		var hand := shoulder+Vector3(side*0.09,-0.24,-0.41)
		var strip := lip+Vector3(0.35*side,1.16-rail_height,0.015)
		hand = hand.lerp(strip,smoothstep(0.03,0.12,t)*(1.0-smoothstep(0.17,0.26,t)))
		var grip := lip+Vector3(0.37*side,0.055,0)
		var reach := smoothstep(0.20+0.035*j,0.38+0.01*j,t)*(1.0-smoothstep(0.71-0.03*j,0.8,t))
		_place_arm(_vault_arms[j],side,shoulder,hand.lerp(grip,reach*(1.0-release)))


func _ladder_pose() -> void:
	var rail := to_local(vault_grip)
	var rungs := -rail.y / spacing
	var sway := sin(PI * rungs)
	_body.position = _body.position.lerp(Vector3(0.04*sway,0.65,0.04),braced)
	_body.rotation = _body.rotation.lerp(Vector3(-0.17,0.13*sway,0.06*sway),braced)
	_head.position = _head.position.lerp(_body.transform * Vector3(0,0.625,0.06),braced)
	_head.rotation.x = 0.22 * braced
	# Each planted boot stays at a fixed world height until the opposite
	# boot takes the weight. Reverse motion uses the very same holds.
	for j in 2:
		var side := float(2*j - 1)
		var phase := fposmod(rungs+0.5+j,2.0)
		var y := (0.5-phase + 2.0*smoothstep(1,2,phase)) * spacing
		var lift := sin(PI * maxf(0,phase-1))
		var hip := _body.transform * Vector3(0.15*side,0,0)
		var heel := lerpf(0.0525,y+0.09,braced)
		var step := lerpf(0.046*side,hip.z-rail.z-0.16-0.12*lift,braced)
		_plant_leg(_legs[j],hip,0,step,hip.y-heel)
		var shoulder := _body.transform * Vector3(-0.30*side,0.51,0)
		var hand := shoulder+Vector3(0,-0.24,-0.41)
		var reach := y + roundf(1.36/spacing)*spacing
		var end := rail.y+rail_height
		var pole := smoothstep(end-0.3,end+0.1,reach)
		var grip := Vector3(-side*lerpf(0.29,0.49,pole),minf(reach,end+0.62),rail.z+0.12*lift)
		_place_arm(_vault_arms[1-j],-side,shoulder,hand.lerp(grip,braced))


func _place_arm(arm: Node3D, side: float, shoulder: Vector3, hand: Vector3) -> void:
	# Two rigid 39 cm links. Release a distant hold instead of stretching
	# the arm when the hips move past the lip.
	super(arm,side,shoulder,shoulder+(hand-shoulder).limit_length(0.778))


func _vault_pose() -> void:
	if action == "swim":
		_swim_pose()
		return
	if action in ["tram","wagon","dismount"]:
		_car_pose()
		return
	# Keep both knees close on a pull-up. Swing the legs sideways only
	# when clearing a low fence, independent of the hill's elevation.
	var t := vault_phase
	var dropping := action in ["drop","fall","transfer"]
	var brace := smoothstep(0,0.22,t)*(1.0-smoothstep(0.73,1,t))
	var tuck := brace if dropping else smoothstep(0.23,0.51,t)*(1.0-smoothstep(0.67,0.9,t))
	var turn := tuck if action == "vault" else 0.0
	_body.position += Vector3(0.32*turn,-0.22*tuck,0.05*tuck)
	_body.rotation = Vector3(-0.35*tuck if dropping else -0.22*brace-0.77*tuck,0.28*turn,0.61*turn)
	_head.position = _head.position.lerp(_body.transform*Vector3(0,0.625,0.045),brace)
	_head.rotation = Vector3(-0.23*tuck,0,0.45*turn)
	for j in 2:
		var side := float(2*j-1)
		var hip := _body.transform * Vector3(0.15*side,0,0)
		var step := side*(0.046+(0.34 if action=="transfer" else 0.11)*tuck)
		_plant_leg(_legs[j],hip,turn*0.82,step,hip.y-0.0525-(0.22+0.04*side)*tuck)
		var shoulder := _body.transform * Vector3(0.30*side,0.51,0)
		var hand := shoulder+Vector3(side*0.56*tuck,-0.27,-0.26)
		if not dropping:
			var grip := to_local(vault_grip)+Vector3(0.37*side,0.055,0)
			var reach := smoothstep(0.0,0.2,t)*(1.0-smoothstep(0.57-0.08*j,0.75,t))
			hand = (shoulder+Vector3(0.06*side,-0.24,-0.41)).lerp(grip,reach)
		_place_arm(_vault_arms[j],side,shoulder,hand)
