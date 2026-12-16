# name: Space Invaders
# icon: S
# group: GAMES
# version: 1.0
# size: 90x32
# desc: Space Invaders - 55 invaders, shields, mystery ship, waves, sound, best score saved

# Install:  install C:\path\to\spaceinvaders.q      then start it by typing   spaceinvaders
# Keys:  Left / Right (or A / D) move   Space (or Up / W / X) fire   P pause   R restart   Esc menu / quit
# Needs a window of at least 84 x 32 (maximise the window or press Alt+Enter for full screen).
# On Windows the cannon follows the real key state, so holding Left / Right moves smoothly.

let FW = 80            # playfield width (columns)
let FH = 26            # playfield height (rows)
let COLS = 11
let ROWS = 5
let PY = 24            # the cannon's row
let SY = 19            # first of the 3 shield rows
let POINTS = [30, 20, 20, 10, 10]
let IC = ["#ff66ff", "#55ffff", "#55ffff", "#66ff66", "#66ff66"]
let GL = [["/O\\", "|O|"], ["<M>", "(M)"], ["{@}", "}@{"]]

let state = "menu"        # menu, play, paused, dying, wave, over
let state_until = 0
let score = 0
let hi = 0
let lives = 3
let wave = 1
let next_life = 1500
let SAVE = ""

# clock and input
let last_now = 0
let gt = 0
let KH_OK = false
let HELD = [false, false]
let STAMP = [0, 0]
let fire_want = 0

# player
let px = 38
let pxf = 38.0
let bullet_on = false
let bx = 0
let by = 0.0

# invaders
let alive = []
let nalive = 0
let fx = 0
let fy = 2
let idir = 1
let step_t = 0
let frame = 0
let march_i = 0

# shields, bombs, extras
let SH = []
let bombs = []
let bomb_t = 0
let ufo_on = false
let ux = 0.0
let udir = 1
let ufo_t = 0
let booms = []
let msg = ""
let msg_until = 0

# ------------------------------------------------------------ sound (silent when muted)
fn sfx(n) {
    if n == "shoot" { snd_tone([[1400, 15, 50, "square"], [700, 35, 50, "square"]]) }
    else if n == "kill" { snd_tone([[420, 25, 70, "square"], [210, 50, 70, "triangle"]]) }
    else if n == "hit" { snd_tone([[330, 90, 90, "square"], [262, 90, 90, "square"], [196, 90, 90, "square"], [147, 90, 90, "square"], [110, 90, 90, "square"], [82, 250, 90, "square"]]) }
    else if n == "ufo" { snd_tone([[880, 40, 40, "sine"], [1040, 40, 40, "sine"], [880, 40, 40, "sine"]]) }
    else if n == "ufokill" { snd_tone([[300, 50, 80, "square"], [450, 50, 80, "square"], [600, 50, 80, "square"], [900, 150, 80, "square"]]) }
    else if n == "wave" { snd_tone([[523, 90, 80, "triangle"], [659, 90, 80, "triangle"], [784, 90, 80, "triangle"], [1047, 300, 80, "triangle"]]) }
    else if n == "over" { snd_tone([[392, 150, 90, "square"], [330, 150, 90, "square"], [262, 150, 90, "square"], [196, 450, 90, "square"]]) }
    else if n == "life" { snd_tone([[784, 60, 70, "triangle"], [1047, 60, 70, "triangle"], [1319, 160, 70, "triangle"]]) }
    else if n == "bomb" { snd_tone([[160, 25, 40, "triangle"]]) }
}

fn march_sound() {
    let notes = [98, 87, 82, 73]
    snd_tone([[notes[march_i % 4], 45, 55, "triangle"]])
    march_i = march_i + 1
}

# ------------------------------------------------------------ helpers
fn set_run(on) {
    if on { os_busy(2) } else { os_busy(false) }
}

fn zpad(n, w) {
    let s = str(n)
    while len(s) < w { s = "0" + s }
    return s
}

fn load_hi() {
    SAVE = "/home/" + os_user() + "/invaders.sav"
    let r = os_try(fs_read, [SAVE])
    if r["ok"] {
        let v = os_try(num, [str_trim(r["value"])])
        if v["ok"] { hi = v["value"] }
    }
}

fn save_hi() {
    os_try(fs_write, [SAVE, str(hi) + "\n"])
}

fn say(t) {
    msg = t
    msg_until = gt + 2.5
}

