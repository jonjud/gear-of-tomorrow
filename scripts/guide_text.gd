class_name GuideText
extends RefCounted
# ข้อความทั้งหมด [ไทย, อังกฤษ] + ฉากสาธิตของแต่ละชิ้น
# ภาษาไทยขึ้นบรรทัดเองด้วย \n เพราะตัดคำอัตโนมัติไม่สวย

const UI := {
	"legend_fan": ["นับว่าใบพัดหมุนกี่รอบ ในเวลา 1 รอบของเครื่อง", "Fan turns counted over one machine cycle"],
	"legend": ["เส้นแดง = เวลาตอนนี้  ·  วงทอง = ต้องดังตรงนี้  ·  ช่องเขียว ✓ = ถูก  ·  ✕ แดง = ดังผิดจังหวะ", "Red line = now  ·  Gold ring = sound here  ·  Green ✓ = right  ·  Red ✕ = wrong beat"],
	"how_fan": ["ส่งแรงจากต้นกำลังไปให้ถึงใบพัด", "Carry power from the source to the fan"],
	"how": ["ส่งแรงจากต้นกำลังไปให้ถึง  ·  แถบล่างคือเวลา 1 รอบของเครื่อง", "Carry power from the source  ·  The bottom strip is one machine cycle"],
	"goal_strike": ["เป้าหมาย: ให้%sดังตรงจังหวะวงทอง", "Goal: make the %s sound on the gold rings"],
	"and": ["กับ", " and "],
	"goal_fan": ["เป้าหมาย: ให้ใบพัดหมุนเท่าตัวอย่าง", "Goal: spin the fan like the sample"],
	"goal_dial": ["เป้าหมาย: ให้หน้าปัดขยับตรงจังหวะวงทอง", "Goal: step the dial on the gold rings"],
	"yours": ["คลิกเพื่อหมุน  ·  คลิกขวาเพื่อรื้อ", "Click to turn  ·  Right click to remove"],
	"better": ["ลองแก้อีกรอบให้ถูกลง เล็กลง ฝืดน้อยลง (ยิ่งน้อยยิ่งดี)", "Try again: cheaper, smaller, smoother (lower is better)"],
	"first": ["กลับด่านแรก  ▶", "First level  ▶"],
	"Zone 1: Workshop": ["โรงซ่อม", "Workshop"],
	"Zone 2: Clock Tower": ["หอนาฬิกา", "Clock Tower"],
	"Zone 3: Textile Mill": ["โรงงานทอ", "Textile Mill"],
	"Zone 4: Power Station": ["สถานีไฟฟ้า", "Power Station"],
	"put": ["วาง%s ตรงช่องสีเขียว", "Place the %s on the green square"],
	"turn": ["ยังผิดจังหวะ คลิกชิ้นเดิมอีกครั้งเพื่อหมุน", "Off beat. Click it again to turn it"],
	"belt": ["กดค้าง แล้วลากตามมือ", "Hold and drag, follow the hand"],
	"pins": ["คลิกหรือลากปักหมุดตามมือ", "Click or drag to set pins"],
	"remove": ["คลิกขวาเพื่อรื้อชิ้นนี้ออก", "Right click to remove this"],
	"no_power": ["%s: ลูกเบี้ยวยังไม่หมุน ต่อแรงไปให้ถึง", "%s: the cam has no power yet"],
	"need_rod": ["%s: วางก้านกระทุ้งแนวนอน ในกรอบแดง", "%s: put a flat rod in the red box"],
	"need_cam": ["%s: วางลูกเบี้ยว ในกรอบแดง", "%s: put a cam in the red box"],
	"missed": ["%s: ยังไม่โดนครบทุกวงทอง", "%s: some golden circles are still empty"],
	"wrong": ["%s: ตีผิดจังหวะ (ดู ✕ สีแดง)", "%s: wrong beat (see the red ✕)"],
	"fan_power": ["ใบพัด: ต่อแรงไปให้ถึงกรอบแดง", "Fan: bring power to the red box"],
	"fan_wrong": ["ใบพัด: ยังหมุนไม่เหมือนตัวอย่าง", "Fan: not spinning like the sample yet"],
	"dial_need": ["หน้าปัด: วางเจนีวาที่มีแรงไว้ทางซ้าย", "Dial: put a powered geneva on its left"],
	"no_lever": ["คลัตช์ยังไม่มีก้านสั่ง ลากจากกระบอกหมุดไปหามัน", "Drag from the drum to the clutch to control it"],
	"jam": ["ติดขัดที่จังหวะ %d: สองทางหมุนขัดกัน", "Jammed on beat %d: two paths disagree"],
	"open_loop": ["ครบรอบแล้ว ลูกเบี้ยวไม่กลับท่าเดิม", "The cam does not end where it started"],
	"won": ["สำเร็จ! เครื่องของคุณเดินแล้ว", "Solved! Your machine works"],
	"cost": ["ต้นทุน", "Cost"],
	"now": ["ตอนนี้", "Now"],
	"best": ["ดีสุด", "Best"],
	"target": ["เป้าดาว", "Star"],
	"open": ["เปิด", "Load"],
	"undo": ["ย้อนกลับ (Z)", "Undo (Z)"],
	"lever_row": ["ก้าน %d", "Lever %d"],
	"fan_row": ["ต้องหมุน %s รอบ · ตอนนี้ %s รอบ", "Need %s turns · now %s"],
	"help": ["คลิก: วาง/หมุน · ลากชิ้น: ย้าย\nคลิกขวาค้าง: ลบ · ล้อเมาส์: หมุน", "Click: place/turn · drag: move\nHold right: erase · wheel: turn"],
	"price_part": ["ราคา $%d · พื้นที่ %d ช่อง · ฝืด %s × ความเร็ว", "Price $%d · area %d · friction %s × speed"],
	"price_belt": ["สายละ $%d (รอกฟรี) · พื้นที่ 2 ช่อง · ฝืด 0.5", "$%d per belt (pulleys free) · area 2 · friction 0.5"],
	"price_drum": ["กระบอกฟรี · ก้านละ $3 + ช่องละ $1", "Drum free · each lever $3 + $1 per cell"],
	"area": ["พื้นที่", "Area"],
	"friction": ["ความฝืด", "Friction"],
	"star_row": ["%s  ตอนนี้ %s · ดีสุด %s · ดาว ≤ %s", "%s  now %s · best %s · star ≤ %s"],
	"record": ["สถิติใหม่!", "New record!"],
	"all_stars": ["ครบ 3 ดาว! สุดยอดช่าง", "All 3 stars! Master tinkerer"],
	"Zone 5: Masterworks": ["โซน 5: ผลงานชั้นครู", "Zone 5: Masterworks"],
	"score": ["ต้นทุน %d (ดีสุด %d)  ·  พื้นที่ %d (%d)  ·  ฝืด %.1f (%.1f)", "Cost %d (best %d)  ·  Area %d (%d)  ·  Friction %.1f (%.1f)"],
	"next": ["ด่านต่อไป  ▶", "Next  ▶"],
	"again": ["เริ่มใหม่", "Restart"],
	"play": ["เล่น", "Play"],
	"pause": ["หยุด", "Pause"],
	"slow": ["ช้า", "Slow"],
	"source": ["ต้นกำลัง", "POWER"],
	"wanted": ["ต้องการ", "Wanted"],
	"controls": ["คลิกซ้าย วาง/หมุน  ·  คลิกขวา รื้อ  ·  R หมุน  ·  M ปิดเสียง", "Left: place/turn  ·  Right: remove  ·  R turn  ·  M mute"],
	"bell": ["ระฆัง", "Bell"], "hammer": ["ค้อน", "Hammer"], "fan": ["ใบพัด", "Fan"], "dial": ["หน้าปัด", "Dial"],
}

