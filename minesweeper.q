# name: Minesweeper
# icon: M
# group: GAMES
# version: 1.0
# size: 96x28
# desc: Minesweeper - 3 sizes, first click is always safe, flags, chording, best times, mouse or keyboard

# Install:  install C:\path\to\minesweeper.q      then start it by typing   minesweeper
#
# Mouse: click = open a square.   Click a number = open its neighbours (when enough flags are placed).
#        The FLAG button (or M) switches the mouse to flag mode: then a click plants / removes a flag.
# Keys:  arrows move, Space / Enter open (or chord), F flag, M flag mode, N new game, 1 2 3 = Beginner /
#        Intermediate / Expert, Esc closes.

let LV_NAME = ["Beginner", "Intermediate", "Expert"]
let LV_W = [9, 16, 30]
let LV_H = [9, 16, 16]
let LV_M = [10, 40, 99]

let level = 0
let W = 9
let H = 9
let M = 10
let mine = []
let cnt = []
let st = []            # 0 = hidden, 1 = open, 2 = flag
let state = "ready"    # ready (no click yet), play, won, lost
let opened = 0
let flags = 0
let t0 = 0
let elapsed = 0
let cur = 0
let boom = -1
let flagmode = false
let best = [0, 0, 0]   # best times in seconds (0 = none)
let newbest = false
let btns = []
let SAVE = ""

# ------------------------------------------------------------ colours (fixed, like the classic game)
let C_HID = "#8f969d"
let C_OPEN = "#e6e6e6"
let C_CUR = "#ffd24a"
let C_NUM = ["#000000", "#0000ff", "#007b00", "#ff0000", "#00007b", "#7b0000", "#007b7b", "#000000", "#707070"]

# ------------------------------------------------------------ sound (silent when muted)
fn sfx(n) {
    if n == "open" { snd_tone([[700, 18, 50, "triangle"]]) }
    else if n == "flag" { snd_tone([[500, 30, 60, "square"], [650, 30, 60, "square"]]) }
    else if n == "bad" { snd_tone([[200, 60, 70, "square"]]) }
    else if n == "boom" { snd_tone([[330, 70, 90, "square"], [262, 70, 90, "square"], [196, 70, 90, "square"], [147, 70, 90, "square"], [110, 70, 90, "square"], [82, 300, 90, "square"]]) }
    else if n == "win" { snd_tone([[523, 100, 90, "triangle"], [659, 100, 90, "triangle"], [784, 100, 90, "triangle"], [1047, 100, 90, "triangle"], [784, 80, 90, "triangle"], [1047, 400, 90, "triangle"]]) }
}

# ------------------------------------------------------------ helpers
fn set_run(on) {
    if on { os_busy(true) } else { os_busy(false) }
}

fn zpad(n, w) {
    let s = str(n)
    while len(s) < w { s = "0" + s }
    return s
}

fn idx(c, r) { return r * W + c }

# the (up to 8) neighbours of a square as a list of indexes
fn nbrs(i) {
    let c = i % W
    let r = floor(i / W)
    let out = []
    for dr in range(-1, 2) {
        for dc in range(-1, 2) {
            if dr != 0 or dc != 0 {
                let nc = c + dc
                let nr = r + dr
                if nc >= 0 and nc < W and nr >= 0 and nr < H { push(out, nr * W + nc) }
            }
        }
    }
    return out
}

# ------------------------------------------------------------ best times
fn load_best() {
    SAVE = "/home/" + os_user() + "/minesweeper.sav"
    let r = os_try(fs_read, [SAVE])
    if r["ok"] {
        let parts = split(str_trim(r["value"]), " ")
        if len(parts) >= 3 {
            for i in range(0, 3) {
                let v = os_try(num, [parts[i]])
                if v["ok"] { best[i] = v["value"] }
            }
        }
    }
}

fn save_best() {
    os_try(fs_write, [SAVE, str(best[0]) + " " + str(best[1]) + " " + str(best[2]) + "\n"])
}

# ------------------------------------------------------------ game setup
fn new_game() {
    W = LV_W[level]
    H = LV_H[level]
    M = LV_M[level]
    mine = []
    cnt = []
    st = []
    for i in range(0, W * H) {
        push(mine, 0)
        push(cnt, 0)
        push(st, 0)
    }
    state = "ready"
    opened = 0
    flags = 0
    elapsed = 0
    boom = -1
    newbest = false
    cur = idx(floor(W / 2), floor(H / 2))
    set_run(false)
}

