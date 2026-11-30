/*
This file is the starting point of your game.

Some important procedures are:
- game_init_window: Opens the window
- game_init: Sets up the game state
- game_update: Run once per frame
- game_should_close: For stopping your game when close button is pressed
- game_shutdown: Shuts down game and frees memory
- game_shutdown_window: Closes window

The procs above are used regardless if you compile using the `build_release`
script or the `build_hot_reload` script. However, in the hot reload case, the
contents of this file is compiled as part of `build/hot_reload/game.dll` (or
.dylib/.so on mac/linux). In the hot reload cases some other procedures are
also used in order to facilitate the hot reload functionality:

- game_memory: Run just before a hot reload. That way game_hot_reload.exe has a
	pointer to the game's memory that it can hand to the new game DLL.
- game_hot_reloaded: Run after a hot reload so that the `g` global
	variable can be set to whatever pointer it was in the old DLL.

NOTE: When compiled as part of `build_release`, `build_debug` or `build_web`
then this whole package is just treated as a normal Odin package. No DLL is
created.
*/

package game

// import "core:fmt"
// import "core:math"
import "core:math/linalg"
import "core:math/rand"
import rl "vendor:raylib"

PIXEL_WINDOW_HEIGHT :: 180

Game_Memory :: struct {
	player_texture: rl.Texture,
	player: struct { using position: rl.Vector2, 
					 collider: rl.Rectangle },
	tick: i64,
	bullet_timer: f64,
	bullet_count: int,
	bullets: [dynamic]struct {id: int, 
							  using position: rl.Vector2,
							  collider: rl.Rectangle},
	enemy_timer: f64,
	enemy_count: int,
	enemies: [dynamic]struct {id: int, 
							  using position: rl.Vector2,
							  collider: rl.Rectangle},

	offset: f32,
	
	run: bool,
}

g: ^Game_Memory

game_camera :: proc() -> rl.Camera2D {
	// w := f32(rl.GetScreenWidth())
	h := f32(rl.GetScreenHeight())

	return {
		zoom = h/PIXEL_WINDOW_HEIGHT,
		target = {0, 0},
		offset = {0, 0},
	}
}

ui_camera :: proc() -> rl.Camera2D {
	return {
		zoom = f32(rl.GetScreenHeight())/PIXEL_WINDOW_HEIGHT,
	}
}

