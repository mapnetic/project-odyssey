extends Control
## The view from the glider's seat, in a small window beside the big picture: what the glider sees, as it flies.
## The world in it is the scene's own: the ground's heights as a smooth surface, and laid on it the land as the
## engine paints it seen from straight above (the scene's land, in one piece or several: what covers the ground in
## the engine's colours, lit by the sun in the picture, the cast shadows in it). So the seat's view and the big
## picture show one land.
## Over it: heading, speed, height, climb.
## The eye looks round from the seat: the view dragged turns it (all the way round; up, and down to straight under
## the glider), as a picture dragged by the hand; a double click in it looks ahead again. While it looks away the
## heading is the view's, and the nose's mark stands where the glider points.
## A target picked on the map (rts_map.gd): a pillar of light standing on its place, a diamond on the view with how
## far it is (an arrow at the view's edge when it is out of it), a mark on the heading's tape; G keeps the eye on it
## (as the glider flies and turns), until the view is dragged or double clicked.
## Flown by the mouse (V, as War Thunder's mouse aim; set_aim): the view fills the picture, the eye looks where the
## aim points (a ring in its middle; the head turned in the seat, so the horizon tilts as the glider banks), and
## the glider turns and climbs after it (glider.gd, step_aim; its nose a small wing, as its wings lie in the view).
## The aim keeps near the glider's way (35 degrees round from its heading at most, 25 up or down from its path; as
## it turns, the aim is pulled round with it): the mouse flies the glider, the eye does not wander off. The right button held looks all round, the aim staying; the wheel zooms; G
## sends the glider to the target (the aim turned to it, its height the player's). BEHIND (off): the glider seen
## from behind instead, a model of it.
## L: the world as the probe's sensors see it (a LiDAR, lidar.gd): the ground's shape, the trees as clouds of
## points, the buildings as their edges; no sun, no shadows; calm (muted greys, a haze far off), and L again vivid
## (bright colours on the dark), and L again the land's picture. The people near the strip (people.gd, set walking
## when it is first on) as its sensors make them out: a red return, then "HUMAN" in brackets, then red stick figures.
## The window is handled as a desktop's windows are: dragged by its title bar, resized by its edges and corners,
## filled over the picture and back by a double click on the title or its square button, closed by its cross.
## Where it was left is remembered for the next start.
## It keeps the game fluid on a weak graphics card (a laptop's own): when its frames come too slowly, it is drawn
## a step plainer (its edges smoothed less, then at fewer pixels, stretched over the window), and finer again when
## there is room.

signal closed                       # its cross was clicked

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")
const Lidar := preload("res://scripts/lidar.gd")
const RobotBody := preload("res://scripts/robot_body.gd")
const People := preload("res://scripts/people.gd")
const Fauna := preload("res://scripts/fauna.gd")

const EARTH_R := 6.371e6           # m: the earth's radius (the horizon's dip from high up)
const WIDE := 480.0                 # px: the window's width at first (at most 0.6 of the picture's), 16:10
const TITLE := 24.0                 # px: its title bar (as the ground station's windows: gcs_window.gd)
const GRIP := 7.0                   # px: this near an edge, a drag resizes
const SMALLEST := Vector2(220.0, 160.0)
const MEMORY := "user://cockpit_window.cfg"
const MOVE := 1                     # what a drag does: moves it, or pulls these edges
const LEFT := 2
const RIGHT := 4
const TOP := 8
const BOTTOM := 16
const STEP := 2                     # the surface's corners: every STEP-th of the ground's heights (2 x 20 m: 40 m)
const NEAR_N := 401                 # round the eye the ground at every one of its heights (20 m): so many each way
const NEAR_MORPH := Vector2(2400.0, 3800.0)   # m from the eye: those, then turning into the 40 m surface's
const FINE_N := 501                 # nearest the eye the ground at 2 m (where Blender drew it): so many points each way,
                                    # every 2nd drawn (4 m: its outer mesh)
const FINE_CORE := 251              # and round the eye every one (2 m: its core), so many each way
const FINE_CORE_IN := 60            # points: the core so far in from the outer's edge at least (past FINE_MORPH)
const FINE_MORPH := Vector2(45.0, 110.0)   # m in from its edge: the coarse surface round it, turning into the fine
const FINE_WIN := 3                 # the fine heights read round it: so many tiles each way (fine.gdshaderinc)
const FOV := 60.0                   # degrees, top to bottom
const NEAR := 5.0                   # m: nothing nearer is drawn (less when the eye is close over the ground)
const FAR := 90000.0
const HAZE := [5000.0, 70000.0]     # m: the land pales into the horizon's colour from here to there
# the land beyond the scene, out to the horizon (far.json, tools/export_far.py), when it is there:
const FAR_OUT := 260000.0           # m past the scene's edges it reaches so far,
const FAR_FIRST := 120.0            # its first ring of squares so deep, each next FAR_GROW times deeper,
const FAR_GROW := 1.06
const FAR_EVERY := 6                # along the scene's edges a line every so many of its surface's corners
const FAR_BLEND := 1500.0           # m: its heights brought to the scene's at the scene's edge, fading over so much
const SKIRT := 80.0                 # m: it hangs so far under the scene's edge (no chink between the two)
const FAR_VIEW := 330000.0          # m: the eye sees so far then,
const NEAR_HIGH := 40.0             # m: nothing nearer drawn when the eye is high (the depth's precision far off)
const HAZE_LOW := [3000.0, 140000.0]     # m: the haze then, low (to 1500 m above the sea),
const HAZE_HIGH := [5000.0, 300000.0]    # and high (7000 m: the air thinner, the land seen farther),
const HAZE_CURVE := 0.6                  # thickening fast at first, then slowly (as the air's is)
const EYE := 2.0                    # m: the eye at least this much over the surface (it is coarser than the ground)
const STRIP_UP := 0.8               # m: the strip laid this much over the surface
const THERMALS_NEAR := 6000.0       # m: the thermals shown are those this near
const HOOP := 300.0                 # m: a thermal's hoops this far apart
const SKY_TOP := Color(0.16, 0.33, 0.68)   # (overhead, high up: a deep blue)
const HORIZON := Color(0.76, 0.83, 0.90)
const PHOTO_DAY := [                       # (the sky through the day and the night, photographed: Poly Haven's,
	["sky_dawn", 6.15, 0.6],             # CC0 photos of one place through a day and a night,
	["sky_sunrise", 6.75, 0.6002],       # with another's cirrus at sunrise (sky_cirrus); made ready by
	["sky_cirrus", 7.1, 0.6393],             # tools/photo_sky.py; Adrian, 12 Dec): each one's name, the hour our
	["sky_morning", 8.4, 0.6002],        # sun (or moon) stands as high as the photo's (its height in the
	["sky_mid_morning", 10.25, 0.6002],  # picture a little lowered at midday: the photos' noon is 50 degrees
	["sky_noon", 12.0, 0.6005],          # up, ours in October 36), where its sun is across it (0 to 1), and
	["sky_afternoon", 13.7, 0.6002],     # whether it is turned by the moon, not the sun. Between two, one
	["sky_late_afternoon", 15.7, 0.6002],   # fades into the other; past midnight, hours over 24; after the
	["sky_sunset", 16.9, 0.6],           # last, the first again
	["sky_dusk_1", 17.85, 0.6],
	["sky_dusk_2", 18.4, 0.6, false],    # (the night: Adrian, 12 Dec, "now do the night with the moon")
	["sky_moonrise", 19.4, 0.6007, true],
	["sky_night", 22.0, 0.6, true],      # (its Milky Way)
	["sky_moon_noon", 24.6, 0.6014, true],
	["sky_night", 27.2, 0.6, true],
	["sky_moonrise", 29.0, 0.6007, true],   # (the moon setting, low in the west)
]
const PHOTO_START := 7.1                    # the hour a trial starts at (the cirrus at sunrise; the game's:
                                            # the real one, live_hour)
const PHOTO_EXPOSURE := 0.9                 # (Forward+ draws the fog's white a little brighter: as on GL)
const SEEN_FAR := 15000.0           # m: the view's rays followed so far at most (ground_seen: what it sees, on the map)
const LATITUDE := 45.5              # degrees: the sun's path through the day (the scene's)
const SUN_AHEAD_H := 1.68           # h: the sun's hour ahead of UTC there (live_hour)
const SUN_DECL := -8.0              # degrees: the sun's declination, mid October (the season of the seas of fog): the
                                    # photos' hours (PHOTO_DAY) are by its path, and a trial's sun is on it; the
                                    # game's sun is on the real date's (sun_decl)
const MOON_LIGHT := Color(0.68, 0.72, 0.84)   # the moon's light (full, opposite the sun: up all night)
const FOG := true                   # the sea of fog (Adrian, 10 Dec: "a sea of fog in the area ... reaching about up
                                    # to the mountains' tops ... over the fog the normal camera works, in the fog the
                                    # visibility is 0, so all white, and in the fog only the LiDAR works")
const FOG_TOP := 2050.0             # m above the sea: its top, level, where the scene has no fog.json; with it (Adrian,
                                    # 10 Dec: "1% of the ridge seen ... the fog's height varying ... only 1%
                                    # seen at every mountain group"; tools/fog_field.py), at each place the height
                                    # over which 1% of the ground within 5 km stands (fog_base)
const FOG_PAST := 0.05              # past fog.json's edge (60 km round), its top rising so much a metre out: the land
                                    # beyond, not worked out, under it (fog_top.gdshaderinc's FOG_PAST)
const FOG_PAST_MOST := 1200.0       # m: and at most so much
const FOG_SWELLS := [               # its top's swells (Adrian, 10 Dec: "a bit 3D ... waves that move a bit"): size (m),
	[1900.0, 7.0, Vector2(14.0, 5.0), 1.0 / 25.0, 0.0, false, 2.5],   # height (m, either way), drift (east, north: m/s),
	[640.0, 11.0, Vector2(18.0, 7.5), 1.0 / 10.0, 0.9, false, 2.0],   # change of shape (1/s; 0: it only drifts), turn
	[230.0, 7.0, Vector2(-4.0, 7.0), 1.0 / 12.0, 2.1, true, 1.0],     # (radians), billowed (puffs), stretched along the
	[85.0, 1.4, Vector2(8.0, -2.5), 0.0, 3.3, false, 1.0],            # wind so many times (bands). As fog_top.gdshaderinc's
	[32.0, 0.4, Vector2(2.5, 9.0), 0.0, 4.6, false, 1.0],             # fog_swell, which draws them (the same numbers, the
]                                   # same hash). Faster than a real one's (a game's minutes; Adrian: "waves that move
                                    # a bit"), as in a time-lapse, gently
const FOG_LOW := 35.0               # m under its mean top: its swells never lower (over it, the land wholly under this
                                    # is not drawn: its top hides it; Adrian: "two worlds drawn apart")
const FOG_NEAR_LOW := 60.0          # m: so, for the ground round the eye (its 20 m and 2 m crests over the 40 m one's)
const ALL_LAYERS := 1048575         # (the camera's: all it draws)
const CAMERA_LAYERS := ALL_LAYERS & ~Lidar.LAYER   # (the camera's picture: all but the LiDAR's world)
const LIDAR_LAYERS := Lidar.LAYER | SEEN | RobotBody.LAYER   # (the LiDAR's view: its world, the glider, BOT-1, what both see)
const FOG_DEEP := 20.0              # m: going down into it, the view goes white over so much
const FOG_SEEN := [300.0, 0.5]      # m: how far is seen at its top, and deep in it (Adrian: "visibility 1 m, or none")
const FOG_WHITE := Color(0.9, 0.91, 0.92)
const FOG_GREY := Color(0.5, 0.54, 0.59)    # going down in it, the light falls (the bible: "bright white above, cold
const FOG_GLOOM := Color(0.06, 0.065, 0.075)   # grey in the middle, very dark grey / heavy gloom at the ground";
                                    # Adrian, 12 Dec: "do the light that dies out in the fog"): white at its top,
                                    # this grey halfway down to the ground, this gloom at it
const FAR_LAND := Color(0.44, 0.52, 0.36)
const SEEN_WELL := Vector2(12.0, 26.0)  # m: the map's picture rows climbing over the ground behind, per 40 m:
                                        # from not seen well (the painting not laid; a graze smears it) to well
const FACING := Vector2(0.0, 0.75)  # the eye's ray against the map's camera's (the cosine): the painting from not at
                                    # all (at right angles, 90 degrees) to wholly (within 41 degrees)
const NORTH_FEATHER := 150.0        # px: the painting from the north fades out over its blocks' last pixels
const LAND_LOW := 3                 # the land's pictures' smaller copies: halved 3 times (34 m a pixel)
const STRIP := [Color(0.76, 0.83, 0.54), Color(0.70, 0.78, 0.49)]   # mown in bands: the roll reads by them
const THERMAL := Color(1.0, 0.9, 0.4)
const INK := Color(0.95, 0.97, 0.98)
const DOWN := Color(1.0, 0.62, 0.48)
const FRAME := Color("3d424a")        # (the ground station's windows' frame and title bar: gcs_window.gd)
const BAR := Color("202328")
const TITLE_INK := Color("d9dce0")
const TITLE_DIM := Color("8a919b")
const DIM := Color(0.62, 0.69, 0.72)
const LOOK := Color(0.55, 0.85, 1.0)  # the marks of the glider's own way, while the eye looks away
const QUALITY := [                  # the view's steps, finest first: its edges smoothed (MSAA), the share of the
	[Viewport.MSAA_4X, 1.0],        # window's pixels it is drawn at (stretched over the rest)
	[Viewport.MSAA_2X, 1.0],
	[Viewport.MSAA_DISABLED, 1.0],
	[Viewport.MSAA_DISABLED, 0.8],
	[Viewport.MSAA_DISABLED, 0.65],
	[Viewport.MSAA_DISABLED, 0.5],
]
const SLOW := 1.0 / 36.0            # s a frame: slower than this over a second, a step plainer (36 frames a second
                                    # are fluid for a camera's view; its sharpness counts more)
const FAST := 1.0 / 56.0            # s a frame: faster than this for RISE seconds, a step finer again
const RISE := 5.0
const LOOK_UP := 60.0               # degrees: the eye looks up at most this far, and down to straight under it
const LOOK_DOWN := -89.0
const LOOK_BACK := 6.0              # 1/s: how fast it turns ahead again after a double click
const AIM_PER_PX := 0.0022          # radians the aim moves for a pixel of the mouse (zoomed in: finer)
const AIM_UP := 75.0                # degrees: the aim up and down at most
const ZOOM_FOV := Vector2(7.5, 75.0)    # degrees: the wheel's view, top to bottom, from to (x8 at most: Adrian, the
                                        # mother's 360-degree camera zoomed)
const AIM_LEAD := 35.0              # degrees: the aim at most so far round from the glider's heading (pulled round
const AIM_LEAD_UP := 25.0           # with it as it turns), and so far up or down from its path: the nose's mark in view
const BEHIND := false               # flown by the mouse, the glider seen from behind (Adrian: the seat's view, not
                                    # this; kept for a replay or the like); false: from its seat
const CHASE := 30.0                 # m: seen from behind, the eye this far behind the glider (on the aim's line),
const CHASE_UP := 5.5               # and this far over it: the glider a little under the view's middle
const SEEN := 2                     # the glider's own layer: the sun lights it alone (the land's light is painted)
const PULSE_EVERY := 4.0            # s: the LiDAR's sweep runs out from the drone this often (vivid; a scan asked
                                    # for, B: once, in either style)
const PULSE_SPEED := 1200.0         # m/s
const SENSE_EVERY := 0.1            # s: the quadcopter's obstacle sensors read so often (quad.gd obstacles)
const SENSE_REACH := Vector2(15.0, 3.0)   # m: their bars show what is within 15 m (faster: within 3 s of its way),
const SENSE_RED := Vector2(5.0, 1.0)      # red within 5 m (or 1 s of its way),
const SENSE_BLINK := 2.0                  # blinking within 2 m
const AMBER := Color(1.0, 0.72, 0.18)
const RED := Color(1.0, 0.24, 0.16)
const ANIMAL := Color(1.0, 0.56, 0.12)   # an animal, as the sensors draw one (fauna.gd; the bible: orange)
const PERSON := Color(1.0, 0.16, 0.12)   # a person, as the sensors draw one (people.gd)
const TARGET := Color(1.0, 0.45, 0.85)
const PILLAR := 400.0               # m: the target's pillar, up from its place
const RADAR_LOOK_EL := 40.0         # degrees: the Mother's radar looks from the west this far up (radar.py's LOOK_EL)
const RADAR_SOFT := 15.0            # m under the radar's horizon: wholly in its shadow
const LOCK_TURN := 8.0              # 1/s: how fast the eye comes round to the target, kept on it

var scene: SceneData
var glider: Glider                  # what is flown: the eye is its (the glider's seat, or the quadcopter's camera)
var other: Glider = null            # and what else flies, seen in the view (the glider circling over its quadcopter)
var font: Font
var sub: SubViewport
var camera: Camera3D
var ready_to_show := false          # false: the scene has no land's picture, there is nothing to lay on the ground
var thermals_3d: Array[Node3D] = [] # one per thermal, as the scene lists them
var remember := true                # its place kept between starts (off for trials)
var adaptive := true                # its steps follow the frame rate (off for trials: their frames are not timed)
var quality := 0                    # the step of QUALITY it is drawn at
var full := false                   # filling the picture
var look_yaw := 0.0                 # radians: the eye turned right of the nose (to the left: below 0)
var look_pitch := 0.0               # radians: and up from it (down: below 0)
var aim_on := false                 # flown by the mouse (V)
var aim_yaw := 0.0                  # the aim: radians from the north, clockwise
var aim_pitch := 0.0                # and up from the level
var free_look := false              # the right button held: the eye looks round, the aim stays
var view_fov := FOV                 # degrees, top to bottom (the wheel: over the view, or flown by the mouse)
var _free := Vector2.ZERO           # how far the eye looks from the aim (right, up), radians
var model: MeshInstance3D           # the glider's model: seen from its quadcopter (other), or from behind (BEHIND)
var _full_before := false           # filling the picture before the mouse flew it
var lidar: Lidar                    # the LiDAR view (L)
var lidar_on := false
var plexus := true                  # the LiDAR's look (P; Adrian, 20 Dec, Crimson Desert's lines): its figures as
                                    # living webs, its frame's colours split and trembling; off: stick figures, clean
var radar: Node2D = null            # the Mother's radar (radar_layer.gd, on the map), when there is one: set_radar
var radar_shadow_ready := false     # the radar's shadow worked out and shown (_radar_shadow)
var radar_wanted := false           # L: her radar's picture instead of her camera in real light (the camera: at first)
var radar_view := false             # the ground as her radar has it (radar_view.gdshaderinc): flying her, not the LiDAR
var land_textures: Array = []      # the land's pictures from above, by rows and columns (the map lays them beyond itself)
var _land_low: Array = []           # their smaller copies (LAND_LOW), for their colours round about
var _lidar_set := false             # its ground told the surface's heights
var _ground_l: Array[MeshInstance3D] = []   # the LiDAR's ground: the surface's pieces in its look, on its layer
var _fine_l: MeshInstance3D         # (and the ground at 2 m: its outer mesh, its core)
var _fine_core_l: MeshInstance3D
var _canvas: Control                # what the marks are drawn on (the view's overlay)
var _cam: Camera3D                  # and the eye they are drawn for
var _radar_env: Environment         # the SAR's: no sky, no sun, no haze (Adrian, 15 Dec 2026: "is it realistic that
                                    # the sun and the sky are seen like that?"): the radar sees only its echoes
var _lidar_env: Environment         # the LiDAR's sky (calm, vivid), no fog: the camera's while it shows the LiDAR
var fixed := false                  # filling the screen for good (one view at a time: main.gd one_view): not moved,
                                    # resized nor made small; its cross goes to the map
var _view: TextureRect
var _static: ColorRect              # the radio link's static over the view, while it is weak (link_static.gdshader)
var robot: Object = null            # BOT-1 when it is out (main.gd), drawn: its body, its shots, its weapon
var _body: RobotBody
var quad_name := "QUAD-1"            # the quadcopter out, as the fleet names it (QUAD-2 once the first is lost)
var link := 1.0                     # the quadcopter's radio link to the mother (main.gd sets it): 1 clear, 0 lost
var _overlay: Control
var _frame: Control
var _area := Rect2()                # the picture's part of the window: it stays inside
var _ui := 1.0
var _placed := false                # put somewhere by hand (or remembered): it stays there
var _before := Rect2()              # where it was before it filled the picture
var _grab := 0
var _grab_from := Vector2.ZERO
var _grab_rect := Rect2()
var _h: PackedFloat32Array          # the surface's corners' heights (rows from the north)
var _nx := 0
var _ny := 0
var _step := 60.0
var _slow_at: Array[float] = []     # per step: the window's pixels it was too slow at (not taken again at so many)
var _timed := 0.0                   # the frames of the second being timed
var _frames := 0
var _fast_for := 0.0                # s: how long its frames have come fast
var _looking := false               # the view being dragged: the eye turns
var _look_back := false             # turning ahead again
var _env: Environment
var _sky: Sky                       # the painted view's sky
var photo := false                  # its sky photographed (PHOTO_DAY; K: the drawn one), the sun where it is in it
var day_flow := false               # the hour the real one (live_hour; the game's, not a trial's)
var hour_shift := 0.0               # h: N moves it on from the real one (Ctrl+N: back to it)
var _flow := 0.0                    # (s since it last moved)
var _photo_mat: ShaderMaterial      # (photo_sky.gdshader)
var _photo_tex := {}                # (name: its picture, those near the hour)
var _photo_img := {}                # (name: a picture read ahead, off the main thread)
var _shadow_task := -1              # (the radar's shadow being worked out: its task)
var _shadow_img: Image
var _photo_task := -1               # (the picture being read ahead: its task)
var _photo_lock := Mutex.new()
var _photo_horizon := {}            # (name: its colour at the horizon)
var _sky_sun: DirectionalLight3D    # its sun
var _sky_look: ShaderMaterial      # its look (sky.gdshader)
var _sky_dip := -1.0                # the horizon's dip it was last given (radians)
var _glider_sun: DirectionalLight3D # the light on the glider alone
var _horizon := HORIZON             # the sky's colour at the horizon, by the time of day
var _shade_bake: SubViewport        # the fog's shade from the mountains (fog_shade.gdshader), baked again when the
var _shade_mat: ShaderMaterial      # sun moves
var _fog_mat: ShaderMaterial
var sun_decl := SUN_DECL            # degrees: the sun's declination on the day (the game: the real date's, set_hour)
var photo_hour := 8.0               # the hour mid October's sun stands as this day's does (the photos: _photo_at)
var day_hour := 8.0                 # the time of day (h, the sun's: set_hour): a low morning sun (Adrian, 11 Dec:
                                    # "we can play with the sun... even a light day-night cycle")
var to_sun := Vector3(0, 0, 1)      # towards the sun then (the scene's east, north, up)
var to_moon := Vector3(0, 0, -1)    # and the moon (full: opposite it)
var _calm_sky: Sky                  # the calm LiDAR view's (muted, paling to its haze)
var _ground: Array[MeshInstance3D] = []   # the surface's pieces, and the land's picture on each
var _painted: Array[Material] = []
var _near: MeshInstance3D           # the ground round the eye at 20 m (land_near.gdshader), once the map is laid
var _near_n := Vector2i.ZERO        # its corners: columns, rows
var _near_at := Vector2i(-1, -1)    # its first on the ground's grid
var _ground_rg: ImageTexture        # the ground's heights as they are (RG8: ground.u16)
var _fine: MeshInstance3D           # the ground nearest the eye at 2 m (land_fine, lidar_fine), when the scene has it:
                                    # its outer mesh (4 m)