# ชนิด: [ชื่อไทย, ชื่ออังกฤษ, คำอธิบายไทย, คำอธิบายอังกฤษ]
const PARTS := {
	&"gear": ["เฟือง", "Gear", "ส่งแรงให้ชิ้นที่ติดกัน\nและหมุนกลับทิศ", "Passes power to neighbours\nand flips direction"],
	&"gear2": ["เฟืองกลาง", "Medium gear", "ใหญ่เป็น 2 เท่า\nจึงหมุนช้าลงครึ่งหนึ่ง", "Twice as big,\nso half as fast"],
	&"gear3": ["เฟืองใหญ่", "Large gear", "เอื้อมได้ไกล\nแต่หมุนช้าลง 3 เท่า", "Reaches far,\n3x slower"],
	&"cam": ["ลูกเบี้ยว 2 พู", "Cam (2 bumps)", "ปุ่มนูนดันก้าน\nรอบละ 2 ครั้ง  (คลิกซ้ำ = เลื่อนจังหวะ)", "Bumps push the rod\ntwice a turn  (click again = shift)"],
	&"cam1": ["ลูกเบี้ยว 1 พู", "Cam (1 bump)", "ปุ่มนูนดันก้าน\nรอบละครั้ง  (คลิกซ้ำ = เลื่อนจังหวะ)", "One push per turn\n(click again = shift)"],
	&"rod": ["ก้านกระทุ้ง", "Rod", "รับแรงดันจากลูกเบี้ยว\nไปตีระฆังหรือค้อน", "Carries the cam's push\nto the bell or hammer"],
	&"pulley": ["รอกสายพาน", "Belt pulley", "วาง 2 ตัว แล้วลากหากัน\nข้ามกำแพงได้ ทิศเดิม", "Place 2, drag between them\nCrosses walls, same direction"],
	&"clutch": ["คลัตช์", "Clutch", "มีหมุด = ต่อแรง\nไม่มีหมุด = ตัดแรง", "Pin = connected\nNo pin = cut"],
	&"drum": ["กระบอกหมุด", "Pin drum", "สั่งคลัตช์ตามจังหวะ\nลากจากกระบอกไปหาคลัตช์", "Commands parts on the beat\nDrag from drum to clutch"],
	&"geneva": ["เจนีวา", "Geneva", "หมุนหน้าปัดทีละขั้น\nแล้วหยุดค้าง", "Turns the dial one step,\nthen holds"],
	&"comp": ["เฟืองประกอบ", "Compound gear", "ด้านสีแดงฟันเยอะ\nชิ้นถัดไปหมุนเร็ว x2", "The red side has more teeth:\nnext gear spins x2"],
	&"worm": ["เฟืองหนอน", "Worm gear", "เลี้ยวมุม และ\nช้าลง 8 เท่า", "Turns a corner,\n8x slower"],
	&"rev": ["ตัวกลับทิศ", "Reverser", "จังหวะที่มีหมุด\nหมุนกลับทาง", "Pinned beats\nspin backwards"],
	&"two": ["เกียร์สองสปีด", "Two-speed", "จังหวะที่มีหมุด\nเร็วเป็น 2 เท่า", "Pinned beats\nrun x2"],
	&"bevel": ["เพลาดอกจอก", "Shaft", "ลากหากันเป็นเส้นตรง\nลอยข้ามชิ้นอื่นได้", "Drag in a straight line\nPasses over things"],
	&"sprocket": ["จานโซ่", "Sprocket", "โซ่เส้นเดียวขับหลายจาน\nลากเฉียงได้", "One chain drives many,\neven diagonally"],
	&"dynamo": ["ไดนาโม", "Dynamo", "เปลี่ยนแรงหมุนเป็นไฟฟ้า\nลากสายไปหามอเตอร์", "Makes electricity\nDrag a wire to a motor"],
	&"motor": ["มอเตอร์", "Motor", "รับไฟจากไดนาโม\nหมุนความเร็วคงที่", "Powered by a dynamo,\nalways speed 1"],
	&"diff": ["ดิฟเฟอเรนเชียล", "Differential", "รับแรงจากบนและล่าง\nออกขวาเป็นค่าเฉลี่ย", "Takes top and bottom,\noutputs the average"],
}

