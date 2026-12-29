extends RefCounted
class_name Link

var a : Vector2i # Source cell
var b : Vector2i # Sink cell
var ratio_num : int # Gear Ratio numerator
var ratio_den : int # Gear Ration Denomitor
var type : StringName # &"gear" or &"belt"
var clutch_row := -1  # -1 = always connect, 0 + = row of cyllinder that controlling
var flip_row := -1  # ตัวกลับทิศ: แถวกระบอกที่สั่ง
var boost_row := -1  # เกียร์สองสปีด