var _fine_core: MeshInstance3D      # and its core (2 m), drawn as it is
var _fine_painted: ShaderMaterial   # (its painted 3D: once the map is laid)
var _fine_img: Image                # the fine heights round it (RG8, FINE_WIN tiles each way), and their texture
var _fine_tex: ImageTexture
var _fine_win := Vector2i(-1, -1)   # their first tile (column, row)
var _fine_any := false              # any fine heights in them
var _fine_mesh := Vector4i.ZERO     # what the shaders were told: its first point, its points (0: none), its edge's step
var _fine_core_at := Vector4i.ZERO  # (and of its core: its first point, its points)
var _scan_at := -1.0                # s: when a scan was asked for (B), its sweep running out; below 0: none
var pulse := -1.0                   # what the LiDAR's shaders were told: how far the sweep is out (m; below 0: none),
var drone := Vector4.ZERO           # the drone's place (Godot's axes; w: 1 in the air)
var obstacles := PackedFloat32Array()   # what the quadcopter's sensors see (quad.gd obstacles; empty: none, flying the
var _sensed_at := -1.0              # glider or standing), and when they last read
var fauna := Fauna.new()            # the deer round the one flown (set down when the LiDAR is first on)
var _shots_heard := 0               # (BOT-1's shots: the fauna hears them)
var people := People.new()          # people on the paths near the strip (set walking when the LiDAR is first on)
var _beyond: MeshInstance3D
var _far_levels: Array[Dictionary] = []   # the land beyond's levels (far.json): x0, y1, cell, nx, ny, unit, h (its bytes)
var _far_mat: ShaderMaterial        # (none: the scene's edge carried on, smoothed, into the haze: _beyond_mesh)
var _fog: MeshInstance3D            # the sea of fog's top, kept round the eye
var fog_clock := -1.0               # s: its swells as at this time (trials); below 0: as time goes
var fog_deep := -INF                # m: how deep the eye is in it (its top over the eye, as the swells are there; below
                                    # 0: over it)
var _fog_t := 0.0                   # s: the time its swells were last drawn at
var _fog_field := PackedFloat32Array()   # its top before its swells, on its grid (fog.json; fog_base)
var _fog_field_n := Vector2i.ZERO
var fog_covers := false                 # fog.json's top over all of the land (tools/fog_field.py --cover): over it,
                                        # none of the painted land drawn
var _fog_field_at := Vector4.ZERO       # its first point (east, north: m), its spacing (m)
var _under_fog: Array[MeshInstance3D] = []   # the surface's squares wholly under its lowest (FOG_LOW): not drawn over it
var _over_fog := false              # (they are hidden)
var _block_high := PackedFloat32Array()   # the surface's highest in each block of BLOCK x BLOCK of its squares
var _block_n := Vector2i.ZERO
const BLOCK := 16
var _strip: MeshInstance3D
var _strip_lines: MeshInstance3D    # the strip's outline, in the LiDAR view
var target: Variant = null          # the place picked on the map (the scene's x, y, z), or null
var locked := false                 # the eye kept on it
var _target_3d: MeshInstance3D
var _bright: StandardMaterial3D     # lines in their own colours, no haze


func setup(a_scene: SceneData, a_glider: Glider, a_font: Font) -> void:
	scene = a_scene
	glider = a_glider
	font = a_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	land_textures = _land_textures()
	var land := land_textures
	if land.is_empty():
		visible = false
		return
	ready_to_show = true
	sub = SubViewport.new()
	sub.own_world_3d = true
	sub.msaa_3d = QUALITY[0][0]
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	_slow_at.resize(QUALITY.size())
	_slow_at.fill(INF)
	var sky_look := ShaderMaterial.new()   # (worked out by where the sun is: sky.gdshader; set_hour)
	sky_look.shader = load("res://shaders/sky.gdshader")
	_sky_look = sky_look
	var sky := Sky.new()
	sky.sky_material = sky_look
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true                      # the far land pales into the horizon: distance reads
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HORIZON
	env.fog_depth_begin = HAZE[0]
	env.fog_depth_end = HAZE[1]
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	_env = env
	_sky = sky
	sub.add_child(world)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = NEAR
	camera.far = FAR
	camera.cull_mask = CAMERA_LAYERS
	sub.add_child(camera)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR   # (lights the glider alone: the rest is unshaded)
	env.ambient_light_color = Color(0.78, 0.84, 0.92)
	env.ambient_light_energy = 0.55
	var sun := DirectionalLight3D.new()         # the time of day's sun (set_hour)
	sun.light_energy = 1.1
	_glider_sun = sun
	sun.light_cull_mask = SEEN
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sub.add_child(sun)
	_sky_sun = DirectionalLight3D.new()     # the scene's own sun (its picture is lit by it), in the sky only
	_sky_sun.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	_sky_sun.light_cull_mask = 0
	_sky_sun.light_angular_distance = 0.6
	_sky_sun.light_color = Color(1.0, 0.97, 0.9)
	sub.add_child(_sky_sun)
	var shell := StandardMaterial3D.new()
	shell.vertex_color_use_as_albedo = true
	shell.vertex_color_is_srgb = true
	shell.roughness = 0.35
	shell.cull_mode = BaseMaterial3D.CULL_DISABLED
	model = _add_mesh(_glider_mesh(), shell)
	model.layers = SEEN | Lidar.LAYER   # (seen by the LiDAR too)
	model.visible = false

	var painted := StandardMaterial3D.new()     # the land's picture as it is: its light is painted in it
	painted.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	painted.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	painted.texture_repeat = false
	painted.cull_mode = BaseMaterial3D.CULL_DISABLED
	_read_heights()
	_lay_fine()
	if FOG:
		_set_fog_field()
	_add_ground(land, painted)
	lidar = Lidar.new()
	lidar.scene_trees = scene.trees
	sub.add_child(lidar)
	lidar.setup(scene.dir, _h, _nx, _ny, scene.g_x0, scene.g_y1, _step)
	var plain := StandardMaterial3D.new()       # one colour per corner, no light
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _read_far():
		_beyond = _add_mesh(_far_mesh(), _far_mat)
		camera.far = FAR_VIEW
		_env.fog_depth_curve = HAZE_CURVE
	else:
		_beyond = _add_mesh(_beyond_mesh(), plain)
	if FOG:
		_lay_fog()
	if not scene.strip.is_empty():
		_strip = _add_mesh(_strip_mesh(), plain)
		_strip_lines = _add_mesh(_strip_outline(), _bright_lines(plain))
		_strip_lines.layers = Lidar.LAYER   # (the LiDAR's alone)
	var lines: StandardMaterial3D = plain.duplicate()   # a thermal: a column of hoops, their colour kept however far
	lines.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lines.disable_fog = true
	for t in scene.thermals:
		thermals_3d.append(_add_mesh(_thermal_hoops(t), lines))
		thermals_3d[-1].layers = 1 | Lidar.LAYER

	_view = TextureRect.new()
	_view.texture = sub.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.offset_top = TITLE
	_view.material = ShaderMaterial.new()   # (as a drone's camera sees: camera_feed.gdshader)
	(_view.material as ShaderMaterial).shader = load("res://shaders/camera_feed.gdshader")
	add_child(_view)
	_body = RobotBody.new(self, sub, _view)   # (its weapon drawn over the view, under the HUD)
	_static = ColorRect.new()
	_static.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static.set_anchors_preset(Control.PRESET_FULL_RECT)
	_static.offset_top = TITLE
	_static.material = ShaderMaterial.new()
	(_static.material as ShaderMaterial).shader = load("res://shaders/link_static.gdshader")
	_static.visible = false
	add_child(_static)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.offset_top = TITLE
	_overlay.draw.connect(_draw_hud)
	add_child(_overlay)
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_photo_sky()
	set_hour(day_hour)
	_recall()


func _show_which() -> void:             # the view not drawn while it is hidden
	if not ready_to_show:
		return
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	_overlay.queue_redraw()
	_frame.queue_redraw()


## The map's detailed blocks (the oblique render: pieces, as RtsMap.pieces_3d gives them; info, its frame) laid on
## the ground from the direction they were taken (land_ground.gdshader), where that camera saw the ground well, the
## more the nearer the eye looks the way that camera did; the picture from above under them, brought to the
## painting's colours place by place (beyond the painting, to tint: the map's for the land beyond).
func lay_map(pieces: Array, info: Dictionary, tint: Color) -> void:
	if not ready_to_show or info.is_empty():
		return
	var sn := sin(deg_to_rad(float(info.pitch)))
	var cs := cos(deg_to_rad(float(info.pitch)))
	# how well each corner of the surface was seen: how far its row on the picture climbs over the highest of the
	# ground in front of it (to the south, nearer that camera); under 0, hidden behind it
	var gain := PackedFloat32Array()
	gain.resize(_nx * _ny)
	var both := PackedFloat32Array()    # (and seen from the north: its rows over the ground to the north of it)
	both.resize(2 * _nx * _ny)
	for j in _nx:
		var top := -INF
		for i in range(_ny - 1, -1, -1):
			var s := (scene.g_y1 - i * _step) * sn + _h[i * _nx + j] * cs
			gain[i * _nx + j] = minf(s - top, 1000.0)
			both[2 * (i * _nx + j)] = gain[i * _nx + j]
			top = maxf(top, s)
		top = -INF
		for i in _ny:
			var s := -(scene.g_y1 - i * _step) * sn + _h[i * _nx + j] * cs
			both[2 * (i * _nx + j) + 1] = minf(s - top, 1000.0)
			top = maxf(top, s)
	var seen := ImageTexture.create_from_image(Image.create_from_data(_nx, _ny, false, Image.FORMAT_RGF,
			both.to_byte_array()))
	var fix := _land_fix(pieces, info, gain, Color(tint.r, tint.g, tint.b).srgb_to_linear())
	var fix_n := Vector2i(fix.get_width(), fix.get_height())
	if _far_mat != null:                # (the land beyond: the land's colours beyond the painting, as the scene's)
		var t := Color(tint.r, tint.g, tint.b).srgb_to_linear()
		_far_mat.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
	else:
		_beyond.mesh = _beyond_mesh(func(x: float, y: float) -> Color: return _fix_at(fix, x, y))
	fix.convert(Image.FORMAT_RGBAH)
	var fix_tex := ImageTexture.create_from_image(fix)
	var shader: Shader = load("res://shaders/land_ground.gdshader")
	var use := _overlapped(pieces.filter(func(p: Dictionary) -> bool: return is_equal_approx(float(p.k), 1.0))
			.slice(0, 6))
	var north := _north_painting()
	var use_n: Array = _overlapped(north.get("pieces", []).slice(0, 4))
	var paint := func(m: ShaderMaterial) -> void:   # (what both the whole surface and the ground round the eye read)
		m.set_shader_parameter("fix", fix_tex)
		m.set_shader_parameter("fix_at", Vector4(scene.g_x0, scene.g_y1, 2.0 * _step, 0.0))
		m.set_shader_parameter("fix_n", Vector2(fix_n))
		m.set_shader_parameter("seen", seen)
		m.set_shader_parameter("seen_at", Vector4(scene.g_x0, scene.g_y1, _step, 0.0))
		m.set_shader_parameter("seen_n", Vector2(_nx, _ny))
		m.set_shader_parameter("seen_ramp", SEEN_WELL)
		m.set_shader_parameter("frame", Vector4(float(info.u0), float(info.v0) + float(info.size) * sn,
				float(info.mpp), 0.0))
		m.set_shader_parameter("pitch_sc", Vector2(sn, cs))
		m.set_shader_parameter("paint_dir", _g(Vector3(0.0, cs, -sn)))
		m.set_shader_parameter("facing_ramp", FACING)
		m.set_shader_parameter("pieces", use.size())
		for n in use.size():
			m.set_shader_parameter("map%d" % n, use[n].tex)
			m.set_shader_parameter("at%d" % n, use[n].at)
			m.set_shader_parameter("fade%d" % n, use[n].fade)
		m.set_shader_parameter("frame_n", north.get("frame", Vector4.ZERO))
		m.set_shader_parameter("paint_dir_n", _g(Vector3(0.0, -cs, -sn)))
		m.set_shader_parameter("pieces_n", use_n.size())
		for n in use_n.size():
			m.set_shader_parameter("mapn%d" % n, use_n[n].tex)
			m.set_shader_parameter("atn%d" % n, use_n[n].at)
			m.set_shader_parameter("faden%d" % n, use_n[n].fade)
	for k in _ground.size():
		var m := ShaderMaterial.new()
		m.shader = shader
		var land: Material = _painted[k]
		m.set_shader_parameter("land", land.albedo_texture if land is StandardMaterial3D
				else land.get_shader_parameter("land"))
		paint.call(m)
		_painted[k] = m
		_ground[k].material_override = m
	_lay_near(paint)


## Pieces of a painting (each its texture, where it lies on its frame: at, its fade at the sides), each side that
## lies over a piece before it fading in over the overlap (its edge never seen: the map's pieces join so only at
## their blocks' edges).
func _overlapped(pieces: Array) -> Array:
	var out := []
	for n in pieces.size():
		var at: Vector4 = pieces[n].at
		var f: Vector4 = pieces[n].fade
		var mid := Vector2(at.x + at.z / 2.0, at.y + at.w / 2.0)
		var inside := [Vector2(at.x + 1.0, mid.y), Vector2(mid.x, at.y + 1.0), Vector2(at.x + at.z - 1.0, mid.y),
				Vector2(mid.x, at.y + at.w - 1.0)]
		for side in 4:
			if f[side] > 0.0:
				continue
			for m in n:
				var o: Vector4 = pieces[m].at
				if Rect2(o.x, o.y, o.z, o.w).has_point(inside[side]):
					f[side] = 32.0
		out.append({tex = pieces[n].tex, at = at, fade = f})
	return out


## The painting rendered from the north (maps_north/<block>/: the map's camera looking south, map.json's heading
## 180; tools/map_render.py --heading 180), for the 3D view alone: its frame (u0, v0 + size sin(pitch), mpp: the
## first block's) and its pieces (texture, where each lies on that frame, its fade: FEATHER at its block's edges).
## Empty when there is none.
func _north_painting() -> Dictionary:
	var root := scene.dir.path_join("maps_north")
	var dirs := DirAccess.open(root)
	if dirs == null:
		return {}
	var names := Array(dirs.get_directories())
	names.sort()
	var frame := Vector4.ZERO
	var first := {}
	var out := []
	for block: String in names:
		var text := FileAccess.get_file_as_string(root.path_join(block).path_join("map.json"))
		var data: Variant = JSON.parse_string(text) if text != "" else null
		if not (data is Dictionary) or float(data.get("heading", 0.0)) != 180.0 or float(data.get("mpp", 0.0)) <= 0.0:
			continue
		var sn := sin(deg_to_rad(float(data.pitch)))
		if first.is_empty():
			first = data
			frame = Vector4(float(data.u0), float(data.v0) + float(data.size) * sn, float(data.mpp), 0.0)
		elif not is_equal_approx(float(data.pitch), float(first.pitch)) or not is_equal_approx(float(data.mpp), frame.z):
			continue                    # (one picture plane, one pixel's size)
		var corner := (Vector2(float(data.u0) - frame.x, frame.y - float(data.v0) - float(data.size) * sn) / frame.z).round()
		for row: Array in data.pieces:
			for p: Dictionary in row:
				var img := Image.load_from_file(ProjectSettings.globalize_path(root.path_join(block).path_join(p.file)))
				if img == null or img.is_empty():
					return {}
				img.generate_mipmaps()
				var edge := func(at_edge: bool) -> float: return NORTH_FEATHER if at_edge else 0.0
				out.append({tex = ImageTexture.create_from_image(img),
						at = Vector4(corner.x + float(p.i), corner.y + float(p.j), float(p.nx), float(p.ny)),
						fade = Vector4(edge.call(int(p.i) == 0), edge.call(int(p.j) == 0),
								edge.call(int(p.i) + int(p.nx) >= int(data.width)),
								edge.call(int(p.j) + int(p.ny) >= int(data.height)))})
	return {} if out.is_empty() else {frame = frame, pieces = out}


## The ground round the eye at every one of its heights (20 m; land_near.gdshader), the land's picture from above
## and the painting on it as on the whole surface (paint: gives a material what they read). Made once: its mesh
## stays, its place on the ground's grid moves with the eye (_move_near). None for a land of more than 2 x 2 pieces.
func _lay_near(paint: Callable) -> void:
	var land := scene.land
	var rows: Array = land.pieces
	if rows.size() > 2 or (rows[0] as Array).size() > 2:
		return
	if _near == null:
		_near_n = Vector2i(mini(NEAR_N, 2 * (_nx - 1) + 1), mini(NEAR_N, 2 * (_ny - 1) + 1))
		_near = _add_mesh(_near_mesh(_near_n), null)
		_near.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))   # (its corners moved in the shader)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/land_near.gdshader")
	m.set_shader_parameter("heights", _ground_rg)
	m.set_shader_parameter("grid", Vector4(scene.g_x0, scene.g_y1, scene.g_cell, scene.g_unit))
	m.set_shader_parameter("grid_n", Vector2i(scene.g_nx, scene.g_ny))
	m.set_shader_parameter("near_n", _near_n)
	m.set_shader_parameter("morph", NEAR_MORPH)
	var both: Array[ShaderMaterial] = [m]
	if _fine != null:                   # (the ground at 2 m nearest the eye: coloured as this)
		_fine_painted = ShaderMaterial.new()
		_fine_painted.shader = load("res://shaders/land_fine.gdshader")
		both.append(_fine_painted)
	var cols_at: Array = land.cols_at
	var rows_at: Array = land.rows_at
	for mat in both:
		mat.set_shader_parameter("land_frame", Vector3(float(land.x0), float(land.y1), float(land.px)))
		mat.set_shader_parameter("land_cut", Vector2(float(cols_at[1]) if cols_at.size() > 2 else 1e9,
				float(rows_at[1]) if rows_at.size() > 2 else 1e9))
		for r in rows.size():
			for c in (rows[r] as Array).size():
				var piece: Dictionary = rows[r][c]
				mat.set_shader_parameter("land%d" % (r * 2 + c), land_textures[r][c])
				mat.set_shader_parameter("land_at%d" % (r * 2 + c), Vector4(float(piece.i), float(piece.j),
						float(piece.nx), float(piece.ny)))
		paint.call(mat)
	_near.material_override = m
	_near.visible = true
	_near_at = Vector2i(-1, -1)
	if _fine != null:
		_fine.material_override = _fine_painted
		_fine_core.material_override = _fine_painted


## The ground round the eye brought under it, in steps of two of its corners (the 40 m surface's: it meets that
## surface at its edge as it is), within the ground's grid; the whole surface told to sink its corners under that
## square out of sight but for its outermost ring of squares (40 m), where the two lie as one: along the edge the
## finer one has a corner in the middle of each of the other's sides, and two meshes meeting so leave pixels
## uncovered (a dotted line of sky); under it the whole surface is unbroken.
func _move_near(eye: Vector3) -> void:
	if _near == null or not _near.visible:
		return
	var span := _near_n - Vector2i.ONE
	var at := _near_origin(eye)
	if at == _near_at:
		return
	_near_at = at
	(_near.material_override as ShaderMaterial).set_shader_parameter("origin", at)
	var cut := Vector4(scene.g_x0 + at.x * scene.g_cell + _step, scene.g_y1 - (at.y + span.y) * scene.g_cell + _step,
			scene.g_x0 + (at.x + span.x) * scene.g_cell - _step, scene.g_y1 - at.y * scene.g_cell - _step)
	for m in _painted:
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("near_cut", cut)


func _near_origin(eye: Vector3) -> Vector2i:   # (its first corner on the ground's grid, for the eye there)
	var span := _near_n - Vector2i.ONE
	return Vector2i(
			clampi(2 * roundi(((eye.x - scene.g_x0) / scene.g_cell - span.x / 2.0) / 2.0), 0, 2 * (_nx - 1) - span.x),
			clampi(2 * roundi(((scene.g_y1 - eye.y) / scene.g_cell - span.y / 2.0) / 2.0), 0, 2 * (_ny - 1) - span.y))


## Its mesh (n: its corners, columns and rows): a vertex at each corner (x, z: its column and row; y 0) and two for
## each square (x, z: its north-west corner; y 1 and 2), which the shader puts at its corners as the square is cut;
## its triangles (nw, sw, 1) and (2, ne, se).
func _near_mesh(n: Vector2i) -> ArrayMesh:
	var corners := n.x * n.y
	var verts := PackedVector3Array()
	verts.resize(corners + 2 * (n.x - 1) * (n.y - 1))
	var index := PackedInt32Array()
	index.resize(6 * (n.x - 1) * (n.y - 1))
	for i in n.y:
		for j in n.x:
			verts[i * n.x + j] = Vector3(j, 0.0, i)
	var e := corners
	var k := 0
	for i in n.y - 1:
		for j in n.x - 1:
			var a := i * n.x + j
			verts[e] = Vector3(j, 1.0, i)
			verts[e + 1] = Vector3(j, 2.0, i)
			index[k] = a; index[k + 1] = a + n.x; index[k + 2] = e
			index[k + 3] = e + 1; index[k + 4] = a + 1; index[k + 5] = a + n.x + 1
			e += 2
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The ground nearest the eye at 2 m (fine.gdshaderinc), when the scene has it (data/<name>/fine/: the relief
## Blender draws): its meshes made once (grids moved in the shader: the outer of FINE_N points each way, every 2nd;
## the core of FINE_CORE), the shaders' global uniforms told the ground's grid; their material the painted 3D's
## (_lay_near) or the LiDAR's (set_lidar).
func _lay_fine() -> void:
	_ground_rg = ImageTexture.create_from_image(Image.create_from_data(scene.g_nx, scene.g_ny, false, Image.FORMAT_RG8,
			scene.ground))
	RenderingServer.global_shader_parameter_set("ground_rg", _ground_rg)
	RenderingServer.global_shader_parameter_set("ground_grid", Vector4(scene.g_x0, scene.g_y1, scene.g_cell, scene.g_unit))
	RenderingServer.global_shader_parameter_set("ground_n", Vector2i(scene.g_nx, scene.g_ny))
	RenderingServer.global_shader_parameter_set("fine_morph", FINE_MORPH)
	RenderingServer.global_shader_parameter_set("fine_mesh", _fine_mesh)
	RenderingServer.global_shader_parameter_set("fine_core", _fine_core_at)
	if scene.fine.is_empty() or (scene.g_nx - 1) * scene.FINE_PER < FINE_N or (scene.g_ny - 1) * scene.FINE_PER < FINE_N:
		return
	_fine = _add_mesh(_fine_grid((FINE_N - 1) / 2 + 1, 1.0), null)
	_fine_core = _add_mesh(_fine_grid(FINE_CORE, 0.0), null)
	for m: MeshInstance3D in [_fine, _fine_core]:
		m.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))   # (its points moved in the shader)
		m.visible = false
	var t := scene.fine_tile * FINE_WIN
	_fine_img = Image.create_empty(t, t, false, Image.FORMAT_RG8)
	_fine_tex = ImageTexture.create_from_image(_fine_img)
	RenderingServer.global_shader_parameter_set("fine_rg", _fine_tex)