# ฉากสาธิต: p = [x, y, ชนิด, rot], belts, lever = [กระบอก, ชิ้น], wall, target = [x, y, ชนิด]
const CLUTCHED := [[0,0,&"source"], [2,0,&"gear"], [1,1,&"drum"]]
const CAMMED := [[0,0,&"source"], [1,0,&"gear"], [3,0,&"rod"]]

static func demo(type: StringName) -> Dictionary:
	match type:
		&"gear": return {"p": [[0,0,&"source"], [1,0,&"gear"], [2,0,&"gear"]]}
		&"gear2": return {"p": [[0,0,&"source"], [1,0,&"gear2"], [3,0,&"gear"]]}
		&"gear3": return {"p": [[0,1,&"source"], [1,0,&"gear3"], [4,1,&"gear"]]}
		&"cam", &"rod": return {"p": CAMMED + [[2,0,&"cam"]], "target": [4,0,&"bell"]}
		&"cam1": return {"p": CAMMED + [[2,0,&"cam1"]], "target": [4,0,&"bell"]}
		&"pulley": return {"p": [[0,0,&"source"], [1,0,&"pulley"], [3,0,&"pulley"]], "wall": [[2,0]], "belts": [[[1,0],[3,0]]]}
		&"clutch", &"drum": return {"p": CLUTCHED + [[1,0,&"clutch"]], "lever": [[1,1],[1,0]]}
		&"rev": return {"p": CLUTCHED + [[1,0,&"rev"]], "lever": [[1,1],[1,0]]}
		&"two": return {"p": CLUTCHED + [[1,0,&"two"]], "lever": [[1,1],[1,0]]}
		&"geneva": return {"p": [[0,0,&"source"], [1,0,&"gear"], [2,0,&"geneva"]], "target": [3,0,&"dial"]}
		&"comp": return {"p": [[0,0,&"source"], [1,0,&"comp"], [2,0,&"gear"]]}
		&"worm": return {"p": [[0,0,&"source"], [1,0,&"worm",1], [1,1,&"gear"]]}
		&"bevel": return {"p": [[0,0,&"source"], [1,0,&"bevel"], [3,0,&"bevel"]], "wall": [[2,0]], "belts": [[[1,0],[3,0]]]}
		&"sprocket": return {"p": [[0,0,&"source"], [1,0,&"sprocket"], [3,0,&"sprocket"], [3,1,&"sprocket"]], "belts": [[[1,0],[3,0]], [[1,0],[3,1]]]}
		&"dynamo", &"motor": return {"p": [[0,0,&"source"], [1,0,&"dynamo"], [3,0,&"motor"]], "wall": [[2,0]], "belts": [[[1,0],[3,0]]]}
		&"diff": return {"p": [[0,1,&"source"], [1,1,&"gear"], [1,0,&"gear"], [2,0,&"gear"], [1,2,&"gear"], [2,2,&"gear"], [2,1,&"diff"], [3,1,&"gear"]]}
	return {"p": []}