update :: proc() {
	input: rl.Vector2

	w := f32(rl.GetScreenWidth())
	h := f32(rl.GetScreenHeight())

	g.tick += 1
	g.bullet_timer += f64(rl.GetFrameTime())
	g.enemy_timer += f64(rl.GetFrameTime())

	if rl.IsKeyDown(.UP) || rl.IsKeyDown(.W) {
		input.y -= 1
	}
	if rl.IsKeyDown(.DOWN) || rl.IsKeyDown(.S) {
		input.y += 1
	}
	if rl.IsKeyDown(.LEFT) || rl.IsKeyDown(.A) {
		input.x -= 1
	}
	if rl.IsKeyDown(.RIGHT) || rl.IsKeyDown(.D) {
		input.x += 1
	}
	if rl.IsKeyDown(.LEFT_CONTROL) {
		if g.bullet_timer / 0.125 >= 1 {
			g.bullet_count += 1
			append(&g.bullets, { id = g.bullet_count, position = { g.player.position.x + 12, g.player.position.y } })
			g.bullet_timer = 0
		}
	}

	input = linalg.normalize0(input)

	g.player.position += input * rl.GetFrameTime() * 100
	g.player.collider.x = g.player.position.x
	g.player.collider.y = g.player.position.y

	for &bullet in g.bullets {
		bullet.position.y -= 2
		bullet.collider = (rl.Rectangle){ 
											x =      bullet.position.x - 2,
											y =      bullet.position.y - 2,
											width =  2 * 2,
											height = 2 * 2,
										}

		if (abs(bullet.position.y)) > h {
			pop_front(&g.bullets)
			// rl.DrawText(fmt.ctprintf("Bullet removed"), 5, 10, 8, rl.WHITE)
		}
	}


	if g.enemy_timer / 2.0 >= 1 {
		g.enemy_count += 1
		random_x_pos :=  f32((rand.float32() * (w / g.offset))) 
		random_y_pos :=  f32(-10.0)
		append(&g.enemies, { id = g.enemy_count, position = { random_x_pos, random_y_pos } })
		g.enemy_timer = 0
		// rl.DrawText(fmt.ctprintf("Added enemy"), 5, 10, 8, rl.WHITE)
	}

	for &enemy, eI in g.enemies {
		enemy.position.y += 0.5
		pos := abs(enemy.position.y)
		enemy.collider = (rl.Rectangle){
											x =      enemy.position.x - 5,
											y =      enemy.position.y - 5,
											width =  5 * 2,
											height = 5 * 2,
										}

		if pos > h {
			pop_front(&g.enemies)
			// rl.DrawText(fmt.ctprintf("Enemy removed"), 5, 10, 8, rl.WHITE)
		}

		if rl.CheckCollisionRecs(
				g.player.collider,
				enemy.collider,
			) {
				remove_range(&g.enemies,
								eI,
								eI + 1)
				// rl.DrawText(fmt.ctprintf("Oops, you got hit!"), i32(g.player.position.x), i32(g.player.position.y), 21, rl.WHITE)
		}
	}

	for &bullet, bI in g.bullets {
		for &enemy, eI in g.enemies {
			if rl.CheckCollisionRecs(
				bullet.collider,
				enemy.collider,
			) {
				remove_range(&g.bullets, 
								bI,
								bI + 1)
				remove_range(&g.enemies,
								eI,
								eI + 1)
			}
		}
	}

	if rl.IsKeyPressed(.ESCAPE) {
		g.run = false
	}
}

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.BLACK)

	rl.BeginMode2D(game_camera())
	rl.DrawTextureEx(g.player_texture, g.player.position, 0, 1, rl.WHITE)

	for bullet in g.bullets {
		rl.DrawCircleV(bullet.position, 2.0, rl.RED)
		// rl.DrawRectangleRec(bullet.collider, rl.BLUE)
	}

	for enemy in g.enemies {
		rl.DrawCircleV(enemy.position, 5.0, rl.GREEN)
		// rl.DrawRectangleRec(enemy.collider, rl.BLUE)
	}

	rl.EndMode2D()

	rl.BeginMode2D(ui_camera())

	// NOTE: `fmt.ctprintf` uses the temp allocator. The temp allocator is
	// cleared at the end of the frame by the main application, meaning inside
	// `main_hot_reload.odin`, `main_release.odin` or `main_web_entry.odin`.
	// rl.DrawText(fmt.ctprintf("player.position: %v", g.player.position), 5, 5, 8, rl.WHITE)

	rl.EndMode2D()

	rl.EndDrawing()
}

@(export)
game_update :: proc() {
	update()
	draw()

	// Everything on tracking allocator is valid until end-of-frame.
	free_all(context.temp_allocator)
}

@(export)
game_init_window :: proc() {
	rl.SetConfigFlags({.WINDOW_RESIZABLE, .VSYNC_HINT})
	rl.InitWindow(1280, 720, "Witch Shooter! Odin")
	rl.SetWindowPosition(200, 200)
	rl.SetTargetFPS(60)
	rl.SetExitKey(nil)
}

@(export)
game_init :: proc() {
	g = new(Game_Memory)

	g^ = Game_Memory {
		run = true,
		tick = 0,
		player = { position = { 150, 80 }, collider = { 150, 80, 20, 22 }},
		offset = f32(3.1), // 3.1 is derived from the zoom factor, value from my ass

		// You can put textures, sounds and music in the `assets` folder. Those
		// files will be part any release or web build.
		player_texture = rl.LoadTexture("assets/witch.png"),
	}

	game_hot_reloaded(g)
}

@(export)
game_should_run :: proc() -> bool {
	when ODIN_OS != .JS {
		// Never run this proc in browser. It contains a 16 ms sleep on web!
		if rl.WindowShouldClose() {
			return false
		}
	}

	return g.run
}

@(export)
game_shutdown :: proc() {
	free(g)
}

@(export)
game_shutdown_window :: proc() {
	rl.CloseWindow()
}

@(export)
game_memory :: proc() -> rawptr {
	return g
}

@(export)
game_memory_size :: proc() -> int {
	return size_of(Game_Memory)
}

@(export)
game_hot_reloaded :: proc(mem: rawptr) {
	g = (^Game_Memory)(mem)

	// Here you can also set your own global variables. A good idea is to make
	// your global variables into pointers that point to something inside `g`.
}

@(export)
game_force_reload :: proc() -> bool {
	return rl.IsKeyPressed(.F5)
}

@(export)
game_force_restart :: proc() -> bool {
	return rl.IsKeyPressed(.F6)
}

// In a web build, this is called when browser changes size. Remove the
// `rl.SetWindowSize` call if you don't want a resizable game.
game_parent_window_size_changed :: proc(w, h: int) {
	rl.SetWindowSize(i32(w), i32(h))
}