func _fine_grid(n: int, y: float) -> ArrayMesh:     # n vertices each way (x, z: column, row; y: which mesh)
	var verts := PackedVector3Array()
	verts.resize(n * n)
	for i in n:
		for j in n:
			verts[i * n + j] = Vector3(j, y, i)
	var index := PackedInt32Array()
	index.resize(6 * (n - 1) * (n - 1))
	var k := 0
	for i in n - 1:
		for j in n - 1:
			var a := i * n + j
			index[k] = a; index[k + 1] = a + n; index[k + 2] = a + n + 1
			index[k + 3] = a; index[k + 4] = a + n + 1; index[k + 5] = a + 1
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The ground at 2 m brought under the eye, in steps of the 40 m surface's squares (so it meets either coarse surface
## along its lines: the 20 m one round the eye, land_near, in the painted 3D; the whole surface in the LiDAR's); the
## fine heights round it laid as it crosses into another tile, once they are read (on other threads, a tile ahead
## of it: scene_data.fine_ask; till then it waits in those it has); the coarse surfaces told to sink their corners
## under its square but for its outer ring (fine_sunk). Where none are near, none drawn.
func _move_fine(eye: Vector3) -> void:
	if _fine == null:
		return
	var k := scene.FINE_PER * STEP
	var span := FINE_N - 1
	var at := Vector2i(
			clampi(k * roundi(((eye.x - scene.g_x0) / scene.fine_cell - span / 2.0) / k), 0,
				((scene.g_nx - 1) * scene.FINE_PER - span) / k * k),
			clampi(k * roundi(((scene.g_y1 - eye.y) / scene.fine_cell - span / 2.0) / k), 0,
				((scene.g_ny - 1) * scene.FINE_PER - span) / k * k))
	var t := scene.fine_tile
	var win := Vector2i(at.x / t, at.y / t)
	for r in range(-1, FINE_WIN + 1):   # (and the tiles round them, a tile farther each way: read before it is there)
		for c in range(-1, FINE_WIN + 1):
			scene.fine_ask(win.y + r, win.x + c)
	if win != _fine_win:
		var ready := true
		for r in FINE_WIN:
			for c in FINE_WIN:
				ready = ready and scene.fine_ready(win.y + r, win.x + c)
		var d := (win - _fine_win).abs()
		if ready or _fine_win.x < 0 or maxi(d.x, d.y) > 1:   # (far: there at once, read here and now)
			_fine_win = win
			_fill_fine()
		else:                           # (its tiles still being read: it stays in those it has, as near the eye)
			var lo := _fine_win * t
			at = Vector2i(clampi(at.x, (lo.x + k - 1) / k * k, (lo.x + FINE_WIN * t - 1 - span) / k * k),
					clampi(at.y, (lo.y + k - 1) / k * k, (lo.y + FINE_WIN * t - 1 - span) / k * k))
	var painted := _fine_any and _fine.material_override != null and _near != null and _near.visible
	var sensed := _fine_any and lidar_on and _fine_l != null
	var on := painted or sensed
	_fine.visible = painted
	_fine_core.visible = painted
	if _fine_l != null:
		_fine_l.visible = sensed
		_fine_core_l.visible = sensed
	var mesh := Vector4i(at.x, at.y, FINE_N if on else 0, 1)   # (its edge: land_near's every corner; the LiDAR's
	# shaders meet their whole surface, every STEP-th: FINE_EDGE)
	if mesh != _fine_mesh:
		_fine_mesh = mesh
		RenderingServer.global_shader_parameter_set("fine_mesh", mesh)
	var cs := FINE_CORE - 1             # (the core round the eye, as near as it can be, well inside the outer)
	var core := Vector4i(
			clampi(k * roundi(((eye.x - scene.g_x0) / scene.fine_cell - cs / 2.0) / k), at.x + FINE_CORE_IN,
				(at.x + span - cs - FINE_CORE_IN) / k * k),
			clampi(k * roundi(((scene.g_y1 - eye.y) / scene.fine_cell - cs / 2.0) / k), at.y + FINE_CORE_IN,
				(at.y + span - cs - FINE_CORE_IN) / k * k),
			FINE_CORE if on else 0, 0)
	if core != _fine_core_at:
		_fine_core_at = core
		RenderingServer.global_shader_parameter_set("fine_core", core)


func _fill_fine() -> void:              # the fine heights of the tiles from _fine_win, into its texture
	var t := scene.fine_tile
	_fine_img.fill(Color(0.0, 0.0, 0.0))
	_fine_any = false
	for r in FINE_WIN:
		for c in FINE_WIN:
			var bytes := scene.fine_bytes(_fine_win.y + r, _fine_win.x + c)
			if not bytes.is_empty():
				_fine_img.blit_rect(Image.create_from_data(t, t, false, Image.FORMAT_RG8, bytes), Rect2i(0, 0, t, t),
						Vector2i(c * t, r * t))
				_fine_any = true
	_fine_tex.update(_fine_img)
	RenderingServer.global_shader_parameter_set("fine_win", Vector4i(_fine_win.x * t, _fine_win.y * t, FINE_WIN * t,
			FINE_WIN * t))


## Is the ground at 2 m drawn nearest the eye now, and where (its first point's place: x, y; its side, m)?
func fine_square() -> Vector3:
	if _fine == null or not _fine.visible:
		return Vector3.ZERO
	return Vector3(scene.g_x0 + _fine_mesh.x * scene.fine_cell, scene.g_y1 - _fine_mesh.y * scene.fine_cell,
			(FINE_N - 1) * scene.fine_cell)


## What brings the picture from above to the painting's colours, at every other corner of the surface (80 m; RGB,
## linear light, to multiply by): where the painting saw the ground well, its colour over the picture's own there
## (both their smaller copies: some 35 m round); where it did not (behind the crests, the steep north faces),
## filled in from round about; beyond the painting, tint. The finest piece of the map over a place is the one read.
func _land_fix(pieces: Array, info: Dictionary, gain: PackedFloat32Array, tint: Color) -> Image:
	var sn := sin(deg_to_rad(float(info.pitch)))
	var cs := cos(deg_to_rad(float(info.pitch)))
	var u0 := float(info.u0)
	var top := float(info.v0) + float(info.size) * sn
	var mpp := float(info.mpp)
	var refs := pieces.filter(func(p: Dictionary) -> bool: return p.low != null)
	refs.reverse()                      # (the finest last drawn: read first)
	var fx := (_nx + 1) / 2
	var fy := (_ny + 1) / 2
	var val := PackedColorArray()
	var wt := PackedFloat32Array()
	val.resize(fx * fy)
	wt.resize(fx * fy)
	for i2 in fy:
		var i := mini(i2 * 2, _ny - 1)
		var y := scene.g_y1 - i * _step
		for j2 in fx:
			var j := mini(j2 * 2, _nx - 1)
			var x := scene.g_x0 + j * _step
			var k := i2 * fx + j2
			var p := Vector2((x - u0) / mpp, (top - (y * sn + _h[i * _nx + j] * cs)) / mpp)
			var paint := Color(0, 0, 0, 0)
			for r: Dictionary in refs:
				var at: Vector4 = r.at
				var low: Image = r.low
				var q := Vector2((p.x - at.x) / at.z * low.get_width(), (p.y - at.y) / at.w * low.get_height())
				if q.x >= 1.0 and q.y >= 1.0 and q.x <= low.get_width() - 1.0 and q.y <= low.get_height() - 1.0:
					paint = SceneData.sample(low, q.x, q.y).srgb_to_linear()
					paint.a = 1.0
					break
			if paint.a == 0.0:          # (beyond the painting)
				val[k] = tint
				wt[k] = 1.0
				continue
			wt[k] = smoothstep(SEEN_WELL.x, SEEN_WELL.y, gain[i * _nx + j])
			if wt[k] > 0.0:
				var own := _land_colour(x, y).srgb_to_linear()
				val[k] = Color(clampf(paint.r / maxf(own.r, 0.003), 0.3, 3.0),
						clampf(paint.g / maxf(own.g, 0.003), 0.3, 3.0), clampf(paint.b / maxf(own.b, 0.003), 0.3, 3.0))
	var filled := _fill(val, wt, fx, fy)
	var out := Image.create(fx, fy, false, Image.FORMAT_RGBAF)
	for k in filled.size():
		var c := filled[k]
		c.a = 1.0
		out.set_pixel(k % fx, k / fx, c)
	return out


## A field's gaps filled in from round about (pull-push: averaged down to ever coarser grids by the weights, wt:
## 0 a gap, 1 known; then each grid's gaps taken from the coarser one, smoothly, coming back up).
func _fill(val: PackedColorArray, wt: PackedFloat32Array, w: int, h: int) -> PackedColorArray:
	if w <= 1 and h <= 1:
		return val
	var cw := (w + 1) / 2
	var ch := (h + 1) / 2
	var cval := PackedColorArray()
	var cwt := PackedFloat32Array()
	cval.resize(cw * ch)
	cwt.resize(cw * ch)
	for i in ch:
		for j in cw:
			var sum := Color(0, 0, 0, 0)
			var s := 0.0
			for di in 2:
				var row := mini(i * 2 + di, h - 1) * w
				for dj in 2:
					var e := row + mini(j * 2 + dj, w - 1)
					sum += val[e] * wt[e]
					s += wt[e]
			cval[i * cw + j] = sum / s if s > 0.0 else Color(0, 0, 0, 0)
			cwt[i * cw + j] = minf(s, 1.0)
	var coarse := _fill(cval, cwt, cw, ch)
	var out := PackedColorArray()
	out.resize(w * h)
	for i in h:
		var ci := clampf((i + 0.5) / 2.0 - 0.5, 0.0, ch - 1.0)
		var i0 := int(ci)
		var i1 := mini(i0 + 1, ch - 1)
		for j in w:
			var cj := clampf((j + 0.5) / 2.0 - 0.5, 0.0, cw - 1.0)
			var j0 := int(cj)
			var j1 := mini(j0 + 1, cw - 1)
			var a := cj - j0
			var up := coarse[i0 * cw + j0].lerp(coarse[i0 * cw + j1], a).lerp(
					coarse[i1 * cw + j0].lerp(coarse[i1 * cw + j1], a), ci - i0)
			out[i * w + j] = up.lerp(val[i * w + j], minf(wt[i * w + j], 1.0))
	return out


func _fix_at(fix: Image, x: float, y: float) -> Color:    # the field above at a place (RGB, to multiply by)
	return SceneData.sample(fix, (x - scene.g_x0) / (2.0 * _step) + 0.5, (scene.g_y1 - y) / (2.0 * _step) + 0.5)


## Kept inside the picture's part of the window (area); until it is put somewhere by hand, in its lower right corner.
func place(area: Rect2, ui: float) -> void:
	if not ready_to_show:
		return
	_area = area
	_ui = ui
	if full:
		_set_rect(area)
	elif _placed:
		_set_rect(Rect2(position, size))
	else:
		var w := minf(WIDE, area.size.x * 0.6)
		var s := Vector2(w, w * 0.625 + TITLE)
		_set_rect(Rect2(area.end - s - Vector2(12, 12), s))


## Put there by the desk's layout (desk.gd), as if by hand.
func put(r: Rect2) -> void:
	if not ready_to_show:
		return
	full = false
	_placed = true
	_set_rect(r)
	_remember()


func _set_rect(r: Rect2) -> void:       # inside the picture, on whole screen pixels; the view drawn at that size
	var s := r.size.clamp(SMALLEST.min(_area.size), _area.size)
	var p := r.position.clamp(_area.position, _area.end - s)
	position = (p * _ui).round() / _ui
	size = (s * _ui).round() / _ui
	while quality < QUALITY.size() - 1 and _pixels() >= _slow_at[quality]:   # (a step too slow at this size)
		quality += 1
	_draw_at_quality()
	_frame.queue_redraw()


func _pixels() -> float:                # the view's pixels on the screen
	return size.x * maxf(size.y - TITLE, 0.0) * _ui * _ui


func _draw_at_quality() -> void:
	sub.msaa_3d = QUALITY[quality][0]
	sub.size = Vector2i(((size - Vector2(0, TITLE)) * _ui * QUALITY[quality][1]).round()).max(Vector2i(2, 2))
	lidar.set_resolution(sub.size.y)
	_timed = 0.0                        # (a change makes a slow frame or two: the timing starts again)
	_frames = 0
	_fast_for = 0.0


func _process(delta: float) -> void:
	if not adaptive or not visible or not ready_to_show:
		return
	_timed += delta
	_frames += 1
	if _timed >= 1.0:
		judge(_timed / _frames, _timed)


## The frame rate of the last while (a frame's seconds, over so many seconds): too slow, a step plainer; fast for
## RISE seconds, a step finer, unless that step was too slow at a window this large.
func judge(frame_s: float, over: float) -> void:
	_timed = 0.0
	_frames = 0
	if frame_s > SLOW and quality < QUALITY.size() - 1:
		_slow_at[quality] = minf(_slow_at[quality], _pixels())
		quality += 1
		_draw_at_quality()
	elif frame_s < FAST and quality > 0:
		_fast_for += over
		if _fast_for >= RISE and _pixels() < 0.8 * _slow_at[quality - 1]:
			quality -= 1
			_draw_at_quality()
	else:
		_fast_for = 0.0


## Filling the picture, or back where it was.
func set_full(on: bool) -> void:
	if on == full or not ready_to_show:
		return
	full = on
	if on:
		_before = Rect2(position, size)
		_set_rect(_area)
		move_to_front()                 # (filling the desk: over the other windows)
	else:
		_placed = true
		_set_rect(_before)
	_remember()


func _bright_lines(plain: StandardMaterial3D) -> StandardMaterial3D:
	if _bright == null:
		_bright = plain.duplicate()
		_bright.disable_fog = true
	return _bright


## The target picked on the map (null: none): its pillar stands there; with none, the eye is free.
func set_target(where: Variant) -> void:
	if not ready_to_show:
		return
	target = where
	if _target_3d != null:
		_target_3d.queue_free()
		_target_3d = null
	if where == null:
		locked = false
	else:
		var plain := StandardMaterial3D.new()
		plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		plain.vertex_color_use_as_albedo = true
		plain.vertex_color_is_srgb = true
		plain.cull_mode = BaseMaterial3D.CULL_DISABLED
		_target_3d = _add_mesh(_target_mesh(where), _bright_lines(plain))
		_target_3d.layers = 1 | Lidar.LAYER
	_overlay.queue_redraw()
	_frame.queue_redraw()


func set_locked(on: bool) -> void:      # the eye kept on the target (flown by the mouse: the aim, the glider after it)
	locked = on and target != null
	if locked:
		_look_back = false
	_frame.queue_redraw()


## Flown by the mouse, or not: the view fills the picture while it is (and goes back after); the aim starts where
## the glider goes.
func set_aim(on: bool) -> void:
	if on == aim_on or not ready_to_show:
		return
	aim_on = on
	model.visible = on and BEHIND
	free_look = false
	_free = Vector2.ZERO
	if on:
		_full_before = full
		aim_yaw = glider.hdg
		aim_pitch = glider.path
		set_full(true)
	else:
		view_fov = FOV
		camera.fov = FOV
		look_yaw = 0.0
		look_pitch = 0.0
		if not _full_before:
			set_full(false)
	_overlay.queue_redraw()
	_frame.queue_redraw()


## The mouse moved (its screen pixels): the aim with it, as a picture's middle follows the hand, but never far
## round from the glider's way (the right button held: the eye only, all round). Moved sideways it lets the target
## go.
func aim_by(move: Vector2) -> void:
	var k := AIM_PER_PX * view_fov / FOV
	if free_look:
		_free.x = clampf(_free.x + move.x * k, -PI, PI)
		_free.y = clampf(_free.y - move.y * k, deg_to_rad(LOOK_DOWN), deg_to_rad(LOOK_UP))
		return
	var lead := deg_to_rad(AIM_LEAD)    # (kept round from the heading before it wraps: a flick never comes round)
	aim_yaw = fposmod(glider.hdg + clampf(wrapf(aim_yaw - glider.hdg, -PI, PI) + move.x * k, -lead, lead), TAU)
	aim_pitch = aim_pitch - move.y * k
	_lead()
	if locked and absf(move.x) > 3.0:
		set_locked(false)


func _lead() -> void:                   # the aim kept near the glider's way: as it turns, the aim is pulled round
	var lead := deg_to_rad(AIM_LEAD)
	var off := wrapf(aim_yaw - glider.hdg, -PI, PI)
	if absf(off) > lead:
		aim_yaw = fposmod(glider.hdg + signf(off) * lead, TAU)
	var up := deg_to_rad(AIM_LEAD_UP)
	if glider.kind() == "robot":        # (walked, its head: it looks down to its feet and up as a head does)
		aim_pitch = clampf(aim_pitch, deg_to_rad(-85.0), deg_to_rad(AIM_UP))
		return
	aim_pitch = clampf(aim_pitch, maxf(glider.path - up, -deg_to_rad(AIM_UP)), minf(glider.path + up, deg_to_rad(AIM_UP)))


func zoom_by(steps: float) -> void:     # the wheel: in (steps over 0) or out
	view_fov = clampf(view_fov * pow(0.88, steps), ZOOM_FOV.x, ZOOM_FOV.y)
	camera.fov = view_fov
	_overlay.queue_redraw()


func aim_dir() -> Vector3:              # where the aim points (Godot's frame)
	return Vector3(sin(aim_yaw) * cos(aim_pitch), sin(aim_pitch), -cos(aim_yaw) * cos(aim_pitch))


func _recall() -> void:                 # where it was left at the last start
	var cfg := ConfigFile.new()
	if not remember or cfg.load(MEMORY) != OK:
		return
	var r: Variant = cfg.get_value("window", "rect", null)
	if r is Rect2 and r.size.x > 1.0:
		position = r.position
		size = r.size
		_before = r
		_placed = true
		full = bool(cfg.get_value("window", "full", false))


func _remember() -> void:
	if not remember:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("window", "rect", _before if full else Rect2(position, size))
	cfg.set_value("window", "full", full)
	cfg.save(MEMORY)


# --- the window in the hand: moved, resized, filled, closed --------------------------------------------------------

func _edges_at(p: Vector2) -> int:      # the edges a press here would pull
	if full or fixed:
		return 0
	var e := 0
	if p.x < GRIP:
		e |= LEFT
	elif p.x > size.x - GRIP:
		e |= RIGHT
	if p.y < GRIP * 0.6:
		e |= TOP
	elif p.y > size.y - GRIP:
		e |= BOTTOM
	return e


func _button_at(p: Vector2) -> String:  # the title bar's buttons: "close", "full" or ""
	if p.y > TITLE or p.y < GRIP * 0.6:
		return ""
	if p.x > size.x - 30.0 and p.x < size.x - 2.0:
		return "close"
	if p.x > size.x - 60.0 and p.x <= size.x - 30.0 and not fixed:
		return "full"
	return ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index != MOUSE_BUTTON_LEFT:
			if e.pressed and e.position.y > TITLE and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
				zoom_by(1.0 if up else -1.0)   # (the camera's, not the map's)
			accept_event()
			return
		if not e.pressed:
			if _grab != 0:
				_grab = 0
				_remember()
			_looking = false
			mouse_default_cursor_shape = Control.CURSOR_ARROW
		elif _button_at(e.position) == "close":
			closed.emit()
		elif _button_at(e.position) == "full" or (e.double_click and e.position.y <= TITLE and not fixed):
			set_full(not full)
		elif _edges_at(e.position) != 0:
			_grab = _edges_at(e.position)
			_grab_from = e.global_position
			_grab_rect = Rect2(position, size)
		elif e.position.y <= TITLE:
			if not full:
				_grab = MOVE
				_grab_from = e.global_position
				_grab_rect = Rect2(position, size)
		elif e.double_click:                # in the view: ahead again
			_looking = false
			_look_back = true
			set_locked(false)
		else:                               # in the view: the eye turns as it is dragged (and is free of the target)
			_looking = true
			_look_back = false
			if locked:
				set_locked(false)
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		accept_event()
	elif e is InputEventMouseMotion:
		if _looking:
			look_by(e.relative)
			accept_event()
			return
		if _grab == 0:
			var edges := _edges_at(e.position)
			var shape := Control.CURSOR_ARROW
			if edges in [LEFT | TOP, RIGHT | BOTTOM]:
				shape = Control.CURSOR_FDIAGSIZE
			elif edges in [RIGHT | TOP, LEFT | BOTTOM]:
				shape = Control.CURSOR_BDIAGSIZE
			elif edges & (LEFT | RIGHT):
				shape = Control.CURSOR_HSIZE
			elif edges & (TOP | BOTTOM):
				shape = Control.CURSOR_VSIZE
			elif _button_at(e.position) != "":
				shape = Control.CURSOR_POINTING_HAND
			mouse_default_cursor_shape = shape
			return
		var d: Vector2 = e.global_position - _grab_from
		var r := _grab_rect
		if _grab == MOVE:
			r.position += d
		else:                           # an edge follows the pointer; the opposite one stays
			var smallest := SMALLEST.min(_area.size)
			if _grab & LEFT:
				var x := clampf(r.position.x + d.x, _area.position.x, r.end.x - smallest.x)
				r = Rect2(x, r.position.y, r.end.x - x, r.size.y)
			elif _grab & RIGHT:
				r.size.x = clampf(r.size.x + d.x, smallest.x, _area.end.x - r.position.x)
			if _grab & TOP:
				var y := clampf(r.position.y + d.y, _area.position.y, r.end.y - smallest.y)
				r = Rect2(r.position.x, y, r.size.x, r.end.y - y)
			elif _grab & BOTTOM:
				r.size.y = clampf(r.size.y + d.y, smallest.y, _area.end.y - r.position.y)
		_placed = true
		_set_rect(r)
		accept_event()


func _draw_frame() -> void:             # the title bar (its name, what it shows) and its two buttons: as the ground
	var w := size.x                     # station's windows (gcs_window.gd): fill, put away to the taskbar
	_frame.draw_rect(Rect2(0, 0, w, TITLE), BAR)
	_frame.draw_line(Vector2(0, TITLE - 0.5), Vector2(w, TITLE - 0.5), Color("30343b"), 1.0)
	_frame.draw_rect(Rect2(10, TITLE / 2.0 - 4.0, 8, 8), TITLE_DIM, false, 1.0)
	var title := (quad_name + "  ·  CAMERA") if other != null else "MOTHER  ·  EO 360"
	var modes: Array[String] = []
	if lidar_on:
		modes.append("LIDAR, CALM" if lidar.calm else "LIDAR, VIVID")
	elif radar_view:
		modes.append("SAR: WHAT SHE HAS SCANNED")
	if aim_on:
		modes.append("FLOWN BY THE MOUSE")
	if locked:
		modes.append("ON THE TARGET")
	_frame.draw_string(font, Vector2(26, TITLE / 2.0 + 4.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TITLE_INK)
	var x := 26.0 + font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
	var room := w - 60.0 - x - 8.0
	if not modes.is_empty() and room > 30.0:
		_frame.draw_string(font, Vector2(x, TITLE / 2.0 + 4.5), "  ·  ".join(modes), HORIZONTAL_ALIGNMENT_LEFT, room, 11,
				TITLE_DIM)
	for k in 2:
		if fixed and k == 0:            # (filling the screen for good: no square; its line goes to the map)
			continue
		var bx := w - 30.0 * (2 - k)
		_frame.draw_line(Vector2(bx + 0.5, 0), Vector2(bx + 0.5, TITLE - 1), Color("30343b"), 1.0)
		var c := Vector2(bx + 15.0, TITLE / 2.0)
		if k == 1:                      # put away
			_frame.draw_line(c + Vector2(-5, 0.5), c + Vector2(5, 0.5), TITLE_DIM, 1.0)
		elif full:                      # back
			_frame.draw_rect(Rect2(c + Vector2(-5, -2), Vector2(7, 7)), TITLE_DIM, false, 1.0)
			_frame.draw_polyline(PackedVector2Array([c + Vector2(-2, -2), c + Vector2(-2, -5), c + Vector2(5, -5),
					c + Vector2(5, 2), c + Vector2(2, 2)]), TITLE_DIM, 1.0)
		else:                           # fill
			_frame.draw_rect(Rect2(c + Vector2(-5, -5), Vector2(10, 10)), TITLE_DIM, false, 1.0)
	_frame.draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), FRAME, false, 1.0)