# mines are laid out AFTER the first click so that click (and its neighbours) are always safe
fn place_mines(first) {
    let safe = [first] + nbrs(first)
    let cand = []
    for i in range(0, W * H) {
        let skip = false
        for s in safe { if s == i { skip = true } }
        if not skip { push(cand, i) }
    }
    if len(cand) < M {
        cand = []
        for i in range(0, W * H) { if i != first { push(cand, i) } }
    }
    for k in range(0, M) {
        let j = k + os_rand(len(cand) - k)
        let tmp = cand[k]
        cand[k] = cand[j]
        cand[j] = tmp
        mine[cand[k]] = 1
    }
    for i in range(0, W * H) {
        let n = 0
        for q in nbrs(i) { n = n + mine[q] }
        cnt[i] = n
    }
}

fn lose(i) {
    state = "lost"
    boom = i
    set_run(false)
    elapsed = min(999, floor(os_clock() - t0))
    sfx("boom")
}

fn win() {
    state = "won"
    set_run(false)
    elapsed = min(999, floor(os_clock() - t0))
    for i in range(0, W * H) {
        if mine[i] == 1 { st[i] = 2 }
    }
    flags = M
    if best[level] == 0 or elapsed < best[level] {
        best[level] = max(1, elapsed)
        newbest = true
        save_best()
    }
    sfx("win")
}

# open one square; zero squares spread (flood fill with a stack, no recursion)
fn open_at(i) {
    if st[i] != 0 { return nil }
    if state == "ready" {
        place_mines(i)
        state = "play"
        t0 = os_clock()
        set_run(true)
    }
    if mine[i] == 1 {
        st[i] = 1
        lose(i)
        return nil
    }
    let stack = [i]
    while len(stack) > 0 {
        let a = pop(stack)
        if st[a] == 0 {
            st[a] = 1
            opened = opened + 1
            if cnt[a] == 0 {
                for q in nbrs(a) { if st[q] == 0 { push(stack, q) } }
            }
        }
    }
    if opened >= W * H - M { win() } else { sfx("open") }
}

fn toggle_flag(i) {
    if state != "play" and state != "ready" { return nil }
    if st[i] == 1 { return nil }
    if st[i] == 2 {
        st[i] = 0
        flags = flags - 1
    } else {
        st[i] = 2
        flags = flags + 1
    }
    sfx("flag")
}

# click / Space on an opened number: open the neighbours when the flags around it match the number
fn chord(i) {
    if st[i] != 1 or cnt[i] == 0 { return nil }
    let f = 0
    for q in nbrs(i) { if st[q] == 2 { f = f + 1 } }
    if f != cnt[i] {
        sfx("bad")
        return nil
    }
    for q in nbrs(i) {
        if st[q] == 0 and state == "play" { open_at(q) }
    }
}

fn act(i) {
    if state == "won" or state == "lost" { return nil }
    if st[i] == 1 { chord(i) }
    else if st[i] == 0 { open_at(i) }
}

# ------------------------------------------------------------ geometry
fn cell_w(w) {
    if w >= W * 3 + 4 { return 3 }
    return 2
}

fn board_x(w) {
    return floor((w - W * cell_w(w)) / 2)
}

fn board_y() { return 5 }

fn set_level(n) {
    level = n
    new_game()
}

# ------------------------------------------------------------ input
fn on_click(x, y) {
    let sz = win_size()
    let w = sz[0]
    for b in btns {
        if y == 2 and x >= b[0] and x < b[1] {
            if b[2] == "new" { new_game() }
            else if b[2] == "flag" { flagmode = not flagmode }
            else if b[2] == "l0" { set_level(0) }
            else if b[2] == "l1" { set_level(1) }
            else if b[2] == "l2" { set_level(2) }
            return nil
        }
    }
    let cw = cell_w(w)
    let c = floor((x - board_x(w)) / cw)
    let r = y - board_y()
    if x < board_x(w) or c < 0 or c >= W or r < 0 or r >= H { return nil }
    let i = idx(c, r)
    cur = i
    if flagmode { toggle_flag(i) } else if st[i] == 2 { toggle_flag(i) } else { act(i) }
}

fn move_cur(dc, dr) {
    let c = cur % W + dc
    let r = floor(cur / W) + dr
    if c < 0 { c = 0 }
    if c >= W { c = W - 1 }
    if r < 0 { r = 0 }
    if r >= H { r = H - 1 }
    cur = idx(c, r)
}