# ------------------------------------------------------------ building a wave
fn build_shields() {
    SH = []
    for r in range(0, 3) {
        let row = []
        for c in range(0, FW) { push(row, 0) }
        push(SH, row)
    }
    let shape = [" ####### ", "#########", "###   ###"]
    for s in range(0, 4) {
        let x0 = 6 + s * 19
        for r in range(0, 3) {
            for c in range(0, 9) {
                if slice(shape[r], c, c + 1) == "#" { SH[r][x0 + c] = 1 }
            }
        }
    }
}

fn build_invaders() {
    alive = []
    for i in range(0, COLS * ROWS) { push(alive, true) }
    nalive = COLS * ROWS
    fx = 12
    fy = 2 + min(wave - 1, 5) * 2
    idir = 1
    step_t = gt + 0.5
    frame = 0
}

fn new_wave_state() {
    build_invaders()
    build_shields()
    bombs = []
    bullet_on = false
    booms = []
    ufo_on = false
    ufo_t = gt + 12 + os_rand(15)
    bomb_t = gt + 1.5
    px = floor(FW / 2) - 1
    pxf = px + 0.0
}

fn start_game() {
    score = 0
    lives = 3
    wave = 1
    next_life = 1500
    gt = 0
    last_now = os_clock()
    HELD = [false, false]
    fire_want = 0
    new_wave_state()
    state = "play"
    set_run(true)
}

fn step_delay() {
    let d = 0.02 + 0.42 * nalive / 55
    let k = 1.0
    for i in range(1, wave) { k = k * 0.9 }
    d = d * k
    if d < 0.02 { d = 0.02 }
    return d
}

# ------------------------------------------------------------ invaders
fn lowest_row() {
    let low = -1
    for r in range(0, ROWS) {
        for c in range(0, COLS) { if alive[r * COLS + c] { low = r } }
    }
    return low
}

fn erase_shields() {
    for r in range(0, ROWS) {
        let y = fy + 2 * r
        if y >= SY and y <= SY + 2 {
            for c in range(0, COLS) {
                if alive[r * COLS + c] {
                    for k in range(0, 3) {
                        let x = fx + 4 * c + k
                        if x >= 0 and x < FW { SH[y - SY][x] = 0 }
                    }
                }
            }
        }
    }
}

fn march() {
    let lo = 99
    let hi2 = -1
    for c in range(0, COLS) {
        for r in range(0, ROWS) {
            if alive[r * COLS + c] {
                if c < lo { lo = c }
                if c > hi2 { hi2 = c }
            }
        }
    }
    if hi2 < 0 { return nil }
    let left = fx + 4 * lo
    let right = fx + 4 * hi2 + 2
    if idir > 0 and right + 1 > FW - 1 { fy = fy + 1 idir = -1 }
    else if idir < 0 and left - 1 < 0 { fy = fy + 1 idir = 1 }
    else { fx = fx + idir }
    frame = 1 - frame
    march_sound()
    erase_shields()
    let low = lowest_row()
    if low >= 0 and fy + 2 * low >= PY - 1 {
        lives = 0
        end_game("The invaders have landed!")
    }
}

fn kill_invader(r, c) {
    alive[r * COLS + c] = false
    nalive = nalive - 1
    add_score(POINTS[r])
    push(booms, [fx + 4 * c, fy + 2 * r, gt + 0.18, "\\|/"])
    sfx("kill")
}

fn add_score(n) {
    score = score + n
    if score >= next_life {
        lives = lives + 1
        next_life = next_life + 1500
        sfx("life")
        say("Extra life!")
    }
}

# ------------------------------------------------------------ the shots
fn shield_cell(x, y) {
    if y >= SY and y <= SY + 2 and x >= 0 and x < FW {
        if SH[y - SY][x] == 1 { return true }
    }
    return false
}

fn damage_shield(x, y) {
    let yy = y - SY
    SH[yy][x] = 0
    # a little more damage around the hit, like the real game
    if os_rand(2) == 0 and x + 1 < FW { SH[yy][x + 1] = 0 }
    if os_rand(2) == 0 and x > 0 { SH[yy][x - 1] = 0 }
}

# does the player's bullet hit something at (x, y)?  true = the bullet is used up
fn bullet_hit(x, y) {
    if shield_cell(x, y) {
        damage_shield(x, y)
        return true
    }
    if y == 0 and ufo_on and x >= floor(ux) and x < floor(ux) + 5 {
        ufo_on = false
        let pts = [50, 100, 150, 300]
        let p = pts[os_rand(4)]
        add_score(p)
        push(booms, [floor(ux), 0, gt + 0.4, "*" + str(p) + "*"])
        sfx("ufokill")
        return true
    }
    let rr = y - fy
    if rr >= 0 and rr % 2 == 0 {
        let r = floor(rr / 2)
        let rel = x - fx
        if r < ROWS and rel >= 0 {
            let c = floor(rel / 4)
            if c < COLS and rel % 4 < 3 and alive[r * COLS + c] {
                kill_invader(r, c)
                return true
            }
        }
    }
    return false
}