func show_view(on: bool) -> void:
	if not ready_to_show:
		return
	visible = on
	_show_which()
	_timed = 0.0
	_frames = 0


## The eye turned by a drag of so many pixels (the window's own, as its size): as if the picture were dragged by the
## hand, the place under the pointer staying under it (to the right: the eye turns left; down: it looks up).
func look_by(drag: Vector2) -> void:
	var per := deg_to_rad(view_fov) / maxf(size.y - TITLE, 1.0)   # radians a pixel (zoomed in: finer)
	look_yaw = wrapf(look_yaw - drag.x * per, -PI, PI)
	look_pitch = clampf(look_pitch + drag.y * per, deg_to_rad(LOOK_DOWN), deg_to_rad(LOOK_UP))
	_look_back = false


## The LiDAR view on or off, calm or vivid: the ground's shape instead of the land's picture, the trees and
## buildings. False when the scene has no LiDAR data (tools/export_lidar.py).
## A scan (B, in the LiDAR): a sweep out from the drone now, lighting the ground, the trees and the buildings as it
## passes (in the vivid style one runs every PULSE_EVERY s by itself; in the calm one only this).
func scan() -> void:
	_scan_at = Time.get_ticks_msec() / 1000.0


## The Mother's radar (radar_layer.gd): her 360-degree camera then shows the ground as it has it (Adrian, 13 Dec
## 2026: "the mother has no other vision than the camera in real light, where the clouds and the sun are seen, and
## the SAR, so under her with the 360 camera you can see strictly what you have scanned"): the radar's picture laid
## on the relief where she has scanned, black elsewhere; the sky as it is; no sea of fog (the radar sees through it).
## Flying the quadcopter, its own camera's view as before; the LiDAR's as before.
func set_radar(r: Node2D, info: Dictionary) -> void:
	if r == null or not r.ok or r.pic == null:
		return
	radar = r
	var sp := sin(deg_to_rad(float(info.pitch)))
	RenderingServer.global_shader_parameter_set("radar_pic", r.pic)
	var a: Rect2 = r.pic_at
	RenderingServer.global_shader_parameter_set("radar_pic_at", Vector4(a.position.x, a.position.y, a.size.x, a.size.y))
	RenderingServer.global_shader_parameter_set("radar_seen", r.seen_tex)
	var s: Rect2 = r.seen_at
	RenderingServer.global_shader_parameter_set("radar_seen_at", Vector4(s.position.x, s.position.y, s.size.x, s.size.y))
	RenderingServer.global_shader_parameter_set("radar_frame", Vector4(float(info.u0),
			float(info.v0) + float(info.size) * sp, float(info.mpp), deg_to_rad(float(info.pitch))))
	if _shadow_task == -1 and not scene.ground.is_empty():   # (-2: made)
		var pitch := deg_to_rad(float(info.pitch))
		_shadow_task = WorkerThreadPool.add_task(_radar_shadow.bind(pitch))


## The radar's shadow (Adrian, 13 Dec 2026: "do the radar shadow on the slopes too"), on the ground's grid, in the
## background: 0 where no echo comes back to her, 1 where it does. Two shadows: the ground the ridges hide from her
## (she looks from the west, RADAR_LOOK_EL up, as tools/harta/radar.py draws her), and the ground the map's slanting
## view does not see (from the south, its pitch down: the radar's picture there is the ridge's in front, stretched).
func _radar_shadow(pitch: float) -> void:
	var nx := scene.g_nx
	var ny := scene.g_ny
	var g := scene.ground
	var h := PackedFloat32Array()
	h.resize(nx * ny)
	for k in nx * ny:
		h[k] = g.decode_u16(k * 2) * scene.g_unit
	var out := PackedByteArray()
	out.resize(nx * ny)
	out.fill(255)
	var dw := scene.g_cell * tan(deg_to_rad(RADAR_LOOK_EL))
	for i in ny:                                    # her look: along each row, eastwards
		var k := i * nx
		var hz := -INF
		for j in nx:
			var z := h[k + j]
			hz = maxf(hz - dw, z)
			if hz - z > 1.0:
				out[k + j] = int(255.0 * clampf(1.0 - (hz - z - 1.0) / RADAR_SOFT, 0.0, 1.0))
	var ds := scene.g_cell * tan(pitch)
	var hzs := PackedFloat32Array()
	hzs.resize(nx)
	hzs.fill(-INF)
	for i in range(ny - 1, -1, -1):                 # the map's view: along each column, northwards (rows from the north)
		var k := i * nx
		for j in nx:
			var z := h[k + j]
			var hz := maxf(hzs[j] - ds, z)
			hzs[j] = hz
			if hz - z > 1.0:
				out[k + j] = mini(out[k + j], int(255.0 * clampf(1.0 - (hz - z - 1.0) / RADAR_SOFT, 0.0, 1.0)))
	_shadow_img = Image.create_from_data(nx, ny, false, Image.FORMAT_L8, out)
	_radar_shadow_done.call_deferred()


func _radar_shadow_done() -> void:
	if _shadow_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_shadow_task)
	_shadow_task = -2
	RenderingServer.global_shader_parameter_set("radar_lit", ImageTexture.create_from_image(_shadow_img))
	RenderingServer.global_shader_parameter_set("radar_lit_at", Vector4(scene.g_x0, scene.g_y1, scene.g_cell, 1.0))
	radar_shadow_ready = true


func _radar_view_now() -> void:
	var on := radar_wanted and radar != null and other == null and not lidar_on
	if on != radar_view:
		radar_view = on
		RenderingServer.global_shader_parameter_set("radar_view", Vector4(1.0 if on else 0.0, 0.0, 0.0, 0.0))
		if on and _radar_env == null:   # (the land not scanned the background's own colour: not seen at all; Adrian:
			_radar_env = Environment.new()  # "those black mountains should not be seen")
			_radar_env.background_mode = Environment.BG_COLOR
			_radar_env.background_color = Color(0.015, 0.02, 0.025).srgb_to_linear()   # (radar_layer.gd NODATA, as the
											# ground shows it)
			_radar_env.fog_enabled = false
		camera.environment = _radar_env if on else (_lidar_env if lidar_on else null)
		_frame.queue_redraw()


func set_lidar(on: bool, calm := true) -> bool:
	if not ready_to_show or (on and not lidar.load_data()):
		return false
	if on and not _lidar_set:
		_lidar_set = true
		var low := INF
		var high := -INF
		for z in _h:
			low = minf(low, z)
			high = maxf(high, z)
		lidar.set_ground(scene.g_x0, scene.g_y1, scene.g_cell, low, high)
		for g in _ground:               # (the LiDAR's own ground: the same meshes, its look, on its layer)
			var m := _add_mesh(g.mesh, lidar.ground_material)
			m.layers = Lidar.LAYER
			_ground_l.append(m)
		if _fine != null:
			_fine_l = _add_mesh(_fine.mesh, lidar.fine_material)
			_fine_core_l = _add_mesh(_fine_core.mesh, lidar.fine_material)
			for m: MeshInstance3D in [_fine_l, _fine_core_l]:
				m.custom_aabb = _fine.custom_aabb
				m.layers = Lidar.LAYER
				m.visible = false
	lidar_on = on
	if on:
		lidar.set_calm(calm)
		if people.walkers.is_empty():
			people.start(scene, lidar.roads())
	for m in _ground_l:
		m.visible = on
	if _fine_l != null and not on:
		_fine_l.visible = false
		_fine_core_l.visible = false
	lidar.visible = on
	if on:                              # (the camera shows the LiDAR's world, under its sky: one view drawn, not two)
		if _lidar_env == null:
			_lidar_env = Environment.new()
		lidar_environment(_lidar_env)
		lidar.set_resolution(sub.size.y)
	camera.environment = _lidar_env if on else null
	camera.cull_mask = LIDAR_LAYERS if on else CAMERA_LAYERS
	_feed_look()
	_frame.queue_redraw()
	_overlay.queue_redraw()
	return true


## The LiDAR's look on (the webs and the split, trembling frame) or off (stick figures, the frame clean).
func set_plexus(on: bool) -> void:
	plexus = on
	_feed_look()
	_overlay.queue_redraw()


func _feed_look() -> void:
	(_view.material as ShaderMaterial).set_shader_parameter("glitch", 1.0 if plexus and lidar_on else 0.0)


## The LiDAR's sky: calm, muted, paling to its haze; vivid, the dark.
func lidar_environment(env: Environment) -> void:
	if lidar.calm and _calm_sky == null:
		var look := ProceduralSkyMaterial.new()
		look.sky_top_color = Lidar.CALM_SKY.linear_to_srgb()    # (the shader's haze is in linear light: the sky's
		look.sky_horizon_color = Lidar.CALM_HAZE.linear_to_srgb()   # colours are taken as sRGB; so they meet)
		look.sky_curve = 0.25
		look.ground_horizon_color = look.sky_horizon_color
		look.ground_bottom_color = look.sky_horizon_color
		look.sun_angle_max = 0.0
		look.sun_curve = 0.0
		_calm_sky = Sky.new()
		_calm_sky.sky_material = look
	env.background_mode = Environment.BG_SKY if lidar.calm else Environment.BG_COLOR
	env.background_color = Lidar.SKY
	env.sky = _calm_sky
	env.fog_enabled = false


## The eye brought to where the glider is and turned as it is turned, then as it looks round.
func refresh(show_thermals: bool) -> void:
	if not ready_to_show:
		return
	if aim_on:
		_aim_camera()
	else:
		_seat_camera()
	if not visible:                     # (hidden: its eye still where it is, for its view on the map; nothing drawn)
		return
	if not BEHIND:                      # the glider seen from its quadcopter, where it circles
		model.visible = other != null
		if other != null:
			var ox := other.axes()
			model.transform = Transform3D(Basis(_g(ox[1]), _g(ox[2]), _g(-ox[0])), _g(Vector3(other.x, other.y, other.z)))
	var eye := _eye()
	if aim_on:                          # (the eye behind the glider)
		eye = Vector3(camera.position.x, -camera.position.z, camera.position.y)
	var near_most := NEAR
	if _far_mat != null:                # (seeing 300 km: the nearest drawn as far as it can be, for the depth's sake)
		near_most = NEAR_HIGH
		if model.visible:
			near_most = minf(near_most, 0.5 * camera.position.distance_to(model.position))
		var t := smoothstep(1500.0, 7000.0, eye.z)
		_env.fog_depth_begin = lerpf(HAZE_LOW[0], HAZE_HIGH[0], t)
		_env.fog_depth_end = lerpf(HAZE_LOW[1], HAZE_HIGH[1], t)
	_radar_view_now()
	_fog_at(eye)
	camera.near = clampf((eye.z - _surface_height(eye.x, eye.y) - STRIP_UP) * 0.4, 0.3, maxf(near_most, 0.3))
	if glider.kind() == "robot":        # (BOT-1's eye: its own legs seen, looking down)
		camera.near = 0.3
	if _body != null:
		_body.update(robot, glider.kind() == "robot" and aim_on, clampf(get_process_delta_time(), 0.0, 0.1))
	if _fog != null and _fog.visible and fog_deep < 0.0:   # (just over the fog: its top not cut away under the eye)
		camera.near = minf(camera.near, maxf(0.3, -fog_deep * 0.4))
	_two_worlds(eye)
	_move_near(eye)
	_move_fine(eye)
	if lidar_on:
		lidar.update(eye)
		var now := Time.get_ticks_msec() / 1000.0
		pulse = -1.0 if lidar.calm else fmod(now, PULSE_EVERY) * PULSE_SPEED
		if _scan_at >= 0.0 and now - _scan_at < PULSE_EVERY:
			pulse = (now - _scan_at) * PULSE_SPEED
		RenderingServer.global_shader_parameter_set("lidar_pulse", pulse)
		drone = Vector4(glider.x, glider.z, -glider.y, 1.0 if glider.state == Glider.AIR else 0.0)
		RenderingServer.global_shader_parameter_set("drone_at", drone)   # (what it is about to hit: obstacle)
		var way := glider.velocity()
		RenderingServer.global_shader_parameter_set("drone_way", Vector4(way.x, way.z, -way.y, 0.0))
		var walked := glider.kind() == "robot"
		lidar.set_walker(walked, eye)       # (BOT-1: every tree round it, lines and solid crowns, by chunks)
		lidar.show_hulls(Vector3(glider.x, glider.y, glider.z), way.length(),   # (the trees it would hit, as lines)
				not walked and glider.touches_trees() and glider.state == Glider.AIR)
		lidar.ground_param("rings", 0.0)    # (the sensor's rings near the ground taken out: Adrian, 18 Dec 2026, "the
											# white lines in half circles... wouldn't it be less disturbing without
											# them?")
	if glider.state == Glider.AIR and glider.touches_trees():   # (the quadcopter's obstacle sensors, either view)
		var now := Time.get_ticks_msec() / 1000.0
		if _sensed_at < 0.0 or now - _sensed_at >= SENSE_EVERY:
			_sensed_at = now
			obstacles = glider.obstacles(_sense_reach())
	else:
		obstacles = PackedFloat32Array()
		_sensed_at = -1.0
	_static.visible = link < 0.98
	if _static.visible:
		(_static.material as ShaderMaterial).set_shader_parameter("amount", 1.0 - link)
	for k in thermals_3d.size():
		var t := scene.thermals[k]
		thermals_3d[k].visible = (show_thermals
				and Vector2(t.x - glider.x, t.y - glider.y).length_squared() < THERMALS_NEAR * THERMALS_NEAR)
	_overlay.queue_redraw()


## The sea of fog (FOG; the painted view's: the LiDAR sees through it): its top a surface round the eye out to the
## horizon (fog_sea.gdshader), rings finer near the eye, lifted by its swells as they drift (fog_top.gdshaderinc),
## lit by the sun from their slopes, grey-blue where the mountains keep the sun off it (fog_shade.gdshader, baked once
## over the scene's surface); opaque. The land's shaders fade the ground into it at its shore (fog_over).
## The fog's top before its swells, varying (fog.json), for the game and the graphics card; before the land is laid
## (its pieces split by it).
func _set_fog_field() -> void:
	var field := Image.create_from_data(2, 2, false, Image.FORMAT_RF, PackedFloat32Array([FOG_TOP, FOG_TOP, FOG_TOP,
			FOG_TOP]).to_byte_array())  # (with no fog.json: level)
	var field_at := Vector4(0.0, 0.0, 1.0e6, 0.0)
	if not scene.fog.is_empty():
		field = Image.create_from_data(int(scene.fog.nx), int(scene.fog.ny), false, Image.FORMAT_RF,
				scene.fog_tops.to_byte_array())
		field_at = Vector4(float(scene.fog.x0), float(scene.fog.y1), float(scene.fog.cell), 0.0)
		fog_covers = bool(scene.fog.get("covers", false))
	_fog_field = scene.fog_tops if not scene.fog.is_empty() else PackedFloat32Array([FOG_TOP, FOG_TOP, FOG_TOP, FOG_TOP])
	_fog_field_n = Vector2i(field.get_width(), field.get_height())
	_fog_field_at = field_at
	RenderingServer.global_shader_parameter_set("fog_field", ImageTexture.create_from_image(field))
	RenderingServer.global_shader_parameter_set("fog_field_at", field_at)
	_fog_picture("fog_sky", 1.0)        # its top lit by the sky alone (Blender's: tools/fog_sky_bake.py)
	_fog_picture("fog_depth", 0.0)      # how thick it is (tools/fog_field.py)
	_fog_picture("fog_volume", 1.0, true)   # it as a volume over the land, seen from above (Cycles'):
	                                    # tools/fog_volume_bake.py; colour)


## A picture over all of its field, as a global for its shaders (name + "_at": its west, north edges, its side (m),
## 1 when there is one); without it, one texel of the value given.
func _fog_picture(name: String, none: float, colour := false) -> void:
	var img := Image.create(1, 1, false, Image.FORMAT_RGB8 if colour else Image.FORMAT_L8)
	img.fill(Color(none, none, none))
	var at := Vector4(0.0, 0.0, 1.0e6, 0.0)
	var text := FileAccess.get_file_as_string(scene.dir.path_join(name + ".json"))
	if text != "":
		var info: Dictionary = JSON.parse_string(text)
		var pic := Image.load_from_file(ProjectSettings.globalize_path(scene.dir.path_join(name + ".png")))
		if pic != null and not pic.is_empty():
			pic.convert(Image.FORMAT_RGB8 if colour else Image.FORMAT_L8)
			pic.generate_mipmaps()      # (far off, a pixel over many of its: no shimmer)
			img = pic
			at = Vector4(float(info.x0), float(info.y1), float(info.side), 1.0)
	RenderingServer.global_shader_parameter_set(name, ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_set(name + "_at", at)


## A photographed sky (Adrian, 12 Dec: "an upgrade on the artistic side, using outside things": skies from Poly
## Haven; "I don't see the clouds above": on GL Compatibility too, by default; "start with the day cycle": a series
## through the day, PHOTO_DAY; K: the drawn sky, sky.gdshader, again). set_hour picks the two either side of the hour
## and fades one into the other; the fog melts into their colour at the horizon.
func _photo_sky() -> void:
	_photo_mat = ShaderMaterial.new()
	_photo_mat.shader = load("res://shaders/photo_sky.gdshader")
	day_hour = live_hour() if day_flow else PHOTO_START
	set_photo(true)


## The photographed sky on or off (K).
func set_photo(on: bool) -> void:
	photo = on and _photo_mat != null
	_sky.sky_material = _photo_mat if photo else _sky_look
	_env.tonemap_exposure = PHOTO_EXPOSURE if photo else 1.0
	set_hour(day_hour)


## The hour as it is now for the player (Adrian, 12 Dec: "let's make the local time live... even if it is pitch dark
## when the player plays... not that relevant, as he mostly stays on the maps and the LiDAR", then "on remote
## desktop too... the local time of the PC of the one who plays"): the computer's own clock (its time zone; the
## summer time's hour taken off, so noon by it is about the sun's), N's shift on it; moved every 10 s (the sun goes
## on 0.04 degrees in that time; its shade on the fog is baked again each time). Over remote desktop, the clock of
## the computer the game runs on: the player's own when the connection passes on their time zone (Windows: "time
## zone redirection").
## The sun's own hour at the scene (Adrian, 12 Dec: "do the 20 minutes' correction"): UTC and SUN_AHEAD_H, its
## noon some 19 minutes after its zone's clock's.
func live_hour() -> float:
	var t := Time.get_datetime_dict_from_system()
	var dst: bool = t.get("dst", false)
	var now := Time.get_unix_time_from_system()
	var standard := roundi((Time.get_unix_time_from_datetime_dict(t) - now) / 60.0) - (60 if dst else 0)   # (min)
	var h: float = float(t.hour) + t.minute / 60.0 + t.second / 3600.0 - (1.0 if dst else 0.0)
	if standard == 120:
		h = now / 3600.0 + SUN_AHEAD_H
	return fposmod(h + hour_shift, 24.0)


func flow_time(delta: float) -> void:
	_flow += delta
	if _flow < 10.0:
		return
	_flow = 0.0
	set_hour(live_hour())


func _photo_picture(name: String) -> Texture2D:
	if _photo_tex.has(name):
		return _photo_tex[name]
	if _photo_task >= 0:                # (one being read: let it finish first)
		WorkerThreadPool.wait_for_task_completion(_photo_task)
		_photo_task = -1
	_photo_lock.lock()
	var img: Image = _photo_img.get(name)
	_photo_img.erase(name)
	_photo_lock.unlock()
	if img == null:
		img = Image.load_from_file(ProjectSettings.globalize_path("res://data/skies/%s.png" % name))
	if img == null or img.is_empty():
		return null
	var sum := Color(0, 0, 0)
	var y := img.get_height() / 2 - 4
	for x in range(0, img.get_width(), 16):
		sum += img.get_pixel(x, y)
	_photo_horizon[name] = sum * (16.0 / img.get_width())
	_photo_tex[name] = ImageTexture.create_from_image(img)
	return _photo_tex[name]


func _photo_read_ahead(name: String) -> void:      # (the next picture read off the main thread, before it is needed)
	_photo_lock.lock()
	var busy := _photo_tex.has(name) or _photo_img.has(name) or _photo_task >= 0
	_photo_lock.unlock()
	if busy:
		return
	_photo_task = WorkerThreadPool.add_task(_photo_read.bind(name))


func _photo_read(name: String) -> void:            # (on a worker thread)
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://data/skies/%s.png" % name))
	_photo_lock.lock()
	_photo_img[name] = img
	_photo_lock.unlock()


func _photo_done() -> void:                         # (a reading finished: its task let go of)
	if _photo_task >= 0 and WorkerThreadPool.is_task_completed(_photo_task):
		WorkerThreadPool.wait_for_task_completion(_photo_task)
		_photo_task = -1


func _exit_tree() -> void:
	if _shadow_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_shadow_task)
		_shadow_task = -1
	if _photo_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_photo_task)
		_photo_task = -1


## The two photographs either side of the hour, turned so their sun (or moon) stands where ours is (g, gm: towards
## them, as Godot has it): returns the colour at the horizon.
func _photo_at(g: Vector3, gm: Vector3) -> Color:
	_photo_done()
	var n := PHOTO_DAY.size()
	var h := photo_hour if photo_hour >= PHOTO_DAY[0][1] else photo_hour + 24.0   # (past midnight: hours over 24)
	var i := 0
	while i < n - 1 and h >= PHOTO_DAY[i + 1][1]:
		i += 1
	var a: Array = PHOTO_DAY[i]
	var b: Array = PHOTO_DAY[(i + 1) % n]
	var hb: float = b[1] + (24.0 if i + 1 == n else 0.0)   # (after the last, the dawn again)
	var t := smoothstep(0.0, 1.0, clampf((h - a[1]) / (hb - a[1]), 0.0, 1.0))
	var pa := _photo_picture(a[0])
	var pb := _photo_picture(b[0])
	var sun := atan2(-g.x, g.z) / TAU
	var moon := atan2(-gm.x, gm.z) / TAU
	for m: ShaderMaterial in [_photo_mat, _fog_mat]:   # (the fog's far edge melts into it: photo_sky.gdshaderinc)
		if m == null:
			continue
		m.set_shader_parameter("sky_a", pa)
		m.set_shader_parameter("sky_b", pb)
		m.set_shader_parameter("turn_a", float(a[2]) - (moon if a.size() > 3 and a[3] else sun))
		m.set_shader_parameter("turn_b", float(b[2]) - (moon if b.size() > 3 and b[3] else sun))
		m.set_shader_parameter("blend", t)
	var next: String = PHOTO_DAY[(i + 2) % n][0]
	var near := [a[0], b[0], next]
	_photo_read_ahead(next)
	for name: String in _photo_tex.keys():           # (only those near the hour kept: the laptop's memory)
		if not near.has(name):
			_photo_tex.erase(name)
	_photo_lock.lock()
	for name: String in _photo_img.keys():
		if not near.has(name):
			_photo_img.erase(name)
	_photo_lock.unlock()
	var ca: Color = _photo_horizon.get(a[0], HORIZON)
	var cb: Color = _photo_horizon.get(b[0], HORIZON)
	var c := ca.lerp(cb, t)
	return Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0))


## The time of day (Adrian, 11 Dec: "the mountains have no shadows any more... under the fog we only have the LiDAR
## view... so we can play with the sun... even a light day-night cycle"): the sun on its path that day (mid October,
## the scene's latitude); low, warm light on the fog (its broad swells, the long shade of the mountains on it,
## fog_shade.gdshader baked again), a warmer sky at the horizon, the land's painted colours a little warmed and
## darkened (fog_top.gdshaderinc's day_land), the glider lit by it. At night (Adrian, 12 Dec: "now do the night with
## the moon") a full moon, opposite the sun: the fog, the land and the glider lit by it, dim and cool.
var _fog_day := Color(1.0, 1.0, 1.0)   # the light on the fog's top, as the hour is (the day's, the dusk's, the moon's):
                                    # inside it, what is left of it


