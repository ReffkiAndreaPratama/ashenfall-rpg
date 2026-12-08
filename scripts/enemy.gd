extends Area2D

@export var hp := 2
@export var max_hp := 2
@export var spd := 60.0
@export var is_boss := false
@export var tier := "normal" # normal, regular, boss, dragon
@export var touch_damage := 1
@export var reward := 6
var base_scale := 1.0
var flip_h := false
var shoot_cd := 1.5
var charge_cd := 2.0
var charging := 0.0