fn move_bullet(dt) {
    let ny = by - 30 * dt
    let y = floor(by) - 1
    let y1 = floor(ny)
    let used = false
    while y >= y1 and not used {
        if y < 0 { used = true }
        else if bullet_hit(bx, y) { used = true }
        y = y - 1
    }
    if used { bullet_on = false } else { by = ny }
}

fn spawn_bomb() {
    # pick a column that still has invaders; the lowest invader of it drops the bomb
    let cols = []
    for c in range(0, COLS) {
        for r in range(0, ROWS) { if alive[r * COLS + c] { push(cols, c) } }
    }
    if len(cols) == 0 { return nil }
    let c = cols[os_rand(len(cols))]
    let pc = floor((px + 1 - fx) / 4)
    if os_rand(10) < 3 and pc >= 0 and pc < COLS {
        for r in range(0, ROWS) { if alive[r * COLS + pc] { c = pc } }
    }
    let low = -1
    for r in range(0, ROWS) { if alive[r * COLS + c] { low = r } }
    if low < 0 { return nil }
    push(bombs, [fx + 4 * c + 1, fy + 2 * low + 1.0, os_rand(2)])
    sfx("bomb")
}

fn move_bombs(dt) {
    let keep = []
    let speed = 9 + wave
    if speed > 16 { speed = 16 }
    for b in bombs {
        let ny = b[1] + speed * dt
        let y = floor(b[1]) + 1
        let y1 = floor(ny)
        let gone = false
        while y <= y1 and not gone {
            if y >= PY and y <= PY and b[0] >= px and b[0] <= px + 2 {
                player_hit()
                gone = true
            } else if shield_cell(b[0], y) {
                damage_shield(b[0], y)
                gone = true
            } else if y >= FH - 1 { gone = true }
            y = y + 1
        }
        # a bomb meets the player's bullet
        if not gone and bullet_on and abs(b[0] - bx) == 0 and abs(floor(ny) - floor(by)) <= 1 {
            bullet_on = false
            gone = true
            push(booms, [b[0], floor(ny), gt + 0.12, "x"])
        }
        if not gone {
            b[1] = ny
            push(keep, b)
        }
        if state != "play" { return nil }
    }
    bombs = keep
}

fn player_hit() {
    lives = lives - 1
    bombs = []
    bullet_on = false
    sfx("hit")
    push(booms, [px, PY, gt + 1.1, "\\*|*/"])
    if lives <= 0 {
        end_game("")
    } else {
        state = "dying"
        state_until = os_clock() + 1.3
    }
}

fn end_game(why) {
    state = "over"
    set_run(false)
    msg = why
    if score > hi {
        hi = score
        save_hi()
    }
    sfx("over")
}

fn after_death() {
    bombs = []
    bullet_on = false
    booms = []
    px = floor(FW / 2) - 1
    pxf = px + 0.0
    last_now = os_clock()
    bomb_t = gt + 1.2
    state = "play"
}

fn next_wave() {
    wave = wave + 1
    new_wave_state()
    last_now = os_clock()
    state = "play"
    say("Wave " + str(wave))
}

# ------------------------------------------------------------ one step of the game
fn update_input(dt) {
    let now = os_clock()
    for i in range(0, 2) {
        if HELD[i] {
            if KH_OK {
                if i == 0 and not os_key_held("left") { HELD[i] = false }
                if i == 1 and not os_key_held("right") { HELD[i] = false }
            } else if now - STAMP[i] > 0.18 { HELD[i] = false }
        }
    }
    let dx = 0
    if HELD[0] { dx = dx - 1 }
    if HELD[1] { dx = dx + 1 }
    pxf = pxf + dx * 34 * dt
    if pxf < 0 { pxf = 0.0 }
    if pxf > FW - 3 { pxf = FW - 3.0 }
    px = floor(pxf + 0.5)
    if px > FW - 3 { px = FW - 3 }
    let want = fire_want > 0 and now - fire_want < 0.25
    if KH_OK and os_key_held("space") { want = true }
    if want and not bullet_on {
        bullet_on = true
        bx = px + 1
        by = PY - 1.0
        fire_want = 0
        sfx("shoot")
    }
}