func set_hour(h: float) -> void:
	day_hour = fposmod(h, 24.0)
	if day_flow:
		sun_decl = decl_today()
	var t := deg_to_rad(15.0 * (day_hour - 12.0))
	var lat := deg_to_rad(LATITUDE)
	var dec := deg_to_rad(sun_decl)
	to_sun = Vector3(-cos(dec) * sin(t), sin(dec) * cos(lat) - cos(dec) * cos(t) * sin(lat),
			sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(t)).normalized()
	to_moon = -to_sun
	var up := rad_to_deg(asin(to_sun.z))
	photo_hour = _october_hour(up)
	var low := 1.0 - smoothstep(3.0, 30.0, up)     # (1: at the horizon; 0: 30 degrees up and higher)
	var dim := smoothstep(-6.0, 2.0, up)            # (dawn, dusk: the sun under the horizon, the light dim and cool)
	var dark := smoothstep(-6.0, -14.0, up)         # (night: the sky dark, the moon's light)
	var light := Color(1.0, 0.97, 0.92).lerp(Color(1.0, 0.84, 0.66), low)
	var sunlight := light
	light = Color(0.46, 0.5, 0.62).lerp(light, dim).lerp(MOON_LIGHT, dark)
	var lit := _lifted(to_sun).lerp(_lifted(to_moon), smoothstep(0.25, 0.75, dark)).normalized()
	var g := _g(lit)                                # (the light: from the sun, from the moon at night)
	var turn := Transform3D(Basis.looking_at(-g, Vector3.UP if absf(g.y) < 0.99 else Vector3.BACK), Vector3.ZERO)
	if _sky_sun != null:
		_sky_sun.transform = turn
		_sky_sun.light_color = light
		_glider_sun.transform = turn
		_glider_sun.light_color = light
		_glider_sun.light_energy = lerpf(lerpf(1.1, 0.8, low), 0.3, dark)
	_fog_day = (Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.96, 0.9), 0.5 * low) * lerpf(0.55, 1.0, dim)).lerp(
			MOON_LIGHT * 0.12, dark)
	_horizon = HORIZON.lerp(Color(0.95, 0.9, 0.85), 0.5 * low)
	_horizon = _horizon * lerpf(0.6, 1.0, dim) * lerpf(1.0, 0.15, dark)
	if photo:                           # (the pictures turned so their sun stands where the sun's path has it)
		_horizon = _photo_at(_g(_lifted(to_sun)), _g(to_moon))
		for m: ShaderMaterial in [_photo_mat, _fog_mat]:   # (its own sun, where ours is: under the horizon at
			if m == null:                   # dawn, at dusk; the moon, opposite; their halos on the fog's far edge too)
				continue
			m.set_shader_parameter("sun_dir", _g(to_sun))
			m.set_shader_parameter("sun_light", Vector3(sunlight.r, sunlight.g, sunlight.b) * (1.0 - dark))
			m.set_shader_parameter("moon_dir", _g(to_moon))
	if _sky_look != null:
		var sky_light := light * lerpf(1.0, 0.6, dark)   # (at night its sun drawn where the moon is: the moon;
		                                # fog_sea.gdshader's drawn_light the same)
		_sky_look.set_shader_parameter("horizon", Vector3(_horizon.r, _horizon.g, _horizon.b))
		_sky_look.set_shader_parameter("zenith", Vector3(SKY_TOP.r, SKY_TOP.g, SKY_TOP.b) * lerpf(1.0, 0.12, dark))
		_sky_look.set_shader_parameter("sun_light", Vector3(sky_light.r, sky_light.g, sky_light.b))
		_sky_look.set_shader_parameter("low", low * (1.0 - dark))
	if _env != null:
		_env.fog_light_color = _horizon
		_env.ambient_light_color = Color(0.78, 0.84, 0.92).lerp(Color(0.85, 0.8, 0.78), 0.5 * low) \
				* lerpf(0.6, 1.0, dim) * lerpf(1.0, 0.35, dark)
	RenderingServer.global_shader_parameter_set("fog_sun", Vector4(g.x, g.y, g.z, 1.0 - dim + dark))
	RenderingServer.global_shader_parameter_set("day_light", Vector4(light.r, light.g, light.b,
			lerpf(1.0, 0.88, low) * lerpf(0.7, 1.0, dim) * lerpf(1.0, 0.4, dark)))
	if _shade_mat != null:
		_shade_mat.set_shader_parameter("to_sun", g)
		_shade_bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _fog_mat != null:
		_fog_mat.set_shader_parameter("horizon", Vector3(_horizon.r, _horizon.g, _horizon.b))
		_fog_mat.set_shader_parameter("photo", photo)
		var drawn := light * lerpf(1.0, 0.6, dark)   # (the drawn sky's, as _sky_look's: its far edge melts into it)
		_fog_mat.set_shader_parameter("drawn_light", Vector3(drawn.r, drawn.g, drawn.b))
		_fog_mat.set_shader_parameter("low", low * (1.0 - dark))


## The sun's declination today (Adrian, 12 Dec: "do the sun by the real date too"), from the computer's date: from
## -23.4 degrees at the winter solstice to +23.4 at the summer one (its noon 21 to 68 degrees up here).
func decl_today() -> float:
	var d := Time.get_datetime_dict_from_system()
	var day := Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day}) \
			- Time.get_unix_time_from_datetime_dict({"year": d.year, "month": 1, "day": 1})
	return -23.44 * cos(TAU / 365.0 * (day / 86400.0 + 10.0))


## The hour mid October's sun stands as high as the sun does now (up, degrees), on the same side of noon: the
## photographs (PHOTO_DAY, placed by October's sun) follow the sun's height on any day. Near the horizon (from 18
## degrees under it, a night's darkest twilight, to 10 over it) the same height; higher, this day's noon becomes
## October's (36.5 degrees); lower, its midnight October's (52.5 under), stretched or squeezed between.
func _october_hour(up: float) -> float:
	var lat := LATITUDE
	var top := 90.0 - lat + sun_decl                # (this day's noon, midnight)
	var bottom := lat + sun_decl - 90.0
	var o_top := 90.0 - lat + SUN_DECL              # (October's)
	var o_bottom := lat + SUN_DECL - 90.0
	var e := up
	if up > 10.0:
		e = 10.0 + (up - 10.0) * (o_top - 10.0) / maxf(top - 10.0, 0.1)
	elif up < -18.0:
		e = -18.0 + (up + 18.0) * (o_bottom + 18.0) / minf(bottom + 18.0, -0.1)
	e = clampf(e, o_bottom, o_top)
	var rl := deg_to_rad(lat)
	var rd := deg_to_rad(SUN_DECL)
	var c := (sin(deg_to_rad(e)) - sin(rl) * sin(rd)) / (cos(rl) * cos(rd))
	var off := rad_to_deg(acos(clampf(c, -1.0, 1.0))) / 15.0   # (hours from noon)
	return 12.0 - off if day_hour < 12.0 else 12.0 + off


func _lifted(v: Vector3) -> Vector3:    # (a light at least a degree up: from under the horizon it would light the fog
	if v.z >= sin(deg_to_rad(1.0)):      # from below)
		return v
	return Vector3(v.x, v.y, 0.0).normalized() * cos(deg_to_rad(1.0)) + Vector3(0, 0, sin(deg_to_rad(1.0)))


