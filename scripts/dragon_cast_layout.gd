extends RefCounted
## Keep the charge clear of the face and join it to the release pose.
const Motion = preload("res://scripts/dragon_motion.gd")
const FORWARD_CLEARANCE = 72.0

static func release_socket(facing: int) -> Vector2:
	return Motion.mouth_for("breath",4,facing)+Vector2(facing*FORWARD_CLEARANCE,0)

static func charge_socket(mouth: Vector2, progress: float, facing: int) -> Vector2:
	var p = clampf(progress,0,1)
	var following = mouth+Vector2(facing*lerpf(32,FORWARD_CLEARANCE,p),0)
	return following.lerp(release_socket(facing),smoothstep(0.35,0.96,p))
