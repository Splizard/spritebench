package main

import "shared:Toxin/Toxin"
import class "shared:Toxin/Toxin/classes"
import Classes "shared:Toxin/GD_Classes"
import "base:runtime"
import Math "core:math"
import rand "core:math/rand"

//Find and Replace THIS_CLASS_NAME with the name that you will be giving to the GDE class.

//Godot will be passing us a pointer to this struct during callbacks.
THIS_CLASS_NAME :: struct {
    speed: Toxin.Int,
    angle: Toxin.float,
    position: Toxin.Vector2,
    window: Toxin.Vector2,
    size: Toxin.Vector2,
}


window:Toxin.Vector2 = {1920, 1080}

THIS_CLASS_NAME_deets: Toxin.Class_Deets = {
    required = {
        class_struct_size = size_of(THIS_CLASS_NAME),
        init_level = .INITIALIZATION_SCENE,
        GDClass_Index = .Sprite2D,
        name = "THIS_CLASS_NAME",
    },
    create = THIS_CLASS_NAME_Init,
    vtable = &THIS_CLASS_NAME_VTable,
}

THIS_CLASS_NAME_Init :: proc(userdata: ^Toxin.Class_Deets, self: rawptr) {
    self:= cast(^Toxin.Class_Container(THIS_CLASS_NAME))self

    self.class.angle=rand.float64_range(0, Math.PI*2)
    self.class.speed=rand.int64_range(100, 600)
    self.class.window = {rand.float32_range(window.x-64, window.x), rand.float32_range(window.y-64, window.y)}
    self.class.position = {rand.float32_range(64,self.class.window.x-64), rand.float32_range(64,self.class.window.y-64)}
    self.class.size = {rand.float32_range(0,32), rand.float32_range(0,32)}
}

//******************************\\
//*******VIRTUAL METHODS********\\
//******************************\\

/*
* virtuals are basically overrides for a procedure. You likely won't be calling these yourself.
* If you want your class to tick on its own you gotta use them.
*/
THIS_CLASS_NAME_VTable: Classes.Sprite2D_vtable(THIS_CLASS_NAME) = {
    _ready= proc "c" (self: ^Toxin.Class_Container(THIS_CLASS_NAME), _: rawptr, _: rawptr) {
        context = runtime.default_context();
        class.Sprite2D_set_texture(self.self, &texture)
        class.Node2D_set_position(self.self, &self.position)
    },
    _process= proc "c" (self: ^Toxin.Class_Container(THIS_CLASS_NAME), #by_ptr p_args: struct{delta: ^Toxin.float}, _: rawptr){
        context = runtime.default_context();
        self.class.position.x+=Math.cos_f32(f32(self.class.angle))*f32(p_args.delta^)*f32(self.class.speed)
        self.class.position.y+=Math.sin_f32(f32(self.class.angle))*f32(p_args.delta^)*f32(self.class.speed)
        class.Node2D_set_position(self.self, &self.position)
        if self.position.x > self.window.x - self.size.x || self.position.x < self.size.x do self.angle = Math.PI - self.angle
        if self.position.y > self.window.y - self.size.y || self.position.y < self.size.y do self.angle = -self.angle
    },
}