func _lay_fog() -> void:
	var rings := PackedFloat32Array([0.0, 4.0])
	while rings[rings.size() - 1] < FAR_VIEW * 1.05:
		rings.append(rings[rings.size() - 1] * 1.06)
	var n := 160
	var verts := PackedVector3Array([Vector3.ZERO])   # (its middle, then each ring)
	for k in range(1, rings.size()):
		for j in n:
			verts.append(Vector3(cos(TAU * j / n) * rings[k], 0.0, sin(TAU * j / n) * rings[k]))
	var index := PackedInt32Array()
	for j in n:
		index.append_array([0, 1 + j, 1 + (j + 1) % n])
	for k in range(1, rings.size() - 1):
		var r0 := 1 + (k - 1) * n
		for j in n:
			var j1 := (j + 1) % n
			index.append_array([r0 + j, r0 + n + j, r0 + n + j1, r0 + j, r0 + n + j1, r0 + j1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var disc := ArrayMesh.new()
	disc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var bake := SubViewport.new()       # (the shade, once: a texel for each corner of the scene's surface)
	bake.size = lidar._surface_n
	bake.disable_3d = true
	bake.transparent_bg = false
	bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rect := ColorRect.new()
	rect.size = Vector2(lidar._surface_n)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/fog_shade.gdshader")
	sm.set_shader_parameter("heights", lidar._heights)
	sm.set_shader_parameter("surface_n", lidar._surface_n)
	sm.set_shader_parameter("step_m", lidar._surface.z)
	rect.material = sm
	_shade_bake = bake
	_shade_mat = sm
	bake.add_child(rect)
	add_child(bake)
	RenderingServer.global_shader_parameter_set("fog_shade", bake.get_texture())
	RenderingServer.global_shader_parameter_set("fog_shade_at", Vector4(lidar._surface.x, lidar._surface.y,
			lidar._surface.z, 0.0))
	var m := ShaderMaterial.new()
	_fog_mat = m
	m.shader = load("res://shaders/fog_sea.gdshader")
	if _far_mat != null:                # (beyond the scene it drops with the earth's curve, as the land there does)
		m.set_shader_parameter("scene_box", _far_mat.get_shader_parameter("scene_box"))   # (earth_r: the shader's own)
	_fog = _add_mesh(disc, m)
	_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fog.custom_aabb = AABB(Vector3(-4e5, -2e4, -4e5), Vector3(8e5, 4e4, 8e5))   # (its corners moved in the shader)
	_block_n = Vector2i((_nx - 2) / BLOCK + 1, (_ny - 2) / BLOCK + 1)   # (the surface's highest, block by block)
	_block_high.resize(_block_n.x * _block_n.y)
	_block_high.fill(-INF)
	for i in _ny:
		for j in _nx:
			var b := mini(i / BLOCK, _block_n.y - 1) * _block_n.x + mini(j / BLOCK, _block_n.x - 1)
			_block_high[b] = maxf(_block_high[b], _h[i * _nx + j])


## The sea of fog as the eye is: over it, its top round the eye (the land's haze as it was); in it (a swell over the
## eye too), white, the more the deeper (FOG_SEEN over FOG_DEEP), the sky too. None in the LiDAR view.
func _fog_at(eye: Vector3) -> void:
	if _sky_look != null:               # (the horizon's dip, seen from so high over the fog: the sky's gradient from it)
		var dip := sqrt(2.0 * maxf(eye.z - fog_base(eye.x, eye.y), 0.0) / EARTH_R)
		if absf(dip - _sky_dip) > 0.0005:
			_sky_dip = dip
			_sky_look.set_shader_parameter("dip", sin(dip))
		_sky_look.set_shader_parameter("thin", smoothstep(2500.0, 12000.0, eye.z))
	if _fog == null:
		return
	_fog_t = fog_clock if fog_clock >= 0.0 else Time.get_ticks_msec() / 1000.0
	var clear := radar_view or lidar_on     # (the radar and the LiDAR see through the fog)
	RenderingServer.global_shader_parameter_set("fog_sea", Vector4(FOG_TOP, _fog_t, 0.0 if clear else 1.0, 0.0))
	fog_deep = fog_top_at(eye.x, eye.y) - eye.z
	var deep := fog_deep
	_fog.visible = not clear and deep < FOG_DEEP
	_fog.position = Vector3(eye.x, fog_base(eye.x, eye.y), -eye.y)
	if deep > 0.0 and not radar_view:
		var k := smoothstep(0.0, FOG_DEEP, deep)
		_env.fog_light_color = _horizon.lerp(fog_inside(deep, eye.z - scene.surface_at(eye.x, eye.y)),
				smoothstep(0.0, 4.0, deep))
		_env.fog_depth_begin = 0.0
		_env.fog_depth_end = FOG_SEEN[0] * pow(FOG_SEEN[1] / FOG_SEEN[0], k)
		_env.fog_depth_curve = 1.0
		_env.fog_sky_affect = smoothstep(0.0, 8.0, deep)
	else:
		_env.fog_light_color = _horizon
		_env.fog_depth_curve = HAZE_CURVE if _far_mat != null else 1.0
		_env.fog_sky_affect = 0.0
		if _far_mat == null:
			_env.fog_depth_begin = HAZE[0]
			_env.fog_depth_end = HAZE[1]


## The fog's colour seen from inside it (deep: m under its top; over: m over the ground): white at its top, cold grey
## halfway down to the ground, a heavy gloom at it (FOG_WHITE, FOG_GREY, FOG_GLOOM), as lit as the hour has it.
func fog_inside(deep: float, over: float) -> Color:
	var f := clampf(deep / maxf(deep + over, 1.0), 0.0, 1.0)   # (0: at its top; 1: at the ground)
	var c := FOG_WHITE.lerp(FOG_GREY, smoothstep(0.0, 0.5, f)) if f < 0.5 \
			else FOG_GREY.lerp(FOG_GLOOM, smoothstep(0.5, 1.0, f))
	return c * _fog_day


## Two worlds (Adrian, 10 Dec: "split everything into 2 worlds rendered separately, one over the fog and one under
## it"): over the fog, the land wholly under its lowest is not drawn (its top hides it): the surface's squares there
## (_under_fog), and the ground round the eye when all of it is; deep in it, nothing of the painted world (it is all
## white); between the two, and in the LiDAR's view (it sees through the fog), all of it.
func _two_worlds(eye: Vector3) -> void:
	if _fog == null:
		return
	var clear := radar_view
	var over := not clear and fog_deep < 0.0
	if over != _over_fog:
		_over_fog = over
		for m in (_ground if fog_covers else _under_fog):
			m.visible = not over
	if fog_covers:                      # (all of the land under it: over it, none of the painted land drawn; Adrian,
		if _beyond != null:             # 10 Dec: "our rendering is very limited ... only the fog seen"; each frame:
			_beyond.visible = not over      # shown again under it)
		if _strip != null:
			_strip.visible = not over
	if lidar_on:                        # (the LiDAR sees through the fog: its world only)
		camera.cull_mask = LIDAR_LAYERS
	else:
		camera.cull_mask = 0 if not clear and fog_deep >= FOG_DEEP else CAMERA_LAYERS
	if _near == null or _near.material_override == null:
		return
	var low := false
	if over and fog_covers:
		low = true
	elif over:                          # (the ground round the eye: the square it would lie on, all under the fog?)
		var at := _near_origin(eye) / STEP
		var span := (_near_n - Vector2i.ONE) / STEP
		var o := Vector2(scene.g_x0, scene.g_y1)
		low = _high_in(at.x, at.y, at.x + span.x, at.y + span.y) < _fog_low_in(o.x + at.x * _step,
				o.y - (at.y + span.y) * _step, o.x + (at.x + span.x) * _step, o.y - at.y * _step) - FOG_NEAR_LOW
	if _near.visible == low:
		_near.visible = not low
		_near_at = Vector2i(-1, -1)
		if low:                         # (the whole surface no longer sunk under it)
			for m in _painted:
				if m is ShaderMaterial:
					(m as ShaderMaterial).set_shader_parameter("near_cut", Vector4.ZERO)


func _high_in(j0: int, i0: int, j1: int, i1: int) -> float:   # the surface's highest over its corners so (by blocks)
	var high := -INF
	for bi in range(clampi(i0 / BLOCK, 0, _block_n.y - 1), clampi(i1 / BLOCK, 0, _block_n.y - 1) + 1):
		for bj in range(clampi(j0 / BLOCK, 0, _block_n.x - 1), clampi(j1 / BLOCK, 0, _block_n.x - 1) + 1):
			high = maxf(high, _block_high[bi * _block_n.x + bj])
	return high


## The fog's top at a place (east, north: m), as its swells are now (FOG_SWELLS; fog_top.gdshaderinc's fog_swell,
## the same numbers, the same hash: where it is drawn).
func fog_top_at(x: float, north: float) -> float:
	var h := fog_base(x, north)
	for s: Array in FOG_SWELLS:
		var size: float = s[0]
		var drift: Vector2 = s[2]
		var change: float = s[3]
		var turn: float = s[4]
		var stretch: float = s[6]       # (stretched along the wind: bands)
		var along := Vector2(cos(turn), -sin(turn))
		var across := Vector2(sin(turn), cos(turn))
		if stretch > 1.0:
			var d := drift.normalized()
			along = d / stretch
			across = Vector2(-d.y, d.x)
		var q := (Vector2(x, north) - drift * _fog_t) / size
		var p := Vector2(along.dot(q), across.dot(q))
		var n := _fog_noise(p.x, p.y, _fog_t * change, change > 0.0)
		if s[5]:                        # (billowed, its creases soft)
			n = sqrt((2.0 * n - 1.0) * (2.0 * n - 1.0) + 0.25)
		h += (n - 0.5) * 2.0 * float(s[1])
	return h


static func _fog_noise(x: float, y: float, z: float, changes: bool) -> float:   # (fog_top.gdshaderinc's fog_noise)
	if not changes:
		return _fog_simplex(x, y, -1)
	var cz := floorf(z)
	var f := z - cz
	var u := f * f * f * (f * (f * 6.0 - 15.0) + 10.0)
	return lerpf(_fog_simplex(x, y, int(cz)), _fog_simplex(x, y, int(cz) + 1), u)


static func _fog_simplex(x: float, y: float, z: int) -> float:   # (fog_top.gdshaderinc's: a simplex noise, 0 to 1)
	const F2 := 0.3660254038
	const G2 := 0.2113248654
	var cx := floorf(x + (x + y) * F2)
	var cy := floorf(y + (x + y) * F2)
	var x0 := x - cx + (cx + cy) * G2
	var y0 := y - cy + (cx + cy) * G2
	var ox := 1 if x0 > y0 else 0
	var i := int(cx)
	var j := int(cy)
	return 0.5 + 37.5 * (_fog_corner(x0, y0, i, j, z) + _fog_corner(x0 - ox + G2, y0 - (1 - ox) + G2, i + ox,
			j + 1 - ox, z) + _fog_corner(x0 - 1.0 + 2.0 * G2, y0 - 1.0 + 2.0 * G2, i + 1, j + 1, z))


static func _fog_corner(x: float, y: float, i: int, j: int, z: int) -> float:
	var t := 0.5 - x * x - y * y
	if t <= 0.0:
		return 0.0
	var a := _fog_hash(i, j, z) * 6.2831853
	return t * t * t * t * (cos(a) * x + sin(a) * y)


static func _fog_hash(x: int, y: int, z: int) -> float:   # (fog_top.gdshaderinc's: 32 bits, as the graphics card's)
	var h := (((x + 1048576) * 0x8da6b343) ^ ((y + 1048576) * 0xd8163841) ^ ((z + 1048576) * 0xcb1ab31f)) & 0xFFFFFFFF
	h ^= h >> 15
	h = (h * 0x2c1b3c6d) & 0xFFFFFFFF
	h ^= h >> 12
	h = (h * 0x297a2d39) & 0xFFFFFFFF
	h ^= h >> 15
	return float(h >> 8) / 16777216.0


## Its top's height at a place before its swells (m): its field between its points (fog.json; level without it).
## As fog_top.gdshaderinc's fog_base, to the millimetre: a cubic B-spline (past its edge, its edge's, rising:
## FOG_PAST).
func fog_base(x: float, north: float) -> float:
	var n := _fog_field_n
	if n.x < 2:
		return FOG_TOP
	var ux := (x - _fog_field_at.x) / _fog_field_at.z
	var uy := (_fog_field_at.y - north) / _fog_field_at.z
	var gx := clampf(ux, 0.0, n.x - 1.0)
	var gy := clampf(uy, 0.0, n.y - 1.0)
	var cx := mini(int(floor(gx)), n.x - 2)
	var cy := mini(int(floor(gy)), n.y - 2)
	var wx := _bspline(gx - cx)
	var wy := _bspline(gy - cy)
	var h := 0.0
	for r in 4:
		var row := clampi(cy - 1 + r, 0, n.y - 1) * n.x
		var v := 0.0
		for q in 4:
			v += _fog_field[row + clampi(cx - 1 + q, 0, n.x - 1)] * wx[q]
		h += v * wy[r]
	return h \
			+ minf(FOG_PAST * _fog_field_at.z * Vector2(ux - gx, uy - gy).length(), FOG_PAST_MOST)


static func _bspline(f: float) -> Array[float]:   # (a cubic B-spline's weights: fog_top.gdshaderinc's fog_bspline)
	var g := 1.0 - f
	return [g * g * g / 6.0, (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0,
			(-3.0 * f * f * f + 3.0 * f * f + 3.0 * f + 1.0) / 6.0, f * f * f / 6.0]


## Its top's lowest (before its swells) over a rectangle (west, south, east, north: m): its field's points round it
## (the B-spline's reach: one more each way).
func _fog_low_in(w: float, s: float, e: float, n: float) -> float:
	var nn := _fog_field_n
	if nn.x < 2:
		return FOG_TOP
	var j0 := clampi(int(floor((w - _fog_field_at.x) / _fog_field_at.z)) - 1, 0, nn.x - 1)
	var j1 := clampi(int(ceil((e - _fog_field_at.x) / _fog_field_at.z)) + 1, 0, nn.x - 1)
	var i0 := clampi(int(floor((_fog_field_at.y - n) / _fog_field_at.z)) - 1, 0, nn.y - 1)
	var i1 := clampi(int(ceil((_fog_field_at.y - s) / _fog_field_at.z)) + 1, 0, nn.y - 1)
	var low := INF
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			low = minf(low, _fog_field[i * nn.x + j])
	return low


## How far the eye sees in the painted view: past FOG_SEEN's first, over the fog (or with none), the haze's.
func seen_far() -> float:
	return _env.fog_depth_end


func _eye() -> Vector3:                 # where the eye is: the glider, a little over the surface at least
	if glider.kind() == "robot":        # (BOT-1's head: 1 m over its middle, Robot.EYE_M over the ground)
		return Vector3(glider.x, glider.y, glider.z + 1.0)
	return Vector3(glider.x, glider.y, maxf(glider.z + 1.0, _surface_height(glider.x, glider.y) + EYE))


## Flown by the mouse: the eye looks where the aim points (the right button: all round), from the seat: the head
## turned in the glider towards it, so the horizon tilts as the glider banks (BEHIND: from behind the glider, on the
## aim's line through it, the horizon level); on the target, the aim turned towards it.
func _aim_camera() -> void:
	var dt := clampf(get_process_delta_time(), 0.001, 0.1)   # (none yet before the first frame)
	if locked and target != null:
		var want := atan2(target.x - glider.x, target.y - glider.y)
		aim_yaw = fposmod(aim_yaw + wrapf(want - aim_yaw, -PI, PI) * (1.0 - exp(-LOCK_TURN * dt)), TAU)
	_lead()
	if not free_look:
		_free = _free.lerp(Vector2.ZERO, 1.0 - exp(-LOOK_BACK * dt))
	var yaw := aim_yaw + _free.x
	var pit := clampf(aim_pitch + _free.y, deg_to_rad(LOOK_DOWN), deg_to_rad(LOOK_UP))
	if glider.kind() == "quad":         # (its camera tipped with it, diving nose down, its rotors off: a stoop)
		pit = clampf(pit + glider.pitch, deg_to_rad(LOOK_DOWN), deg_to_rad(LOOK_UP))
	var b := Basis(Vector3.UP, -yaw) * Basis(Vector3.RIGHT, pit)
	look_yaw = wrapf(yaw - glider.hdg, -PI, PI)        # (how far from the nose, for what reads it)
	look_pitch = pit - glider.pitch
	if not BEHIND:                      # the way to look, in the seat's frame (x right, y up, z back): the head so
		var ax := glider.axes()         # turned, the seat banked and pitched as the glider is
		var seat := Basis(_g(ax[1]), _g(ax[2]), _g(-ax[0]))
		var l := seat.transposed() * -b.z
		look_yaw = atan2(l.x, -l.z)
		look_pitch = atan2(l.y, Vector2(l.x, l.z).length())
		camera.transform = Transform3D(seat * Basis(Vector3.UP, -look_yaw) * Basis(Vector3.RIGHT, look_pitch), _g(_eye()))
		return
	var ax := glider.axes()
	var at := _g(Vector3(glider.x, glider.y,
			maxf(glider.z, _surface_height(glider.x, glider.y) + STRIP_UP + Glider.GEAR_M)))
	model.transform = Transform3D(Basis(_g(ax[1]), _g(ax[2]), _g(-ax[0])), at)
	var eye := at + b.z * CHASE + b.y * CHASE_UP
	eye.y = maxf(eye.y, _surface_height(eye.x, -eye.z) + EYE)
	camera.transform = Transform3D(b, eye)


func _seat_camera() -> void:            # the eye turned as the glider is, then as it looks round
	if _look_back:
		var k := 1.0 - exp(-LOOK_BACK * get_process_delta_time())
		look_yaw = lerpf(look_yaw, 0.0, k)
		look_pitch = lerpf(look_pitch, 0.0, k)
		if absf(look_yaw) < 0.002 and absf(look_pitch) < 0.002:
			look_yaw = 0.0
			look_pitch = 0.0
			_look_back = false
	var ax := glider.axes()
	var eye := _eye()
	var seat := Basis(_g(ax[1]), _g(ax[2]), _g(-ax[0]))
	var keep: Variant = target if locked and target != null else null
	if keep != null:                    # the eye brought round to the target, and kept on it
		var l := seat.inverse() * (_g(Vector3(keep.x, keep.y, keep.z)) - _g(eye))         # (the seat's: x right, y up,
		var want_yaw := atan2(l.x, -l.z)                                                  # z back)
		var want_pitch := clampf(atan2(l.y, Vector2(l.x, l.z).length()), deg_to_rad(LOOK_DOWN), deg_to_rad(LOOK_UP))
		var k := 1.0 - exp(-LOCK_TURN * minf(get_process_delta_time(), 0.1))
		look_yaw = wrapf(look_yaw + wrapf(want_yaw - look_yaw, -PI, PI) * k, -PI, PI)
		look_pitch = lerpf(look_pitch, want_pitch, k)
	camera.transform = Transform3D(seat * Basis(Vector3.UP, -look_yaw) * Basis(Vector3.RIGHT, look_pitch), _g(eye))


# --- the world ---------------------------------------------------------------------------------------------------

func _g(v: Vector3) -> Vector3:         # the scene's east, north, up -> Godot's x, y (up), z (to the south)
	return Vector3(v.x, v.z, -v.y)


func _land_textures() -> Array:         # the land's pieces, as the scene lists them (read as files: nothing for the
	var out := []                       # editor to import); none when one of them is missing
	if scene.land.is_empty() or not scene.land.has("pieces"):
		return out
	_land_low = []
	for row: Array in scene.land.pieces:
		var textures := []
		var lows := []
		for piece: Dictionary in row:
			var img := Image.load_from_file(ProjectSettings.globalize_path(scene.dir.path_join(piece.file)))
			if img == null or img.is_empty():
				_land_low = []
				return []
			img.generate_mipmaps()
			textures.append(ImageTexture.create_from_image(img))
			lows.append(SceneData.mip(img, LAND_LOW))
		out.append(textures)
		_land_low.append(lows)
	return out


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	sub.add_child(m)
	return m


func _coloured(verts: PackedVector3Array, cols: PackedColorArray, kind := Mesh.PRIMITIVE_TRIANGLES) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(kind, arrays)
	return mesh


## The surface's height at a place: the highest of the 40 m surface's (between its corners), the 20 m ground's
## round the eye (as it is drawn: its square cut along the diagonal that climbs less) and the 2 m ground's nearest
## it, so what stands on it, and the eye, stay over them all.
func _surface_height(x: float, y: float) -> float:
	var gj := clampf((x - scene.g_x0) / _step, 0.0, _nx - 1.001)
	var gi := clampf((scene.g_y1 - y) / _step, 0.0, _ny - 1.001)
	var j := int(gj)
	var i := int(gi)
	var fx := gj - j
	var fy := gi - i
	var k := i * _nx + j
	var coarse := ((_h[k] * (1.0 - fx) + _h[k + 1] * fx) * (1.0 - fy)
			+ (_h[k + _nx] * (1.0 - fx) + _h[k + _nx + 1] * fx) * fy)
	gj = clampf((x - scene.g_x0) / scene.g_cell, 0.0, scene.g_nx - 1.001)
	gi = clampf((scene.g_y1 - y) / scene.g_cell, 0.0, scene.g_ny - 1.001)
	j = int(gj)
	i = int(gi)
	fx = gj - j
	fy = gi - i
	var at := (i * scene.g_nx + j) * 2
	var row := scene.g_nx * 2
	var nw := scene.ground.decode_u16(at) * scene.g_unit
	var ne := scene.ground.decode_u16(at + 2) * scene.g_unit
	var sw := scene.ground.decode_u16(at + row) * scene.g_unit
	var se := scene.ground.decode_u16(at + row + 2) * scene.g_unit
	var fine: float
	if absf(nw - se) <= absf(ne - sw):  # (cut from north-west to south-east)
		fine = nw + (ne - nw) * fx + (se - ne) * fy if fx >= fy else nw + (sw - nw) * fy + (se - sw) * fx
	else:
		fine = nw + (ne - nw) * fx + (sw - nw) * fy if fx + fy <= 1.0 else se + (sw - se) * (1.0 - fx) + (ne - se) * (1.0 - fy)
	return maxf(maxf(coarse, fine), scene.fine_at(x, y))   # (and the 2 m ground's, where it is: below 0 where not)


func _read_heights() -> void:           # the surface's corners: every STEP-th of the ground's heights
	@warning_ignore("integer_division")
	_nx = (scene.g_nx - 1) / STEP + 1
	@warning_ignore("integer_division")
	_ny = (scene.g_ny - 1) / STEP + 1
	_step = scene.g_cell * STEP
	_h.resize(_nx * _ny)
	for i in _ny:
		var row := i * STEP * scene.g_nx
		for j in _nx:
			_h[i * _nx + j] = scene.ground.decode_u16((row + j * STEP) * 2) * scene.g_unit


## The surface's squares shared out among the land's pieces along one side: the squares before cuts[c + 1] and from
## cuts[c] on are piece c's (a square is the piece's in whose part of the land its middle lies; at: the land's
## pixels where the parts meet; first: the first square's middle, in the land's pixels; per: a square in pixels).
func _cuts(at: Array, first: float, per: float, squares: int) -> PackedInt32Array:
	var cuts := PackedInt32Array()
	cuts.append(0)
	for c in range(1, at.size() - 1):
		cuts.append(clampi(ceili((float(at[c]) - first) / per), 0, squares))
	cuts.append(squares)
	return cuts


## The ground as a smooth surface, the land's picture laid on it from above: one mesh for each piece of the picture
## (a piece is one texture; each lies a little over its neighbours, so a square reads all of itself from one).
func _add_ground(textures: Array, painted: StandardMaterial3D) -> void:
	var land := scene.land
	var l_x0: float = land.x0
	var l_y1: float = land.y1
	var l_px: float = land.px
	var per := _step / l_px
	var cols := _cuts(land.cols_at, (scene.g_x0 + 0.5 * _step - l_x0) / l_px + 0.5, per, _nx - 1)
	var rows := _cuts(land.rows_at, (l_y1 - scene.g_y1 + 0.5 * _step) / l_px + 0.5, per, _ny - 1)
	for r in textures.size():
		for c in textures[r].size():
			if rows[r + 1] <= rows[r] or cols[c + 1] <= cols[c]:
				continue
			var material: StandardMaterial3D = painted.duplicate()
			material.albedo_texture = textures[r][c]
			var parts := _ground_piece(rows[r], rows[r + 1], cols[c], cols[c + 1], land.pieces[r][c])
			for k in parts.size():      # (with the sea of fog: its squares out of the fog or near it, then those under)
				if parts[k] == null:
					continue
				_ground.append(_add_mesh(parts[k], material))
				_painted.append(material)
				if k == 1:
					_under_fog.append(_ground[_ground.size() - 1])


## The surface's squares from row ia to ib and column ja to jb (the last ones not in it), under one piece of the land.
## With the sea of fog (FOG), in two: those that reach its lowest (FOG_LOW under its top there, the lowest round
## them; their own corners only), and those wholly
## under it (not drawn over the fog: _two_worlds); either null when it has none.
func _ground_piece(ia: int, ib: int, ja: int, jb: int, piece: Dictionary) -> Array[ArrayMesh]:
	var land := scene.land
	var l_x0: float = land.x0
	var l_y1: float = land.y1
	var l_px: float = land.px
	var p_i: float = piece.i
	var p_j: float = piece.j
	var p_nx: float = piece.nx
	var p_ny: float = piece.ny
	var w := jb - ja + 1
	var h := ib - ia + 1
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(w * h)
	uvs.resize(w * h)
	for i in h:
		var y := scene.g_y1 - (ia + i) * _step
		var v := ((l_y1 - y) / l_px - p_j + 0.5) / p_ny
		var row := (ia + i) * _nx + ja
		for j in w:
			var x := scene.g_x0 + (ja + j) * _step
			verts[i * w + j] = Vector3(x, _h[row + j], -y)
			uvs[i * w + j] = Vector2(((x - l_x0) / l_px - p_i + 0.5) / p_nx, v)
	var index := PackedInt32Array()
	index.resize((w - 1) * (h - 1) * 6)
	var out := PackedInt32Array()       # (out of the fog, or near its top: put first, from the end of index)
	var lows := PackedFloat32Array()    # (its lowest over each 8 by 8 of the squares: the field's lowest round them;
	var bw := (w - 2) / 8 + 1           # with no fog, all of them as one, the second)
	lows.resize(((h - 2) / 8 + 1) * bw)
	for bi in (h - 2) / 8 + 1:
		for bj in bw:
			var west := scene.g_x0 + (ja + bj * 8) * _step
			var north := scene.g_y1 - (ia + bi * 8) * _step
			lows[bi * bw + bj] = _fog_low_in(west, north - 8 * _step, west + 8 * _step, north) - FOG_LOW if FOG else INF
	var n := 0
	for i in h - 1:
		for j in w - 1:
			var low := lows[(i / 8) * bw + j / 8]
			var a := i * w + j          # north-west; b north-east, c south-west, d south-east
			var b := a + 1
			var c := a + w
			var d := c + 1
			var k := (ia + i) * _nx + ja + j
			var cut := absf(_h[k] - _h[k + _nx + 1]) <= absf(_h[k + 1] - _h[k + _nx])   # cut along the diagonal that
			var t2 := d if cut else b                                                   # climbs less: crests stay
			var t3 := a if cut else b                                                   # whole; (a c d) (a d b),
			var t4 := d if cut else c                                                   # or (a c b) (b c d)
			var t5 := b if cut else d
			if maxf(maxf(_h[k], _h[k + 1]), maxf(_h[k + _nx], _h[k + _nx + 1])) >= low:
				out.append_array(PackedInt32Array([a, c, t2, t3, t4, t5]))
			else:
				index[n] = a; index[n + 1] = c; index[n + 2] = t2
				index[n + 3] = t3; index[n + 4] = t4; index[n + 5] = t5
				n += 6
	index.resize(n)
	var meshes: Array[ArrayMesh] = [null, null]
	if not out.is_empty():              # (only their own corners)
		var remap := PackedInt32Array()
		remap.resize(verts.size())
		remap.fill(-1)
		var v2 := PackedVector3Array()
		var u2 := PackedVector2Array()
		for e in out.size():
			var v := out[e]
			if remap[v] < 0:
				remap[v] = v2.size()
				v2.append(verts[v])
				u2.append(uvs[v])
			out[e] = remap[v]
		meshes[0] = _piece_mesh(v2, u2, out)
	if n > 0:
		meshes[1] = _piece_mesh(verts, uvs, index)
	if not FOG:
		meshes[0] = meshes[1]
		meshes[1] = null
	return meshes


func _piece_mesh(verts: PackedVector3Array, uvs: PackedVector2Array, index: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Beyond the scene: the land carried on from its edge, its heights and its colours there, smoothed as it goes out
## and melting into the horizon's colour (the world's edge never seen as an edge; the scene itself untouched). fix:
## what brings the land's colours to the map's at a place (x, y: RGB in linear light, to multiply by), once known.
func _beyond_mesh(fix := Callable()) -> ArrayMesh:
	var x0 := scene.g_x0
	var y1 := scene.g_y1
	var rim: Array[Vector3] = []        # the surface's edge, round it (east, north, height)
	for j in _nx:
		rim.append(Vector3(x0 + j * _step, y1, _h[j]))
	for i in range(1, _ny):
		rim.append(Vector3(x0 + (_nx - 1) * _step, y1 - i * _step, _h[i * _nx + _nx - 1]))
	for j in range(_nx - 2, -1, -1):
		rim.append(Vector3(x0 + j * _step, y1 - (_ny - 1) * _step, _h[(_ny - 1) * _nx + j]))
	for i in range(_ny - 2, 0, -1):
		rim.append(Vector3(x0, y1 - i * _step, _h[i * _nx]))
	var n := rim.size()
	var middle := Vector2(x0 + (_nx - 1) * _step / 2.0, y1 - (_ny - 1) * _step / 2.0)
	var heights := PackedFloat32Array()
	var colours := PackedColorArray()
	var mean := 0.0
	for p in rim:
		heights.append(p.z)
		mean += p.z / n
		var at := Vector2(p.x, p.y) + (middle - Vector2(p.x, p.y)).normalized() * 150.0   # (a little in from the edge)
		var c := _land_colour(at.x, at.y)
		if fix.is_valid():              # (brought to the map's colours, as the land inside)
			c = c.srgb_to_linear() * (fix.call(at.x, at.y) as Color)
			c = Color(c.r, c.g, c.b).linear_to_srgb()
		colours.append(c)
	var far_land := Color(0, 0, 0)      # the edge's colours on the whole (the scene's "colour" is in linear light)
	for c in colours:
		far_land += c / n
	far_land.a = 1.0
	var h_near := _round_mean(heights, 25)     # (about 1.5 km each way along the edge)
	var h_far := _round_mean(heights, 100)
	var c_edge := _round_mean_colours(colours, 6)  # (the picture's own detail stops at the edge: not drawn out in streaks)
	var c_near := _round_mean_colours(colours, 15)
	var c_far := _round_mean_colours(colours, 60)
	# the rings out from the edge: how far, the height (the edge's own, then smoothed, then the edge's mean), and
	# the colour (the edge's own, smoothed, the land's mean, the horizon's)
	var out := [0.0, 400.0, 1500.0, 4000.0, 9000.0, 20000.0, 40000.0, 80000.0]
	var rings: Array[PackedVector3Array] = []
	var ring_cols: Array[PackedColorArray] = []
	for k in out.size():
		var d: float = out[k]
		var ring := PackedVector3Array()
		var cols := PackedColorArray()
		for e in n:
			var p := rim[e]
			var way := (Vector2(p.x, p.y) - middle).normalized()
			var h: float = lerpf(heights[e], h_near[e], smoothstep(0.0, 1500.0, d))
			h = lerpf(h, h_far[e], smoothstep(1500.0, 9000.0, d))
			h = lerpf(h, mean, smoothstep(9000.0, 45000.0, d))
			var c: Color = c_edge[e].lerp(c_near[e], smoothstep(0.0, 1500.0, d))
			c = c.lerp(c_far[e], smoothstep(1500.0, 4000.0, d))
			c = c.lerp(far_land, smoothstep(4000.0, 12000.0, d))
			c = c.lerp(HORIZON, 1.0 - exp(-d / 4500.0) * (1.0 - smoothstep(20000.0, 40000.0, d)))
			ring.append(_g(Vector3(p.x + way.x * d, p.y + way.y * d, h)))
			cols.append(c)
		rings.append(ring)
		ring_cols.append(cols)
	var verts := PackedVector3Array()
	var vcols := PackedColorArray()
	for k in out.size() - 1:
		for e in n:
			var f := (e + 1) % n
			for at: Vector2i in [Vector2i(k, e), Vector2i(k + 1, e), Vector2i(k, f),
					Vector2i(k, f), Vector2i(k + 1, e), Vector2i(k + 1, f)]:
				verts.append(rings[at.x][at.y])
				vcols.append(ring_cols[at.x][at.y])
	return _coloured(verts, vcols)


## The land beyond's data (far.json: its levels' heights and pictures, tools/export_far.py), and its material; false
## when it is not there (or not whole).
func _read_far() -> bool:
	var text := FileAccess.get_file_as_string(scene.dir.path_join("far.json"))
	var d: Variant = JSON.parse_string(text) if text != "" else null
	if not (d is Dictionary) or not d.has("levels") or d.levels.size() != 2:
		return false
	var pics: Array[ImageTexture] = []
	var boxes: Array[Vector4] = []
	for lv: Dictionary in d.levels:
		var h := FileAccess.get_file_as_bytes(scene.dir.path_join(lv.heights))
		var img := Image.load_from_file(ProjectSettings.globalize_path(scene.dir.path_join(lv.picture)))
		if h.size() != int(lv.nx) * int(lv.ny) * 2 or img == null or img.is_empty():
			_far_levels.clear()
			return false
		_far_levels.append({"x0": float(lv.x0), "y1": float(lv.y1), "cell": float(lv.cell), "nx": int(lv.nx),
				"ny": int(lv.ny), "unit": float(lv.unit), "h": h})
		img.generate_mipmaps()
		pics.append(ImageTexture.create_from_image(img))
		boxes.append(Vector4(float(lv.x0), float(lv.y1), float(lv.pnx) * float(lv.px), float(lv.pny) * float(lv.px)))
	_far_mat = ShaderMaterial.new()
	_far_mat.shader = load("res://shaders/land_far.gdshader")
	_far_mat.set_shader_parameter("near_pic", pics[0])
	_far_mat.set_shader_parameter("far_pic", pics[1])
	_far_mat.set_shader_parameter("near_box", boxes[0])
	_far_mat.set_shader_parameter("far_box", boxes[1])
	_far_mat.set_shader_parameter("scene_box", Vector4(scene.g_x0, scene.g_y1 - (_ny - 1) * _step,
			scene.g_x0 + (_nx - 1) * _step, scene.g_y1))
	return true


func _far_height(x: float, y: float) -> float:   # the land beyond's height at a place, from its finest level there
	for k in _far_levels.size():
		var lv := _far_levels[k]
		var gx: float = (x - lv.x0) / lv.cell
		var gy: float = (lv.y1 - y) / lv.cell
		var nx: int = lv.nx
		var ny: int = lv.ny
		if k == _far_levels.size() - 1:        # (past the last level: its edge)
			gx = clampf(gx, 0.0, nx - 1.001)
			gy = clampf(gy, 0.0, ny - 1.001)
		elif gx < 0.0 or gy < 0.0 or gx > nx - 1.001 or gy > ny - 1.001:
			continue
		var j := int(gx)
		var i := int(gy)
		var fx := gx - j
		var fy := gy - i
		var b: PackedByteArray = lv.h
		var at := (i * nx + j) * 2
		var row := nx * 2
		return ((b.decode_u16(at) * (1.0 - fx) + b.decode_u16(at + 2) * fx) * (1.0 - fy)
				+ (b.decode_u16(at + row) * (1.0 - fx) + b.decode_u16(at + row + 2) * fx) * fy) * float(lv.unit)
	return 0.0


## The land beyond the scene, out to FAR_OUT past its edges, on the real heights there (far.json): a grid whose lines
## along the scene's edges are some FAR_EVERY of its surface's corners apart (its corners there on the surface's edge,
## at its heights; the skirt covers what lies between) and grow outwards from FAR_FIRST, FAR_GROW times wider each; each square cut along the diagonal that
## climbs less; its heights brought to the scene's along its edge (over FAR_BLEND); along the edge a skirt hangs from
## it. Its UV is the place (east, north: m), where land_far.gdshader reads the pictures (and drops it with the earth's
## curve).
func _far_mesh() -> ArrayMesh:
	var x_lo := scene.g_x0
	var x_hi := scene.g_x0 + (_nx - 1) * _step
	var y_hi := scene.g_y1
	var y_lo := scene.g_y1 - (_ny - 1) * _step
	var xs := _far_lines(x_lo, x_hi, _nx - 1)
	var ys := _far_lines(y_lo, y_hi, _ny - 1)
	var w := xs.size()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var hs := PackedFloat32Array()
	verts.resize(w * ys.size())
	uvs.resize(w * ys.size())
	hs.resize(w * ys.size())
	for i in ys.size():
		var y: float = ys[i]
		for j in w:
			var x: float = xs[j]
			if x > x_lo and x < x_hi and y > y_lo and y < y_hi:
				continue                # (inside the scene: the scene's own)
			var ex := clampf(x, x_lo, x_hi)     # (the scene's edge nearest)
			var ey := clampf(y, y_lo, y_hi)
			var out := Vector2(x - ex, y - ey).length()
			var h := _far_height(x, y)
			if out < FAR_BLEND:
				h += (_coarse_height(ex, ey) - _far_height(ex, ey)) * (1.0 - smoothstep(0.0, FAR_BLEND, out))
			verts[i * w + j] = _g(Vector3(x, y, h))
			uvs[i * w + j] = Vector2(x, y)
			hs[i * w + j] = h
	var index := PackedInt32Array()
	for i in ys.size() - 1:
		for j in w - 1:
			if xs[j] >= x_lo and xs[j + 1] <= x_hi and ys[i] >= y_lo and ys[i + 1] <= y_hi:
				continue                # (a square of the scene's own)
			var c := i * w + j          # south-west (ys go north); d south-east, e north-west, f north-east
			var d := c + 1
			var e := c + w
			var f := e + 1
			if absf(hs[e] - hs[d]) <= absf(hs[f] - hs[c]):   # cut north-west to south-east
				index.append_array([c, d, e, e, d, f])
			else:
				index.append_array([c, d, f, c, f, e])
	# the skirt: the scene's edge (south, east, north, west), each corner of it once more SKIRT lower
	var rim := PackedInt32Array()
	var j_lo := xs.find(x_lo)
	var j_hi := xs.find(x_hi)
	var i_lo := ys.find(y_lo)
	var i_hi := ys.find(y_hi)
	for j in range(j_lo, j_hi):
		rim.append(i_lo * w + j)
	for i in range(i_lo, i_hi):
		rim.append(i * w + j_hi)
	for j in range(j_hi, j_lo, -1):
		rim.append(i_hi * w + j)
	for i in range(i_hi, i_lo, -1):
		rim.append(i * w + j_lo)
	var first := verts.size()
	for k in rim:
		verts.append(verts[k] - Vector3(0.0, SKIRT, 0.0))
		uvs.append(uvs[k])
	for e in rim.size():
		var f := (e + 1) % rim.size()
		index.append_array([rim[e], rim[f], first + e, first + e, rim[f], first + f])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var box := mesh.get_aabb()          # (its shader lowers it with the earth's curve: kept in view all the same)
	mesh.custom_aabb = AABB(box.position - Vector3(0.0, 10000.0, 0.0), box.size + Vector3(0.0, 10000.0, 0.0))
	return mesh


## The lines of the land beyond along one axis (the scene from lo to hi, cells of its surface's squares): inside, some
## FAR_EVERY of its corners apart (lo and hi exactly); outside, lines FAR_FIRST apart at first, FAR_GROW times wider each,
## out to FAR_OUT.
func _far_lines(lo: float, hi: float, cells: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var outside: Array[float] = []
	var d := 0.0
	var step := FAR_FIRST
	while d < FAR_OUT:
		d += step
		step *= FAR_GROW
		outside.append(d)
	for k in range(outside.size() - 1, -1, -1):
		out.append(lo - outside[k])
	var per := maxi(1, roundi(float(cells) / FAR_EVERY))
	for k in per:
		out.append(lo + (hi - lo) * k / per)
	out.append(hi)
	for v in outside:
		out.append(hi + v)
	return out


func _coarse_height(x: float, y: float) -> float:          # the 40 m surface's height between its corners
	var gj := clampf((x - scene.g_x0) / _step, 0.0, _nx - 1.001)
	var gi := clampf((scene.g_y1 - y) / _step, 0.0, _ny - 1.001)
	var j := int(gj)
	var i := int(gi)
	var fx := gj - j
	var fy := gi - i
	var k := i * _nx + j
	return ((_h[k] * (1.0 - fx) + _h[k + 1] * fx) * (1.0 - fy)
			+ (_h[k + _nx] * (1.0 - fx) + _h[k + _nx + 1] * fx) * fy)


func _land_colour(x: float, y: float) -> Color:   # the land's picture at a place, over some 35 m (its smaller copies)
	var land := scene.land
	var gx: float = (x - land.x0) / land.px
	var gy: float = (land.y1 - y) / land.px
	for r in _land_low.size():
		for c in _land_low[r].size():
			var piece: Dictionary = land.pieces[r][c]
			var img: Image = _land_low[r][c]
			var per := float(piece.nx) / img.get_width()    # (the picture's pixels in one of the copy's)
			var px := (gx - float(piece.i) + 0.5) / per
			var py := (gy - float(piece.j) + 0.5) / per
			if px >= 1.0 and py >= 1.0 and px <= img.get_width() - 1.0 and py <= img.get_height() - 1.0:
				var col := SceneData.sample(img, px, py)
				return Color(col.r, col.g, col.b)
	return FAR_LAND


func _round_mean(a: PackedFloat32Array, k: int) -> PackedFloat32Array:   # each the mean of its 2k+1 round the ring
	var out := PackedFloat32Array()
	out.resize(a.size())
	for e in a.size():
		var sum := 0.0
		for d in range(-k, k + 1):
			sum += a[posmod(e + d, a.size())]
		out[e] = sum / (2 * k + 1)
	return out


func _round_mean_colours(a: PackedColorArray, k: int) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(a.size())
	for e in a.size():
		var sum := Color(0, 0, 0, 0)
		for d in range(-k, k + 1):
			sum += a[posmod(e + d, a.size())]
		out[e] = Color(sum.r / (2 * k + 1), sum.g / (2 * k + 1), sum.b / (2 * k + 1))
	return out


func _strip_mesh() -> ArrayMesh:        # the airstrip laid on the surface, piece by piece along its length
	var s := scene.strip
	var h := deg_to_rad(s.heading)
	var length: float = s.length
	var along := Vector2(sin(h), cos(h))
	var across: Vector2 = Vector2(along.y, -along.x) * (float(s.width) / 2.0)
	var pieces := maxi(1, int(length / 40.0))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var was: Array[Vector3] = []
	for e in pieces + 1:
		var m: Vector2 = Vector2(s.x, s.y) + along * (length * (float(e) / pieces - 0.5))
		var now: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = m + across * side
			now.append(Vector3(p.x, p.y, _surface_height(p.x, p.y) + STRIP_UP))
		if not was.is_empty():
			for v: Vector3 in [was[0], was[1], now[0], now[0], was[1], now[1]]:
				verts.append(_g(v))
				cols.append(STRIP[e % 2])
		was = now
	return _coloured(verts, cols)


func _strip_outline() -> ArrayMesh:     # the strip's edges, its ends and its middle line, laid on the surface
	var s := scene.strip
	var h := deg_to_rad(s.heading)
	var length: float = s.length
	var along := Vector2(sin(h), cos(h))
	var across: Vector2 = Vector2(along.y, -along.x) * (float(s.width) / 2.0)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var pieces := maxi(1, int(length / 40.0))
	var on := func(p: Vector2) -> Vector3: return _g(Vector3(p.x, p.y, _surface_height(p.x, p.y) + STRIP_UP + 0.3))
	for side: float in [-1.0, 0.0, 1.0]:
		for e in pieces:
			if side == 0.0 and e % 2 == 1:
				continue                    # the middle line in dashes
			var a: Vector2 = Vector2(s.x, s.y) + along * (length * (float(e) / pieces - 0.5)) + across * side
			var b: Vector2 = a + along * (length / pieces)
			verts.append(on.call(a))
			verts.append(on.call(b))
	for end: float in [-0.5, 0.5]:
		var m: Vector2 = Vector2(s.x, s.y) + along * (length * end)
		verts.append(on.call(m - across))
		verts.append(on.call(m + across))
	for v in verts:
		cols.append(Color(0.92, 0.97, 1.0))
	return _coloured(verts, cols, Mesh.PRIMITIVE_LINES)


func _target_mesh(t: Vector3) -> ArrayMesh:   # the target: a pillar up from its place, a ring round its foot, in lines
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var foot := _surface_height(t.x, t.y) + STRIP_UP + 0.5
	verts.append(_g(Vector3(t.x, t.y, foot)))
	verts.append(_g(Vector3(t.x, t.y, foot + PILLAR)))
	for n in 32:
		for q: int in [n, n + 1]:
			var a := TAU * q / 32.0
			var x := t.x + cos(a) * 40.0
			var y := t.y + sin(a) * 40.0
			verts.append(_g(Vector3(x, y, _surface_height(x, y) + STRIP_UP + 0.5)))
	for v in verts:
		cols.append(TARGET)
	return _coloured(verts, cols, Mesh.PRIMITIVE_LINES)


func _thermal_hoops(t: Dictionary) -> ArrayMesh:    # a thermal as a column of hoops, in lines
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var line := Color(THERMAL, 0.85)
	var z: float = t.z + 100.0
	while z < t.top + 1.0:
		for e in 28:
			for q: int in [e, e + 1]:
				var a := TAU * q / 28.0
				verts.append(_g(Vector3(t.x + cos(a) * t.r, t.y + sin(a) * t.r, z)))
				cols.append(line)
		z += HOOP
	return _coloured(verts, cols, Mesh.PRIMITIVE_LINES)


## The glider, seen from behind while the mouse flies it: a motor glider of 15 m, white, its nose, wing tips and fin
## top red. Its own frame: x to the right, y up, z back; its middle where the scene has the glider.
func _glider_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.94, 0.95, 0.96)
	var red := Color(0.86, 0.15, 0.11)
	var glass := Color(0.09, 0.13, 0.19)
	var body := [               # the fuselage: [z, half width, half height, the middle's height]
		[-3.0, 0.03, 0.03, 0.02], [-2.85, 0.17, 0.19, 0.02], [-2.55, 0.29, 0.33, 0.03], [-2.0, 0.36, 0.43, 0.05],
		[-1.3, 0.38, 0.46, 0.07], [-0.5, 0.36, 0.43, 0.07], [0.3, 0.29, 0.36, 0.07], [1.3, 0.19, 0.25, 0.09],
		[2.6, 0.12, 0.16, 0.13], [3.8, 0.08, 0.11, 0.16], [4.5, 0.05, 0.07, 0.17], [4.62, 0.02, 0.03, 0.17]]
	var cols := [red, red]
	for k in body.size() - 3:
		cols.append(white)
	_loft(st, _ellipses(body, 16), cols, true)
	var canopy := [[-2.35, 0.03, 0.03, 0.40], [-2.05, 0.22, 0.17, 0.43], [-1.55, 0.30, 0.23, 0.45],
		[-0.95, 0.28, 0.21, 0.44], [-0.45, 0.10, 0.08, 0.44]]
	_loft(st, _ellipses(canopy, 16), [glass, glass, glass, glass], true)
	for side: float in [-1.0, 1.0]:     # the wings: [out, the leading edge's z, chord, thickness], 3 degrees up
		var rings := []
		for w: Array in [[0.25, -0.55, 1.05, 0.15], [3.6, -0.5, 0.85, 0.11], [6.9, -0.38, 0.52, 0.07], [7.5, -0.33, 0.42, 0.05]]:
			var x: float = side * w[0]
			rings.append(_section(Vector3(x, 0.30 + w[0] * tan(deg_to_rad(3.0)), w[1]), w[2], w[3], false))
		_loft(st, rings, [white, white, red], false)
	var tail := []                      # the tailplane on the fin's top
	for w: Array in [[-1.5, 4.12, 0.38, 0.04], [0.0, 3.95, 0.6, 0.07], [1.5, 4.12, 0.38, 0.04]]:
		tail.append(_section(Vector3(w[0], 1.45, w[1]), w[2], w[3], false))
	_loft(st, tail, [white, white], false)
	var fin := []                       # the fin: [height, the leading edge's z, chord, thickness]
	for w: Array in [[0.1, 3.3, 1.25, 0.09], [1.15, 3.82, 0.72, 0.06], [1.45, 3.95, 0.62, 0.05]]:
		fin.append(_section(Vector3(0.0, w[0], w[1]), w[2], w[3], true))
	_loft(st, fin, [white, red], false)
	var wheel := []
	for x: float in [-0.07, 0.07]:
		var ring := PackedVector3Array()
		for i in 12:
			var a := TAU * i / 12.0
			ring.append(Vector3(x, -0.51 + 0.19 * sin(a), -0.25 + 0.19 * cos(a)))
		wheel.append(ring)
	_loft(st, wheel, [Color(0.08, 0.08, 0.09)], false)
	return st.commit()


func _ellipses(rows: Array, n: int) -> Array:     # rings round z: [z, half width, half height, the middle's height]
	var out := []
	for r: Array in rows:
		var ring := PackedVector3Array()
		for i in n:
			var a := TAU * i / n
			ring.append(Vector3(r[1] * cos(a), r[3] + r[2] * sin(a), r[0]))
		out.append(ring)
	return out


## A wing's ring: its leading edge at le, the chord back along z, so thick; upright: a fin's (its thickness
## sideways), else a wing's (its thickness up, more above than below).
func _section(le: Vector3, chord: float, thick: float, upright: bool) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.1, 0.55), Vector2(0.35, 0.7), Vector2(1, 0), Vector2(0.35, -0.3), Vector2(0.1, -0.25)]:
		var across := p.y * thick
		if upright:
			across = signf(p.y) * (0.4 if p.x < 0.2 else 0.5) * thick
		ring.append(le + (Vector3(across, 0, p.x * chord) if upright else Vector3(0, across, p.x * chord)))
	return ring


## Rings (each the same number of corners, round) joined into a skin, coloured between each two (cols), the ends
## closed; its faces turned outwards (from the rings' middles), shaded smooth or flat.
func _loft(st: SurfaceTool, rings: Array, cols: Array, smooth: bool) -> void:
	var n: int = rings[0].size()
	var mids: Array[Vector3] = []
	for r: PackedVector3Array in rings:
		var m := Vector3.ZERO
		for p in r:
			m += p
		mids.append(m / n)
	var tris := []                      # [corners ([ring, i] or the middle of a ring: [ring, -1]), colour, a point
	for k in rings.size() - 1:          # inside, as near as may be]
		for i in n:
			var j := (i + 1) % n
			tris.append([[Vector2i(k, i), Vector2i(k, j), Vector2i(k + 1, j)], cols[k], (mids[k] * 2.0 + mids[k + 1]) / 3.0])
			tris.append([[Vector2i(k, i), Vector2i(k + 1, j), Vector2i(k + 1, i)], cols[k], (mids[k] + mids[k + 1] * 2.0) / 3.0])
	var last := rings.size() - 1
	for i in n:
		var j := (i + 1) % n
		tris.append([[Vector2i(0, -1), Vector2i(0, i), Vector2i(0, j)], cols[0], mids[1]])
		tris.append([[Vector2i(last, -1), Vector2i(last, i), Vector2i(last, j)], cols[last - 1], mids[last - 1]])
	var at := func(c: Vector2i) -> Vector3: return mids[c.x] if c.y < 0 else rings[c.x][c.y]
	var sums := {}                      # per corner on the rings: its faces' normals added up (smooth)
	for t: Array in tris:
		var c: Array = t[0]
		var a: Vector3 = at.call(c[0])
		var b: Vector3 = at.call(c[1])
		var d: Vector3 = at.call(c[2])
		var nrm := (d - a).cross(b - a)  # (outwards when the corners run clockwise, seen from outside: Godot's front)
		if nrm.dot((a + b + d) / 3.0 - t[2]) < 0.0:
			c.reverse()
			nrm = -nrm
		t.append(nrm)
		for e: Vector2i in c:
			if e.y >= 0:
				sums[e] = sums.get(e, Vector3.ZERO) + nrm
	for t: Array in tris:
		st.set_color(t[1])
		for e: Vector2i in t[0]:
			var nrm: Vector3 = t[3]
			if smooth and e.y >= 0:
				nrm = sums[e]
			st.set_normal(nrm.normalized() if nrm.length_squared() > 1e-12 else Vector3.UP)
			st.add_vertex(at.call(e))


# --- heading, speed, height, climb, over the view --------------------------------------------------------------

## The ground the view sees (Adrian, 14 Dec 2026: "draw on the map the area seen by the cameras"): rays from the
## camera through its picture's edge (per_side on each side) and through its middle, each followed to where it meets
## the ground (the scene's heights), SEEN_FAR at most. {from: the camera (the scene's x, y, z), edge: those places in
## turn round the picture (clockwise from its upper left), far: 1 for each that met no ground (the sky, or beyond
## SEEN_FAR), centre: where its middle meets the ground (null: none), range: how far that is (m)}. {} while hidden.
func ground_seen(per_side := 8) -> Dictionary:
	if not ready_to_show or camera == null or sub == null:
		return {}
	var px := Vector2(sub.size)
	var o := camera.global_position
	var from := Vector3(o.x, -o.z, o.y)
	var at := []
	for k in per_side:                  # (the top, the right side, the bottom, the left side)
		at.append(Vector2(px.x * k / per_side, 0.0))
	for k in per_side:
		at.append(Vector2(px.x, px.y * k / per_side))
	for k in per_side:
		at.append(Vector2(px.x * (per_side - k) / per_side, px.y))
	for k in per_side:
		at.append(Vector2(0.0, px.y * (per_side - k) / per_side))
	var edge := PackedVector3Array()
	var far := PackedByteArray()
	for a: Vector2 in at:
		var hit := _ray_ground(from, _scene_ray(camera.project_ray_normal(a)))
		edge.append(hit[0])
		far.append(1 if hit[1] else 0)
	var mid := _ray_ground(from, _scene_ray(camera.project_ray_normal(px / 2.0)))
	return {from = from, edge = edge, far = far, centre = null if mid[1] else mid[0],
			range = from.distance_to(mid[0]) if not mid[1] else INF}


func _scene_ray(d: Vector3) -> Vector3:     # Godot's way -> the scene's (east, north, up)
	return Vector3(d.x, -d.z, d.y)


## Along a ray (the scene's) to where it meets the ground: [the place, true when it met none within SEEN_FAR (the
## place then the ray's end, on the ground under it)]. Steps growing with the way gone, the meeting found by halves.
func _ray_ground(from: Vector3, d: Vector3) -> Array:
	var t := 0.0
	var before := 0.0
	while t < SEEN_FAR:
		var step := clampf(t * 0.02, 10.0, 250.0)
		t = minf(t + step, SEEN_FAR)
		var p := from + d * t
		if p.z <= scene.ground_at(p.x, p.y):
			var lo := before
			var hi := t
			for k in 8:
				var mid := (lo + hi) / 2.0
				var q := from + d * mid
				if q.z <= scene.ground_at(q.x, q.y):
					hi = mid
				else:
					lo = mid
			return [from + d * hi, false]
		before = t
	var end := from + d * SEEN_FAR
	end.z = scene.ground_at(end.x, end.y)
	return [end, true]


## The view's heading, degrees from the north: where its middle looks (looking straight down, where its top is).
func view_heading() -> float:
	var f := -camera.basis.z
	if Vector2(f.x, f.z).length() < 0.25:
		f = camera.basis.y
	return fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)


## Where the glider points, on the view (the overlay's pixels); null when that is not in the view.
func nose_on_view() -> Variant:
	if not aim_on and absf(look_yaw) < 0.001 and absf(look_pitch) < 0.001:
		return _overlay.size / 2.0
	var at := (model.position if aim_on and BEHIND else camera.position) + _g(glider.axes()[0]) * 1000.0
	if camera.is_position_behind(at):
		return null
	var p := camera.unproject_position(at) / Vector2(sub.size) * _overlay.size
	return p if Rect2(Vector2.ZERO, _overlay.size).grow(-20.0).has_point(p) else null


## Where the target is on the view (the overlay's pixels), or null when it is out of the view (or there is none).
func target_on_view() -> Variant:
	if target == null:
		return null
	var at := _g(Vector3(target.x, target.y, target.z))
	if camera.is_position_behind(at):
		return null
	var p := camera.unproject_position(at) / Vector2(sub.size) * _overlay.size
	return p if Rect2(Vector2.ZERO, _overlay.size).grow(-14.0).has_point(p) else null


func _far(metres: float) -> String:
	return "%d m" % roundi(metres) if metres < 1000.0 else "%.1f km" % (metres / 1000.0)


func _draw_target(w: float, h: float, hdg: float, per_deg: float) -> void:
	var d := Vector2(target.x - glider.x, target.y - glider.y)
	var how_far := _far(d.length())
	var off := wrapf(rad_to_deg(atan2(d.x, d.y)) - hdg, -180.0, 180.0)    # on the heading's tape
	if absf(off) < 30.0:
		var x := w / 2.0 + off * per_deg
		var tick := PackedVector2Array([Vector2(x, 23), Vector2(x + 4, 28), Vector2(x, 33), Vector2(x - 4, 28)])
		_canvas.draw_colored_polygon(tick, TARGET)
	var p: Variant = target_on_view()
	if p != null:                       # on the view: a diamond round it, how far under it
		var c: Vector2 = p
		var dia := PackedVector2Array([c + Vector2(0, -9), c + Vector2(9, 0), c + Vector2(0, 9), c + Vector2(-9, 0), c + Vector2(0, -9)])
		_canvas.draw_polyline(dia, Color(0, 0, 0, 0.55), 3.5, true)
		_canvas.draw_polyline(dia, TARGET, 1.8, true)
		_write(c + Vector2(0, 24), how_far, 12, HORIZONTAL_ALIGNMENT_CENTER, TARGET)
		return
	# out of the view: an arrow at its edge, the way to turn the eye
	var l := _cam.global_transform.basis.inverse() * (_g(Vector3(target.x, target.y, target.z)) - _cam.position)
	var dir := Vector2(l.x, -l.y)
	if dir.length() < 0.001:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var mid := Vector2(w, h) / 2.0
	var room := mid - Vector2(30, 42)
	var t := minf(room.x / maxf(absf(dir.x), 1e-4), room.y / maxf(absf(dir.y), 1e-4))
	var e := mid + dir * t
	_canvas.draw_set_transform(e, dir.angle(), Vector2.ONE)
	var arrow := PackedVector2Array([Vector2(12, 0), Vector2(-7, 8), Vector2(-7, -8)])
	_canvas.draw_colored_polygon(arrow, TARGET)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_write(e - dir * 26.0 + Vector2(0, 4), how_far, 11, HORIZONTAL_ALIGNMENT_CENTER, TARGET)


func _write(at: Vector2, text: String, px := 12, align := HORIZONTAL_ALIGNMENT_CENTER, col := INK) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	_canvas.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.6))
	_canvas.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _line(a: Vector2, b: Vector2, col := INK) -> void:
	_canvas.draw_line(a, b, Color(0, 0, 0, 0.5), 3.5, true)
	_canvas.draw_line(a, b, col, 1.5, true)