fn event(ev) {
    if ev["type"] == "click" { return on_click(ev["x"], ev["y"]) }
    if ev["type"] != "key" { return nil }
    let k = lower(ev["key"])
    if k == "esc" { return "close" }
    if k == "left" { move_cur(-1, 0) }
    else if k == "right" { move_cur(1, 0) }
    else if k == "up" { move_cur(0, -1) }
    else if k == "down" { move_cur(0, 1) }
    else if k == "space" or k == "enter" or k == " " { act(cur) }
    else if k == "f" { toggle_flag(cur) }
    else if k == "m" { flagmode = not flagmode }
    else if k == "n" { new_game() }
    else if k == "1" { set_level(0) }
    else if k == "2" { set_level(1) }
    else if k == "3" { set_level(2) }
}

fn tick() {
    if state == "play" { elapsed = min(999, floor(os_clock() - t0)) }
}

# ------------------------------------------------------------ drawing
fn button(x, y, label, name, on, t) {
    let bg = t["panel"]
    let fg = t["fg"]
    if on {
        bg = t["accent"]
        fg = t["bg"]
    }
    win_text(x, y, label, fg, bg)
    push(btns, [x, x + len(label), name])
    return x + len(label) + 1
}

fn draw_cell(i, x, y, cw) {
    let ch = " "
    let fg = "#000000"
    let bg = C_HID
    let s = st[i]
    if state == "lost" and mine[i] == 1 and s != 2 {
        ch = "*"
        bg = C_OPEN
        if i == boom { bg = "#ff4040" }
    } else if state == "lost" and s == 2 and mine[i] == 0 {
        ch = "X"
        fg = "#ff0000"
        bg = C_OPEN
    } else if s == 2 {
        ch = "F"
        fg = "#d00000"
    } else if s == 1 {
        bg = C_OPEN
        if cnt[i] > 0 {
            ch = str(cnt[i])
            fg = C_NUM[cnt[i]]
        }
    }
    if i == cur and state != "won" and state != "lost" { bg = C_CUR }
    let text = ch + " "
    if cw == 3 { text = " " + ch + " " }
    win_text(x, y, text, fg, bg)
}

fn draw() {
    let t = os_theme()
    let sz = win_size()
    let w = sz[0]
    let h = sz[1]
    win_rect(0, 0, w, h, t["bg"])
    btns = []
    if w < W * 2 + 4 or h < H + 8 {
        win_text(2, 2, "Minesweeper needs a bigger window - this one is " + str(w) + " x " + str(h) + ".", t["warn"], t["bg"])
        win_text(2, 4, "Maximise it (Alt+Enter) or press 1 for the Beginner size. F12 exits.", t["fg"], t["bg"])
        return nil
    }
    win_text(2, 0, "M I N E S W E E P E R", t["accent"], t["bg"])
    let x = 2
    x = button(x, 2, " Beginner ", "l0", level == 0, t)
    x = button(x, 2, " Intermediate ", "l1", level == 1, t)
    x = button(x, 2, " Expert ", "l2", level == 2, t)
    x = button(x, 2, " New (N) ", "new", false, t)
    let fl = " Flag mode: off (M) "
    if flagmode { fl = " FLAG MODE: on (M) " }
    x = button(x, 2, fl, "flag", flagmode, t)
    let left = M - flags
    let face = ":)"
    if state == "lost" { face = "X(" }
    if state == "won" { face = "B)" }
    win_text(2, 3, "Mines " + zpad(max(0, left), 3) + "   " + face + "   Time " + zpad(elapsed, 3), t["fg"], t["bg"])
    let bs = "Best: "
    if best[level] > 0 { bs = bs + str(best[level]) + " s" } else { bs = bs + "-" }
    win_text(w - len(bs) - 2, 3, bs, t["dim"], t["bg"])
    let cw = cell_w(w)
    let bx = board_x(w)
    let by = board_y()
    for r in range(0, H) {
        for c in range(0, W) { draw_cell(r * W + c, bx + c * cw, by + r, cw) }
    }
    let msg = ""
    let col = t["dim"]
    if state == "ready" { msg = "Click any square to start - your first click is always safe." }
    else if state == "play" { msg = "Click = open   click a number = open around it   F / flag mode = flag" }
    else if state == "won" {
        msg = "You cleared the field in " + str(elapsed) + " s!   N = new game"
        if newbest { msg = msg + "   NEW BEST TIME!" }
        col = t["ok"]
    } else {
        msg = "BOOM!  You hit a mine.   N = new game"
        col = t["err"]
    }
    win_text(2, by + H + 1, msg, col, t["bg"])
    win_text(2, by + H + 2, "Arrows move   Space open/chord   F flag   M flag mode   1 2 3 size   Esc quit", t["dim"], t["bg"])
}

fn init(args) {
    load_best()
    new_game()
}