fn update(dt) {
    gt = gt + dt
    update_input(dt)
    if bullet_on { move_bullet(dt) }
    # the formation marches
    let n = 0
    while gt >= step_t and n < 3 and state == "play" and nalive > 0 {
        march()
        step_t = step_t + step_delay()
        n = n + 1
    }
    if state != "play" { return nil }
    if step_t < gt - 1 { step_t = gt }
    # bombs
    if gt >= bomb_t and len(bombs) < 3 + min(wave, 3) and nalive > 0 {
        spawn_bomb()
        let gap = 1.1 - wave * 0.08
        if gap < 0.35 { gap = 0.35 }
        bomb_t = gt + gap * (0.4 + os_rand(10) / 10)
    }
    move_bombs(dt)
    if state != "play" { return nil }
    # the mystery ship
    if ufo_on {
        ux = ux + udir * 16 * dt
        if ux < -6 or ux > FW + 1 { ufo_on = false }
    } else if gt >= ufo_t and nalive >= 8 {
        ufo_on = true
        udir = 1
        ux = -5.0
        if os_rand(2) == 0 {
            udir = -1
            ux = FW + 0.0
        }
        ufo_t = gt + 18 + os_rand(14)
        sfx("ufo")
    }
    # explosions fade
    let kb = []
    for e in booms { if e[2] > gt { push(kb, e) } }
    booms = kb
    # cleared the wave?
    if nalive <= 0 {
        state = "wave"
        state_until = os_clock() + 1.8
        bombs = []
        bullet_on = false
        sfx("wave")
    }
}

fn tick() {
    let now = os_clock()
    let dt = now - last_now
    last_now = now
    if dt > 0.1 { dt = 0.1 }
    if state == "play" { update(dt) }
    else if state == "dying" {
        if now >= state_until { after_death() }
    } else if state == "wave" {
        if now >= state_until { next_wave() }
    }
}

# ------------------------------------------------------------ input
fn press_dir(i) {
    if not HELD[i] {
        if i == 0 { pxf = max(0.0, pxf - 1) } else { pxf = min(FW - 3.0, pxf + 1) }
        px = floor(pxf + 0.5)
    }
    HELD[i] = true
    STAMP[i] = os_clock()
}

fn event(ev) {
    if ev["type"] != "key" { return nil }
    let k = lower(ev["key"])
    if state == "menu" {
        if k == "esc" { return "close" }
        if k == "enter" or k == " " { start_game() }
        return nil
    }
    if state == "over" {
        if k == "enter" or k == "r" { start_game() }
        else if k == "esc" or k == "m" { state = "menu" set_run(false) }
        return nil
    }
    if k == "esc" { state = "menu" set_run(false) return nil }
    if state == "paused" {
        if k == "p" {
            state = "play"
            last_now = os_clock()
            set_run(true)
        }
        return nil
    }
    if k == "left" or k == "a" { press_dir(0) }
    else if k == "right" or k == "d" { press_dir(1) }
    else if k == " " or k == "up" or k == "w" or k == "x" { fire_want = os_clock() }
    else if k == "p" { if state == "play" { state = "paused" set_run(false) } }
    else if k == "r" { start_game() }
    return nil
}

# ------------------------------------------------------------ drawing
let BG = "#000010"
let EDGE = "#3a3a5a"

fn draw_invaders(ox, oy) {
    for r in range(0, ROWS) {
        let ty = 0
        if r >= 1 { ty = 1 }
        if r >= 3 { ty = 2 }
        for c in range(0, COLS) {
            if alive[r * COLS + c] {
                win_text(ox + fx + 4 * c, oy + fy + 2 * r, GL[ty][frame], IC[r], BG)
            }
        }
    }
}

fn draw_shields(ox, oy) {
    for r in range(0, 3) {
        let c = 0
        while c < FW {
            if SH[r][c] == 1 {
                let c2 = c
                while c2 < FW and SH[r][c2] == 1 { c2 = c2 + 1 }
                win_text(ox + c, oy + SY + r, str_rep("#", c2 - c), "#33cc33", BG)
                c = c2
            } else { c = c + 1 }
        }
    }
}

fn draw_player(ox, oy, t) {
    if state == "dying" or state == "over" and lives <= 0 {
        win_text(ox + px - 1, oy + PY, "\\*|*/", "#ff5555", BG)
        return nil
    }
    win_text(ox + px, oy + PY, "/A\\", "#ffffff", BG)
}