func _cam_px() -> Vector2:              # the eye's viewport's pixels (what unproject_position gives)
	return Vector2(_cam.get_viewport().get_visible_rect().size)


func _draw_hud() -> void:
	_canvas = _overlay
	_cam = camera
	var w := _canvas.size.x
	var h := _canvas.size.y
	var g := glider
	var away := not aim_on and (absf(look_yaw) > 0.01 or absf(look_pitch) > 0.01)
	# the heading: a tape across the top, 60 degrees of it, the view's own in the middle (the glider's: looking ahead)
	var hdg := view_heading()
	var per_deg := w * 0.7 / 60.0
	var first := int(floorf((hdg - 30.0) / 5.0)) * 5
	for d in range(first, first + 70, 5):
		var x := w / 2.0 + (d - hdg) * per_deg
		if x < w * 0.15 or x > w * 0.85:
			continue
		var whole := posmod(d, 360)
		var long := whole % 30 == 0
		_line(Vector2(x, 20), Vector2(x, 27 if long else 23))
		if long:
			var names := {0: "N", 90: "E", 180: "S", 270: "W"}
			_write(Vector2(x, 15), names.get(whole, "%03d" % whole), 11)
	_line(Vector2(w / 2.0 - 5, 35), Vector2(w / 2.0, 29))
	_line(Vector2(w / 2.0 + 5, 35), Vector2(w / 2.0, 29))
	if away or aim_on:                  # the glider's own heading on the tape, when it is in the tape's 60 degrees
		var off := wrapf(fposmod(rad_to_deg(g.hdg), 360.0) - hdg, -180.0, 180.0)
		if absf(off) < 30.0:
			var x := w / 2.0 + off * per_deg
			_line(Vector2(x - 4, 29), Vector2(x, 35), LOOK)
			_line(Vector2(x + 4, 29), Vector2(x, 35), LOOK)
	# the nose: where the glider points (looking away, where that is in the view, when it is in it)
	var nose: Variant = nose_on_view()
	if nose != null:                    # (flown by the mouse: a small wing, banked as the glider is)
		var c: Vector2 = nose
		var col := LOOK if away or aim_on else INK
		var r := 0.0                    # (its wings as they lie in the view)
		if aim_on:
			var wing := _cam.global_transform.basis.transposed() * _g(g.axes()[1])
			r = atan2(-wing.y, wing.x)
		for seg: Array in [[-26, 0, -9, 0], [9, 0, 26, 0], [-9, 0, 0, 7], [9, 0, 0, 7]]:
			_line(c + Vector2(seg[0], seg[1]).rotated(r), c + Vector2(seg[2], seg[3]).rotated(r), col)
	if aim_on:                          # the aim: a ring where it points (in the middle, unless the eye looks round)
		var at := _cam.position + aim_dir() * 1000.0
		if not _cam.is_position_behind(at):
			var a := _cam.unproject_position(at) / _cam_px() * _canvas.size
			_canvas.draw_arc(a, 9.0, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 3.5, true)
			_canvas.draw_arc(a, 9.0, 0.0, TAU, 32, INK, 1.5, true)
	if target != null:
		_draw_target(w, h, hdg, per_deg)
	if aim_on:                          # how it is flown, at the foot of the view
		var what := "flying by itself to the target  ·  a flight key or the mouse: by hand" if glider.goto != null else \
				"flying to the target  ·  move the mouse sideways: free" if locked else \
				"looking round (the right button)" if free_look else "the mouse: where to go"
		_write(Vector2(w / 2.0, h - 26), what, 12, HORIZONTAL_ALIGNMENT_CENTER, TARGET if locked or glider.goto != null else INK)
		var zoom := ("zoom ×%.1f  ·  " % (FOV / view_fov)) if view_fov < FOV - 0.5 else ""
		_write(Vector2(w / 2.0, h - 11), zoom + ("W S: power  ·  A D: sideways  ·  Space Ctrl: up, down" if glider.kind() == "quad" else ("W S A D: walk  ·  Shift: run  ·  Space: jump  ·  left button: fire  ·  Enter: aboard" if glider.kind() == "robot" else "+ -: power  ·  W S A D: nose, bank")) + "  ·  right button: look round  ·  wheel: zoom  ·  G: to the target  ·  V: the map",
				10, HORIZONTAL_ALIGNMENT_CENTER, DIM)
	elif locked:                        # kept on the target, and how to be free of it
		_write(Vector2(w / 2.0, h - 26), "on the target", 12, HORIZONTAL_ALIGNMENT_CENTER, TARGET)
		_write(Vector2(w / 2.0, h - 11), "drag the view: free  ·  double click: ahead", 10, HORIZONTAL_ALIGNMENT_CENTER, DIM)
	elif away:                          # which way the eye looks, and how to look ahead again
		var yaw := roundi(rad_to_deg(look_yaw))
		var pitch := roundi(rad_to_deg(look_pitch))
		var where := []
		if yaw != 0:
			where.append("%d° %s" % [absi(yaw), "right" if yaw > 0 else "left"])
		if pitch != 0:
			where.append("%d° %s" % [absi(pitch), "up" if pitch > 0 else "down"])
		if where.is_empty():
			where.append("nearly ahead")
		_write(Vector2(w / 2.0, h - 26), "looking " + ", ".join(where), 12, HORIZONTAL_ALIGNMENT_CENTER, LOOK)
		_write(Vector2(w / 2.0, h - 11), "double click: ahead", 10, HORIZONTAL_ALIGNMENT_CENTER, DIM)
	if lidar_on or radar_view:          # the sensor's: the horizon, every 10 degrees off it, in the middle
		_draw_ladder(w, h)
	if lidar_on:
		_draw_fauna()
		_draw_people()
	var agl := g.z - scene.surface_at(g.x, g.y)   # (and how high over the ground under it, by the middle)
	_write(Vector2(w / 2.0, h / 2.0 + 58), "AGL %d m" % roundi(agl), 11, HORIZONTAL_ALIGNMENT_CENTER,
			DOWN if agl < 15.0 and g.state == Glider.AIR else DIM)
	if not obstacles.is_empty():
		_draw_obstacles(w, h)
	# speed on the left; height and climb on the right
	_write(Vector2(12, h / 2.0 + 5), "%d" % roundi(g.v * Glider.KMH), 16, HORIZONTAL_ALIGNMENT_LEFT)
	_write(Vector2(12, h / 2.0 + 19), "km/h", 10, HORIZONTAL_ALIGNMENT_LEFT)
	if g.kind() == "quad":        # its mode (Z): SURVEY, the LiDAR scanning; SPRINT, fast, no scan
		_write(Vector2(12, h / 2.0 - 16), "SPRINT" if g.get("sprint") else "SURVEY", 11, HORIZONTAL_ALIGNMENT_LEFT,
				TARGET if g.get("sprint") else DIM)
	_write(Vector2(w - 12, h / 2.0 + 5), "%d" % roundi(g.z), 16, HORIZONTAL_ALIGNMENT_RIGHT)
	_write(Vector2(w - 12, h / 2.0 + 19), "m", 10, HORIZONTAL_ALIGNMENT_RIGHT)
	if view_fov < FOV - 0.5 and not aim_on:     # zoomed (the wheel over the view)
		_write(Vector2(12, h / 2.0 + 37), "zoom ×%.1f" % (FOV / view_fov), 11, HORIZONTAL_ALIGNMENT_LEFT, DIM)
	var share: float = QUALITY[quality][1]
	if share < 1.0:                     # (drawn at fewer pixels than the window's: the graphics card too slow)
		_write(Vector2(w - 12, h / 2.0 + 55), "drawn at %d%%" % roundi(share * 100.0), 10, HORIZONTAL_ALIGNMENT_RIGHT, DIM)
	if g.state == Glider.AIR:
		var up := g.vz >= 0.0
		_write(Vector2(w - 12, h / 2.0 + 37), "%s%.1f" % ["+" if up else "−", absf(g.vz)], 12, HORIZONTAL_ALIGNMENT_RIGHT,
				INK if up else DOWN)
	elif g.state == Glider.CRASHED:
		_write(Vector2(w / 2.0, h * 0.72), "CRASHED", 15, HORIZONTAL_ALIGNMENT_CENTER, DOWN)