fn draw_game(t, w, h) {
    let ox = floor((w - FW) / 2)
    let oy = 3
    win_text(ox, 0, "SCORE " + zpad(score, 6), "#ffffff", t["bg"])
    win_text(ox + 22, 0, "HI-SCORE " + zpad(hi, 6), "#ffd24a", t["bg"])
    win_text(ox + 46, 0, "WAVE " + str(wave), t["accent"], t["bg"])
    win_text(ox + FW - 16, 0, "LIVES", t["fg"], t["bg"])
    let ls = ""
    for i in range(0, min(lives - 1, 5)) { ls = ls + "/A\\ " }
    if state == "dying" { ls = "" }
    win_text(ox + FW - 10, 0, ls, "#ffffff", t["bg"])
    win_rect(ox - 1, oy - 1, FW + 2, FH + 2, EDGE)
    win_rect(ox, oy, FW, FH, BG)
    draw_shields(ox, oy)
    if state != "wave" or nalive > 0 { draw_invaders(ox, oy) }
    for b in bombs {
        let g = ":"
        if floor(b[1] * 2) % 2 == 0 { g = ";" }
        win_text(ox + b[0], oy + floor(b[1]), g, "#ffaa33", BG)
    }
    if bullet_on { win_text(ox + bx, oy + floor(by), "|", "#ffffff", BG) }
    if ufo_on { win_text(ox + floor(ux), oy, "<=@=>", "#ff4444", BG) }
    for e in booms {
        let ex = e[0]
        if ex < 0 { ex = 0 }
        win_text(ox + ex, oy + e[1], e[3], "#ffdd55", BG)
    }
    draw_player(ox, oy, t)
    win_text(ox, oy + FH + 1, "Left/Right move   Space fire   P pause   R restart   Esc menu", t["dim"], t["bg"])
    if state == "paused" {
        win_text(ox + 32, oy + 12, "  PAUSED - press P  ", t["selfg"], t["sel"])
    }
    if state == "wave" {
        win_text(ox + 28, oy + 12, "  WAVE CLEARED!  Get ready...  ", t["selfg"], t["sel"])
    }
    if state == "over" {
        win_text(ox + 26, oy + 10, "                          ", t["selfg"], t["err"])
        win_text(ox + 26, oy + 11, "        GAME  OVER        ", t["selfg"], t["err"])
        win_text(ox + 26, oy + 12, "   Score " + zpad(score, 6) + "   Wave " + str(wave) + "   ", t["selfg"], t["err"])
        win_text(ox + 26, oy + 13, "  Enter = again   Esc = menu", t["selfg"], t["err"])
        win_text(ox + 26, oy + 14, "                          ", t["selfg"], t["err"])
        if msg != "" { win_text(ox + 26, oy + 16, msg, t["warn"], BG) }
    }
    if msg != "" and state == "play" and gt < msg_until {
        win_text(ox + floor((FW - len(msg)) / 2), oy + 9, msg, t["warn"], BG)
    }
}

fn draw_menu(t, w, h) {
    let x = floor((w - 44) / 2)
    win_text(x + 6, 2, "S P A C E   I N V A D E R S", t["accent"], t["bg"])
    win_text(x, 5, "/O\\  = 30 points", IC[0], t["bg"])
    win_text(x, 6, "<M>  = 20 points", IC[1], t["bg"])
    win_text(x, 7, "{@}  = 10 points", IC[3], t["bg"])
    win_text(x, 8, "<=@=> = ??? points  (mystery ship)", "#ff4444", t["bg"])
    win_text(x, 11, "Left / Right (A / D)   move the cannon", t["fg"], t["bg"])
    win_text(x, 12, "Space (Up / W / X)     fire - one shot at a time", t["fg"], t["bg"])
    win_text(x, 13, "P pause   R restart   Esc menu / quit", t["fg"], t["bg"])
    win_text(x, 15, "Hide behind the shields. Clear all 55 invaders to", t["dim"], t["bg"])
    win_text(x, 16, "start the next, faster wave. Extra life every 1500.", t["dim"], t["bg"])
    win_text(x, 19, "HI-SCORE  " + zpad(hi, 6), "#ffd24a", t["bg"])
    win_text(x, 21, "  Enter / Space = start game  ", t["selfg"], t["sel"])
}

fn draw() {
    let t = os_theme()
    let sz = win_size()
    let w = sz[0]
    let h = sz[1]
    win_rect(0, 0, w, h, t["bg"])
    if w < FW + 4 or h < FH + 6 {
        win_text(2, 2, "Space Invaders needs a window of at least " + str(FW + 4) + " x " + str(FH + 6) + " - this one is " + str(w) + " x " + str(h) + ".", t["warn"], t["bg"])
        win_text(2, 4, "Maximise the window (or Alt+Enter for full screen). F12 exits.", t["fg"], t["bg"])
        return nil
    }
    if state == "menu" { draw_menu(t, w, h) } else { draw_game(t, w, h) }
}

fn init(args) {
    load_hi()
    KH_OK = os_key_held("left") != nil
    state = "menu"
    set_run(false)
}