func _sense_reach() -> float:           # how far the obstacle bars look (the faster, the farther)
	return maxf(SENSE_REACH.x, SENSE_REACH.y * glider.velocity().length())


## The quadcopter's obstacle sensors, as a drone's own screen shows them (Adrian: "yes, do the bars with the distance
## too"): a bar towards each way something is near, on a ring round the middle as the view looks (ahead at its top,
## behind at its foot, right and left at its sides), amber within reach, red when near, blinking when nearly
## touching; how far by the nearest in each quarter round; a tree over it or under it, a bar over or under the middle.
func _draw_obstacles(w: float, h: float) -> void:
	var speed := glider.velocity().length()
	var reach := _sense_reach()
	var red := maxf(SENSE_RED.x, SENSE_RED.y * speed)
	var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * 22.0)
	var colour := func(d: float) -> Color:
		return AMBER.lerp(RED, smoothstep(red * 1.6, red, d))
	var ways := obstacles.size() - 2
	var mid := Vector2(w, h) / 2.0
	var ring := Vector2(w * 0.40, h * 0.37)
	var hdg := deg_to_rad(view_heading())
	var nearest := [INF, INF, INF, INF]    # each quarter round: ahead, right, behind, left
	var where := [0.0, 0.0, 0.0, 0.0]
	for k in ways:
		var d := obstacles[k]
		if d > reach:
			continue
		var turn := wrapf(k * TAU / ways - hdg, -PI, PI)    # (from the way the view looks, clockwise)
		var arc := PackedVector2Array()
		for s in 9:                     # (24 of its 30 degrees)
			var a := turn + deg_to_rad(-12.0 + 3.0 * s)
			arc.append(mid + Vector2(sin(a) * ring.x, -cos(a) * ring.y))
		var thick := 6.0 if d < red else 4.0
		_canvas.draw_polyline(arc, Color(0.0, 0.0, 0.0, 0.5), thick + 3.0, true)
		var c: Color = colour.call(d)
		_canvas.draw_polyline(arc, Color(c.r, c.g, c.b, blink if d < SENSE_BLINK else 1.0), thick, true)
		var q := posmod(roundi(turn / (PI / 2.0)), 4)
		if d < nearest[q]:
			nearest[q] = d
			where[q] = turn
	for q in 4:                         # how far, inside the ring by its nearest bar
		if nearest[q] < INF:
			var a: float = where[q]
			var out := Vector2(sin(a) * ring.x, -cos(a) * ring.y)
			_write(mid + out * (1.0 - 42.0 / out.length()) + Vector2(0, 5), _gap(nearest[q]), 13,
					HORIZONTAL_ALIGNMENT_CENTER, colour.call(nearest[q]))
	for v in 2:                         # over it, under it: a chevron over or under the middle, pointing that way
		var d := obstacles[ways + v]
		if d > reach:
			continue
		var y := mid.y + (-32.0 if v == 0 else 32.0)
		var tip := -6.0 if v == 0 else 6.0
		var chevron := PackedVector2Array([Vector2(mid.x - 22.0, y), Vector2(mid.x, y + tip), Vector2(mid.x + 22.0, y)])
		_canvas.draw_polyline(chevron, Color(0.0, 0.0, 0.0, 0.5), 7.0, true)
		var c: Color = colour.call(d)
		_canvas.draw_polyline(chevron, Color(c.r, c.g, c.b, blink if d < SENSE_BLINK else 1.0), 4.0, true)
		_write(Vector2(mid.x + 30.0, y + 4.0 + tip * 0.5), _gap(d), 12, HORIZONTAL_ALIGNMENT_LEFT, colour.call(d))


## Time on for the people near the strip (dt s of the flight's): they walk, and hear the one flown; what the LiDAR
## makes of them, from the eye.
func step_people(dt: float) -> void:
	_step_fauna(dt)
	if people.walkers.is_empty():
		return
	people.step(dt, Vector3(glider.x, glider.y, glider.z), glider.state == Glider.AIR)
	if lidar_on:
		people.sense(_eye(), dt)


## Time on for the fauna: the deer graze, and watch or run from the one flown when it is near them (BOT-1 on the
## ground, a quadcopter low over them; not the Mother, far up), or from BOT-1's shots.
func _step_fauna(dt: float) -> void:
	if fauna.animals.is_empty():
		if lidar_on and scene.trees != null and scene.trees.ready():
			fauna.start(scene, Vector2(glider.x, glider.y))
		return
	var at := Vector3(glider.x, glider.y, glider.z)
	var near_ok := glider.kind() == "robot" or (glider.kind() == "quad" and glider.state == Glider.AIR
			and glider.z - scene.surface_at(glider.x, glider.y) < Fauna.LOW)
	var shot := Vector3.INF
	if robot != null and robot.fired != _shots_heard:
		_shots_heard = robot.fired
		shot = Vector3(robot.x, robot.y, robot.z)
	fauna.step(dt, at, near_ok, shot)
	if lidar_on:
		fauna.sense(_eye(), dt)


func _on_view(p: Vector3) -> Vector2:   # a place of the scene on the view (the overlay's pixels)
	return _cam.unproject_position(_g(p)) / _cam_px() * _canvas.size


## The people as the LiDAR's sensors make them out (Adrian, 10 Dec: "the sensor would pick the people out and draw
## them on the screen as red stick figures"): from far, a return flickering where one is (none behind the ground);
## seen a while nearer, brackets round it and what it is ("HUMAN", how sure, how far); near, its figure, as it moves,
## broken where trees cover it.
func _draw_people() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var tick := floori(now * 8.0)
	var labels: Array[Rect2] = []       # (the labels written: one over another, not on it)
	for p: People.Walker in people.walkers:
		var chest := Vector3(p.pos.x, p.pos.y, p.z + 0.3 * p.h)
		if not p.in_sight or p.dist == INF or _cam.is_position_behind(_g(chest)):
			continue
		var c := _on_view(chest)
		if not Rect2(Vector2.ZERO, _canvas.size).grow(40.0).has_point(c):
			continue
		if not people.known(p):         # a return, not yet known for what it is
			var a := 0.35 + 0.65 * _hash01(tick * 7 + p.id * 131)
			_canvas.draw_circle(c, 3.5, Color(0, 0, 0, 0.5 * a))
			_canvas.draw_circle(c, 2.2, Color(PERSON.r, PERSON.g, PERSON.b, a))
			continue
		var fig := people.figure(p)
		var lines: PackedVector3Array = fig.lines
		var flat := PackedVector2Array()
		var box := Rect2(c, Vector2.ZERO)
		for q in lines:
			var v := _on_view(q)
			flat.append(v)
			box = box.expand(v)
		var head := _on_view(fig.head)
		var tall := maxf(box.size.y, 1.0)
		var per_m := tall / p.h
		var hr := maxf(float(fig.head_r) * per_m, 1.5)
		box = box.expand(head - Vector2(hr, hr)).expand(head + Vector2(hr, hr))
		var drawn := p.dist < People.FIGURE_FAR and tall > 6.0
		if drawn and plexus:
			var ring := PackedVector2Array()
			for k in 7:                 # (the head: a ring of points, turning)
				var a := now * 0.9 + k * TAU / 7.0
				ring.append(head + Vector2(cos(a), sin(a)) * hr)
			_plexus(flat, ring, PERSON, p.id, tall, p.covered, tick, now)
		elif drawn:
			var thick := clampf(tall / 45.0, 1.4, 3.0)
			for k in range(0, flat.size(), 2):
				if p.covered and _hash01(tick * 31 + k * 7 + p.id * 131) < 0.45:
					continue            # (under the trees: what the leaves let through)
				_canvas.draw_line(flat[k], flat[k + 1], Color(0, 0, 0, 0.55), thick + 2.0, true)
			for k in range(0, flat.size(), 2):
				if p.covered and _hash01(tick * 31 + k * 7 + p.id * 131) < 0.45:
					continue
				_canvas.draw_line(flat[k], flat[k + 1], PERSON, thick, true)
			_canvas.draw_arc(head, hr, 0.0, TAU, 20, Color(0, 0, 0, 0.55), thick + 2.0, true)
			_canvas.draw_arc(head, hr, 0.0, TAU, 20, PERSON, thick, true)
		else:
			_canvas.draw_circle(c, 2.5, PERSON)
		var size := Vector2(maxf(box.size.x, tall * 0.45), tall).max(Vector2(14.0, 26.0)) + Vector2(10.0, 10.0)
		var r := Rect2(box.get_center() - size / 2.0, size)
		var arm := minf(8.0, size.x * 0.3)
		for corner in 4:                # brackets round it
			var at := Vector2(r.position.x if corner % 2 == 0 else r.end.x, r.position.y if corner < 2 else r.end.y)
			var sx := 1.0 if corner % 2 == 0 else -1.0
			var sy := 1.0 if corner < 2 else -1.0
			_line(at, at + Vector2(arm * sx, 0.0), PERSON)
			_line(at, at + Vector2(0.0, arm * sy), PERSON)
		var what := "HUMAN %d%%  ·  %s" % [roundi(people.sure(p) * 100.0), _gap(p.dist)]
		if p.covered:
			what += "  ·  under trees"
		var wide := font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var label := Rect2(r.get_center().x - wide / 2.0, r.position.y - 17.0, wide, 13.0)
		var moved := true
		while moved:
			moved = false
			for o in labels:
				if o.intersects(label):
					label.position.y = o.position.y - 14.0
					moved = true
		labels.append(label)
		_write(Vector2(r.get_center().x, label.end.y - 1.0), what, 11, HORIZONTAL_ALIGNMENT_CENTER, PERSON)


## The deer, the wolves, the bears and the birds as the LiDAR's sensors make them out (orange, the bible's): from far, a return; seen a while nearer,
## their figures, broken under the trees, and round the herd one bracket and what it is ("DEER ×5", how sure, how far).
func _draw_fauna() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var tick := floori(now * 8.0)
	var boxes := {}                      # (a herd: the box round its known deer, how many, how sure, the nearest)
	for d: Fauna.Animal in fauna.animals:
		var chest: Vector3 = fauna.chest(d)
		if not d.in_sight or d.dist == INF or _cam.is_position_behind(_g(chest)):
			continue
		var c := _on_view(chest)
		if not Rect2(Vector2.ZERO, _canvas.size).grow(40.0).has_point(c):
			continue
		if not fauna.known(d):
			var a := 0.35 + 0.65 * _hash01(tick * 7 + d.id * 131 + 5)
			_canvas.draw_circle(c, 3.5, Color(0, 0, 0, 0.5 * a))
			_canvas.draw_circle(c, 2.2, Color(ANIMAL.r, ANIMAL.g, ANIMAL.b, a))
			continue
		var fig := fauna.figure(d)
		var lines: PackedVector3Array = fig.lines
		var flat := PackedVector2Array()
		var box := Rect2(c, Vector2.ZERO)
		for q in lines:
			var v := _on_view(q)
			flat.append(v)
			box = box.expand(v)
		var tall := maxf(box.size.y, 1.0)
		if d.dist < Fauna.FIGURE_FAR and tall > 5.0 and plexus:
			_plexus(flat, PackedVector2Array(), ANIMAL, d.id + 7919, tall, d.covered, tick, now)
		elif d.dist < Fauna.FIGURE_FAR and tall > 5.0:
			var thick := clampf(tall / 40.0, 1.3, 3.0)
			for pass_ in 2:
				for k in range(0, flat.size(), 2):
					if d.covered and _hash01(tick * 31 + k * 7 + d.id * 131) < 0.45:
						continue
					_canvas.draw_line(flat[k], flat[k + 1], Color(0, 0, 0, 0.55) if pass_ == 0 else ANIMAL,
							thick + (2.0 if pass_ == 0 else 0.0), true)
		else:
			_canvas.draw_circle(c, 2.5, ANIMAL)
		var kind := "WOLF" if d.wolf else ("BEAR" if d.bear else ("RAPTOR" if d.raptor else ("BIRDS" if d.bird else "DEER")))
		var was: Array = boxes.get(d.herd, [box, 0, 0.0, INF, false, kind])
		boxes[d.herd] = [was[0].merge(box), was[1] + 1, maxf(was[2], fauna.sure(d)), minf(was[3], d.dist),
				was[4] or d.stag, kind]
	for herd: int in boxes:
		var b: Array = boxes[herd]
		var size: Vector2 = b[0].size.max(Vector2(18.0, 14.0)) + Vector2(12.0, 12.0)
		var r := Rect2(b[0].get_center() - size / 2.0, size)
		var arm := minf(8.0, size.x * 0.3)
		for corner in 4:
			var at := Vector2(r.position.x if corner % 2 == 0 else r.end.x, r.position.y if corner < 2 else r.end.y)
			var sx := 1.0 if corner % 2 == 0 else -1.0
			var sy := 1.0 if corner < 2 else -1.0
			_line(at, at + Vector2(arm * sx, 0.0), ANIMAL)
			_line(at, at + Vector2(0.0, arm * sy), ANIMAL)
		var what: String = b[5] + (" ×%d" % b[1] if b[1] > 1 else "") + (" · STAG" if b[4] else "")
		if b[5] == "BEAR" and b[1] > 1:          # (a sow and her cubs)
			what = "BEAR + %d CUB%s" % [b[1] - 1, "S" if b[1] > 2 else ""]
		_write(Vector2(r.get_center().x, r.position.y - 4.0), "%s  %d%%  ·  %s" % [what, roundi(b[2] * 100.0), _gap(b[3])],
				11, HORIZONTAL_ALIGNMENT_CENTER, ANIMAL)


## A figure as the LiDAR's look draws it (P): not its bones but a web over them, alive. Its points: the joints, and
## more along each bone, sliding up and down it and breathing out from it; each joined to those near it by a line
## fainter the longer it is, some flickering in and out; the points bright. Its colours split a little, as the
## frame's (camera_feed.gdshader's glitch). Under the trees: what the leaves let through. (flat: the bones, in
## pairs, on the view; more: points besides, the head's; tall: the figure's height on the view, in pixels.)
func _plexus(flat: PackedVector2Array, more: PackedVector2Array, col: Color, seed: int, tall: float, covered: bool,
		tick: int, now: float) -> void:
	var pts := PackedVector2Array()
	var near := maxf(tall * 0.03, 0.6)
	var add := func(v: Vector2) -> void:
		for q in pts:
			if q.distance_squared_to(v) < near * near:
				return
		pts.append(v)
	var breath := tall * 0.035
	for k in range(0, flat.size(), 2):
		var a := flat[k]
		var b := flat[k + 1]
		add.call(a)
		add.call(b)
		var along := b - a
		if along.length() < 2.0:
			continue
		var side := along.orthogonal().normalized()
		var many := clampi(int(along.length() / maxf(tall * 0.12, 4.0)), 1, 3)
		for i in many:
			var z := float(seed * 13 + k * 5 + i * 3)
			var t := (i + 0.5 + 0.35 * sin(now * 1.3 + z)) / many
			add.call(a + along * t + side * breath * sin(now * 2.1 + z * 1.7))
	for v in more:
		add.call(v)
	var reach := tall * 0.3
	var lines := PackedVector2Array()
	var cols := PackedColorArray()
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			var dd := pts[i].distance_to(pts[j])
			if dd > reach or dd < 0.5:
				continue
			var h := _hash01(tick * 17 + seed * 131 + i * 31 + j * 7)
			if h < (0.45 if covered else 0.12):
				continue                # (flickering; under the trees, much more of it gone)
			var a := pow(1.0 - dd / reach, 1.4) * 0.9
			lines.append_array([pts[i], pts[j]])
			cols.append(Color(col.r, col.g, col.b, a))   # (one a line)
	if lines.is_empty():
		return
	var thin := clampf(tall / 120.0, 0.8, 1.6)
	var split := maxf(1.0, tall / 90.0)
	var shift := Vector2(split, 0.0)
	var tint := func(c: Color, m: Color) -> PackedColorArray:   # (the web's red and blue drawn apart)
		var out := PackedColorArray()
		for q in cols:
			out.append(Color(m.r, m.g, m.b, q.a * c.a))
		return out
	var moved := func(by: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q in lines:
			out.append(q + by)
		return out
	_canvas.draw_multiline_colors(moved.call(-shift), tint.call(Color(1, 1, 1, 0.45), Color(1.0, 0.1, 0.25)), thin)
	_canvas.draw_multiline_colors(moved.call(shift), tint.call(Color(1, 1, 1, 0.35), Color(0.1, 0.7, 1.0)), thin)
	_canvas.draw_multiline_colors(lines, cols, thin)
	var dot := clampf(tall / 70.0, 1.0, 2.6)
	for k in pts.size():
		var glow := 0.55 + 0.45 * sin(now * 3.0 + k * 1.7 + seed)
		_canvas.draw_circle(pts[k], dot * 1.8, Color(col.r, col.g, col.b, 0.18 * glow))
		_canvas.draw_circle(pts[k], dot, Color(1.0, lerpf(col.g, 1.0, 0.4), lerpf(col.b, 0.8, 0.4), 0.6 + 0.4 * glow))


static func _hash01(n: int) -> float:   # a number's own, between 0 and 1
	var x := (n * 374761393 + 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float(x & 0xffff) / 65535.0


func _gap(d: float) -> String:          # how far, as the bars say it
	return "%.1f m" % d if d < 9.95 else "%d m" % roundi(d)


## The LiDAR view's ladder: the horizon and every 10 degrees above and below it (out to 30), across the middle of
## the view, as they lie in it (tilted as the eye banks); a gap in the middle for the nose and the aim. Faint.
func _draw_ladder(w: float, h: float) -> void:
	var fwd := -_cam.global_transform.basis.z
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	if flat.length() < 0.1:             # (looking nearly straight down or up: no horizon to speak of)
		return
	flat = flat.normalized()
	var mid := Vector2(w, h) / 2.0
	var col := Color(INK.r, INK.g, INK.b, 0.5)
	var shade := Color(0.0, 0.0, 0.0, 0.3)
	var to_view := func(dir: Vector3) -> Vector2:
		return _cam.unproject_position(_cam.global_position + dir * 1000.0) / _cam_px() * _canvas.size
	for p in range(-30, 31, 10):
		var a := deg_to_rad(p)
		var dir := flat * cos(a) + Vector3.UP * sin(a)
		if _cam.is_position_behind(_cam.global_position + dir * 1000.0):
			continue
		var s: Vector2 = to_view.call(dir)
		if absf(s.y - mid.y) > h * 0.32 or absf(s.x - mid.x) > w * 0.32:
			continue
		var up: Vector2 = (to_view.call(flat * cos(a + 0.02) + Vector3.UP * sin(a + 0.02)) - s).normalized()
		var across := Vector2(-up.y, up.x)
		if across.x < 0.0:
			across = -across
		var gap := 46.0
		var long := 120.0 if p == 0 else 54.0
		for side in [-1.0, 1.0]:
			var a0: Vector2 = s + across * gap * side
			var a1: Vector2 = s + across * (gap + long) * side
			_canvas.draw_line(a0, a1, shade, 3.0, true)
			_canvas.draw_line(a0, a1, col, 1.2, true)
			if p != 0:                  # (its ends turned towards the horizon; the number beside)
				var tip: Vector2 = a1 - up * 6.0 * signf(p)
				_canvas.draw_line(a1, tip, col, 1.2, true)
				_write(a1 + across * 13.0 * side + Vector2(0, 4), "%d" % p, 10, HORIZONTAL_ALIGNMENT_CENTER, col)
