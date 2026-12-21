-- MUTR screen: 128x64, 16 greys. Draws what ui.lua holds; no state of its own.
return function(M)
  local short = {"K", "S", "CH", "OH", "PC", "BS"}

  -- rects of the same grey are queued and filled together: the norns screen
  -- queue is limited, and SEQ alone would otherwise send ~130 fills a frame
  local queue, batching = {}, false
  local function box(x, y, w, h, l)
    if w <= 0 or h <= 0 then return end
    if batching then
      local q = queue[l]; if not q then q = {}; queue[l] = q end
      q[#q + 1] = x; q[#q + 1] = y; q[#q + 1] = w; q[#q + 1] = h
      return
    end
    screen.level(l); screen.rect(x, y, w, h); screen.fill()
  end
  local function batch() batching = true end
  local function flush()
    batching = false
    for l = 0, 15 do          -- dim first, bright on top
      local q = queue[l]
      if q then
        screen.level(l)
        for i = 1, #q, 4 do screen.rect(q[i], q[i + 1], q[i + 2], q[i + 3]) end
        screen.fill()
        queue[l] = nil
      end
    end
  end
  local function frame(x, y, w, h, l)
    screen.level(l); screen.rect(x + 0.5, y + 0.5, w - 1, h - 1); screen.stroke()
  end
  local function dot(x, y, l) box(x, y, 1, 1, l) end
  -- y is the top of the capitals
  local function text(x, y, s, l, align)
    screen.level(l); screen.move(x, y + 5)
    if align == "r" then screen.text_right(s)
    elseif align == "c" then screen.text_center(s)
    else screen.text(s) end
  end
  local function width(s) return math.floor((screen.text_extents(s))) end

  local function header(page, tag, info)
    local w = width(tag) + 4
    box(0, 0, w, 7, 15)
    text(2, 1, tag, 0)
    text(w + 3, 1, page, 5)
    local bpm = tostring(math.floor(params:get("clock_tempo") + 0.5))
    text(128, 1, bpm, 7, "r")
    local x = 128 - width(bpm) - 7
    if M.playing then
      for i = 0, 2 do box(x + i, 1 + i, 1, 5 - 2 * i, 12) end
    else
      box(x, 2, 3, 3, 4)
    end
    local rx = x - 4
    if info then text(rx, 1, info, 10, "r"); rx = rx - width(info) - 5 end
    if M.rec_armed then
      text(rx, 1, "REC ARM", (util.time() * 2) % 2 < 1 and 15 or 4, "r")
    elseif M.recording then
      local t = math.floor(util.time() - M.rec_t0)
      text(rx, 1, string.format("REC %d:%02d", t // 60, t % 60), (util.time() * 2) % 2 < 1 and 15 or 6, "r")
    end
  end

  local function status()
    if M.locking() then return "LOCK" end
    if M.frozen then return "FRZ" end
    local a = params:get("amount")
    return a > 0 and ("MUT " .. a) or nil
  end

  -- ---------- SEQ ----------
  local function draw_seq()
    header("SEQ", M.names[M.sel_t] .. " " .. M.sel_s, status())
    batch()
    for t = 1, M.NT do
      local y = 9 + (t - 1) * 9
      local tr = M.tracks[t]
      local muted = M.p("mute", t) == 2
      local flash = M.flash[t] or 0
      for s = 1, math.min(tr.len, M.NS) do
        local x = 12 + (s - 1) * 7 + math.floor((s - 1) / 4)
        local e = M.effective(t, s)
        local playing = M.shown[t] == s
        local sel = t == M.sel_t and s == M.sel_s
        box(x, y + 7, 6, 1, sel and 15 or ((s - 1) % 4 == 0 and 3 or 1))
        if sel then box(x, y, 1, 2, 15); box(x + 5, y, 1, 2, 15) end
        if e.on then
          local h = ({2, 4, 6})[e.vel]
          local l = playing and 15 or ({5, 9, 12})[e.vel]
          if muted then l = 2 end
          if e.mutated and not e.written then           -- born from mutation: dithered
            for yy = y + 3, y + 6 do
              for xx = x, x + 5 do
                if (xx + yy) % 2 == 0 then dot(xx, yy, l) end
              end
            end
          elseif e.ratchet > 1 then                     -- ratchet: sliced
            local n = e.ratchet
            local w = n == 4 and 1 or (n == 3 and 1 or 2)
            local gap = n == 4 and 2 or (n == 3 and 2 or 3)
            for k = 0, n - 1 do box(x + k * gap, y + 7 - h, math.min(w, 6 - k * gap), h, l) end
          else
            box(x, y + 7 - h, 6, h, l)
          end
          if (e.cond or 1) > 1 then dot(x + 2, y, 15); dot(x + 3, y, 15) end
        else
          if e.written then box(x + 1, y + 5, 4, 1, 3) end      -- removed by mutation
          if playing then box(x + 2, y + 1, 2, 6, 15) end
        end
        if next(M.step(t, s).locks) then dot(x + 5, y + 2, 15) end
      end
    end
    flush()
    for t = 1, M.NT do
      local muted = M.p("mute", t) == 2
      text(0, 11 + (t - 1) * 9, short[t], muted and 2 or ((M.flash[t] or 0) > 0.2 and 15 or (t == M.sel_t and 10 or 4)))
    end
  end

  -- ---------- knobs (SOUND, EQ) ----------
  local function knob(cx, cy, frac, selected)
    local a0, span = math.pi * 0.75, math.pi * 1.5
    local function ring(r, from, to, l)
      screen.level(l)
      screen.move(cx + r * math.cos(from), cy + r * math.sin(from))
      screen.arc(cx, cy, r, from, to)
      screen.stroke()
    end
    local a = a0 + span * M.clamp(frac, 0, 1)
    ring(8, a0, a0 + span, 2)
    if a > a0 + 0.05 then ring(8, a0, a, selected and 15 or 8) end
    screen.level(selected and 15 or 8)
    screen.move(cx, cy)
    screen.line(cx + 5 * math.cos(a), cy + 5 * math.sin(a))
    screen.stroke()
  end

  local function knob_row(page)
    local list, first = M.arc_items()
    for n = 1, 4 do
      local it = list[n]
      if it then
        local value, frac = M.item_value(it)
        local cx = 16 + (n - 1) * 32
        local selected = M.row[M.page] == first + n - 1
        if it.sample then
          text(cx, 46, "K3", selected and 15 or 5, "c")
        else
          knob(cx, 47, frac, selected)
        end
        local label = it.l
        if selected then label = it.sample and "load" or value end
        text(cx, 58, label, selected and 15 or 4, "c")
      end
    end
    -- which bank of four
    local banks = math.ceil(#page.items / 4)
    local bank = math.floor((M.row[M.page] - 1) / 4)
    for b = 0, banks - 1 do box(126, 10 + b * 4, 2, 3, b == bank and 12 or 2) end
  end

  -- a drawing of the hit, built from the knobs (not the audio signal)
  local function wave(t)
    local st = M.step()
    local function v(k) return (M.locking() and st.locks[k]) or M.p(k, t) end
    local decay, snap, color = v("decay") / 100, v("snap") / 100, v("color") / 100
    local fold, tune = v("fold") / 100, v("tune")
    local noisy = ({0.05, 0.6, 1, 1, 0.15, 0})[t]
    local freq = ({3, 7, 26, 26, 6, 4})[t] * 2 ^ (tune / 36)
    local base, amp = 23, 12
    local ys = {}
    screen.level(3)
    for x = 0, 118, 2 do
      local u = x / 118
      local env = math.exp(-u * (9 - decay * 8))
      local ph = 2 * math.pi * (freq * u + snap * 2.5 * (1 - math.exp(-u * 14)))
      local tone = math.sin(ph + color * 2 * math.sin(ph * 1.5))
      local noise = math.sin(x * 91.7 + t * 13) * math.cos(x * 37.3)
      local y = tone * (1 - noisy) + noise * noisy * 1.4
      y = math.max(-1, math.min(1, y * (1 + fold * 3)))
      local py = math.floor(base - y * env * amp + 0.5)
      screen.rect(x + 2, math.min(base, py), 1, math.abs(py - base) + 1)
      ys[#ys + 1] = py
    end
    screen.fill()
    box(2, base, 121, 1, 2)
    screen.level(15)
    screen.move(0.5, base + 0.5)
    for i, py in ipairs(ys) do screen.line(i * 2 + 0.5, py + 0.5) end
    screen.stroke()
  end

  local function draw_sound(page)
    local t = M.sel_t
    local st = M.step()
    local eng = (M.locking() and st.locks.engine) or M.p("engine", t)
    header("SOUND " .. M.engine_names[eng], M.names[t], status())
    wave(t)
    if eng == 3 then
      local path = params:get("sample_" .. t)
      local name = path and path:match("([^/]+)$")
      text(2, 10, name or "no sample", 10)
    end
    knob_row(page)
  end

  local function draw_eq(page)
    local t = M.sel_t
    header("EQ", M.names[t], status())
    local g = {M.p("low", t), M.p("lomid", t), M.p("himid", t), M.p("high", t)}
    local f = {M.p("lowx", t), M.p("lomidx", t), M.p("himidx", t), M.p("highx", t)}
    local mid = 23
    box(2, mid, 121, 1, 2)
    local ys = {}
    screen.level(3)
    for x = 0, 120, 2 do
      local u = x / 120 * 100
      local y = 0
      for i = 1, 4 do
        local w = (i == 1 or i == 4) and 14 or 9
        local k = math.exp(-((u - f[i]) / w) ^ 2)
        if (i == 1 and u < f[i]) or (i == 4 and u > f[i]) then k = 1 end   -- shelves
        y = y + g[i] / 100 * k
      end
      local py = math.floor(mid - M.clamp(y, -1, 1) * 12 + 0.5)
      screen.rect(x + 2, math.min(mid, py), 2, math.abs(py - mid) + 1)
      ys[#ys + 1] = py
    end
    screen.fill()
    screen.level(15)
    screen.move(2.5, ys[1] + 0.5)
    for i, py in ipairs(ys) do screen.line(i * 2 + 0.5, py + 0.5) end
    screen.stroke()
    for i = 1, 4 do box(2 + math.floor(f[i] * 1.2), 36, 1, 2, 8) end
    knob_row(page)
  end

  -- ---------- MIX ----------
  local function draw_mix(page)
    local it = page.items[M.row[M.page]]
    local value = M.item_value(it)
    header("MIX  " .. it.l .. " " .. value, M.names[M.sel_t])
    local which = it.key or it.track_param
    for t = 1, M.NT do
      local x = 3 + (t - 1) * 21
      local sel = t == M.sel_t
      local muted = M.p("mute", t) == 2
      local function lit(key, l) return (sel and which == key) and 15 or l end
      local h = math.floor(34 * M.p("level", t) / 100 + 0.5)
      frame(x, 10, 7, 36, lit("level", 2))
      box(x + 1, 45 - h, 5, h, muted and 2 or (sel and 7 or 4))
      local m = math.floor(h * math.min(1, M.flash[t] or 0))
      box(x + 2, 45 - m, 3, m, muted and 4 or 15)
      box(x, 44 - h, 7, 1, lit("level", 10))
      for k, key in ipairs({"dly", "rvb"}) do
        local sx = x + 6 + k * 3
        local sh = math.floor(36 * M.p(key, t) / 100 + 0.5)
        box(sx, 10, 2, 36, 1)
        box(sx, 46 - sh, 2, sh, lit(key, 7))
      end
      box(x, 49, 15, 1, 2)
      box(x + 6 + math.floor(M.p("pan", t) / 100 * 6 + 0.5), 48, 3, 3, lit("pan", 9))
      if which == "duck" then
        local dk = math.floor(15 * M.p("duck", t) / 100 + 0.5)
        box(x, 52, dk, 2, lit("duck", 6))
      end
      if sel then box(x, 55, 15, 9, 15) end
      text(x + 8, 57, muted and "--" or short[t], sel and 0 or 5, "c")
    end
  end

  -- ---------- MUTATE ----------
  local function draw_mutate(page)
    header("MUTATE", "ALL", status())
    local amount = params:get("amount") / 100
    local changes = M.mutation_amount()
    local cx, cy = 26, 31
    local phase = (M.playing and not M.frozen) and util.time() * (0.3 + amount * 2) or 1
    local function radius(a)
      return 15 + amount * (3.5 * math.sin(3 * a + phase) + 2.5 * math.sin(7 * a - phase * 1.7))
        + changes * 3 * math.sin(5 * a + 2)
    end
    screen.level(M.frozen and 6 or 12)
    for i = 0, 40 do
      local a = i / 40 * 2 * math.pi
      local r = radius(a)
      local x, y = cx + r * math.cos(a) + 0.5, cy + r * math.sin(a) + 0.5
      if i == 0 then screen.move(x, y) else screen.line(x, y) end
    end
    screen.stroke()
    box(cx - 5, cy - 3, 8, 7, 3); box(cx - 4, cy - 4, 6, 9, 3); box(cx - 3, cy - 2, 3, 3, 15)
    -- one grain for every changed step
    local n = 0
    for t = 1, M.NT do
      for s in pairs(M.layer[t]) do
        n = n + 1
        local a, r = s * 2.4 + t, 4 + (s * 7 + t * 3) % 9
        dot(cx + math.floor(r * math.cos(a)), cy + math.floor(r * math.sin(a)), 8 + n % 7)
      end
    end
    local row = M.row[M.page]
    for i = 3, 11 do       -- the gestures
      local it = page.items[i]
      local k = i - 3
      local x, y = 52 + math.floor(k / 5) * 38, 10 + (k % 5) * 8
      local on = params:get(it.id) == 2
      if on then box(x, y + 1, 3, 3, 15) else frame(x, y + 1, 3, 3, 5) end
      if row == i then box(x + 4, y + 6, 30, 1, 15) end
      text(x + 5, y, it.l, row == i and 15 or (on and 9 or 3))
    end
    -- amount bar, or the value of the selected setting
    local it = page.items[row]
    if row == 1 or (row >= 3 and row <= 11) then
      text(0, 57, "AMT " .. params:get("amount"), row == 1 and 15 or 6)
    else
      text(0, 57, it.l .. " " .. M.item_value(it), 15)
    end
    for i = 0, 9 do box(62 + i * 6 + 6, 58, 5, 4, (i < amount * 10) and 13 or 2) end
  end

  -- ---------- GEN ----------
  local function draw_gen(page)
    local target = params:get("gen_target") == 2 and M.names[M.sel_t] or "ALL"
    header("GEN", target, params:string("kit") ~= "-" and params:string("kit") or nil)
    local row = M.row[M.page]
    screen.font_size(16)
    screen.level(row == 2 and 15 or 10)
    screen.move(0, 22)
    screen.text(params:string("gen_style"))
    screen.font_size(8)
    batch()
    local labels = {}
    for i, d in ipairs({ {"DENSITY", "gen_density", 3}, {"COMPLEX", "gen_complex", 4} }) do
      local y = 26 + (i - 1) * 8
      local on = row == d[3]
      labels[#labels + 1] = { y, d[1], on and 15 or 5 }
      local v = params:get(d[2]) / 100
      for k = 0, 17 do box(36 + k * 5, y, 4, 5, (k < v * 18 - 0.01) and (on and 15 or 8) or 2) end
    end
    for t = 1, M.NT do             -- the pattern as it is now
      for s = 1, math.min(M.tracks[t].len, M.NS) do
        local e = M.effective(t, s)
        local x = (s - 1) * 4 + math.floor((s - 1) / 4) * 2
        box(x, 46 + (t - 1) * 3, 3, 2, e.on and ({5, 9, 15})[e.vel] or 1)
      end
    end
    flush()
    for _, l in ipairs(labels) do text(0, l[1], l[2], l[3]) end
    local it = page.items[row]
    local label, value = it.l, ""
    if row == 1 then label, value = "K3", "RANDOM"
    elseif it.action then label, value = "K3", "UNDO"
    else value = M.item_value(it) end
    local action = it.action ~= nil
    if action then box(76, 45, 52, 19, 15) else frame(76, 45, 52, 19, 5) end
    text(102, 48, label, action and 0 or 6, "c")
    text(102, 56, value, action and 0 or 15, "c")
  end

  -- ---------- PERF ----------
  local function draw_perf(page)
    header("PERF", "ALL", status())
    local row = M.row[M.page]
    local function tile(i, x, y, w, h, label, active)
      if active then box(x, y, w, h, row == i and 15 or 9)
      else frame(x, y, w, h, row == i and 15 or 3) end
      if row == i then frame(x + 1, y + 1, w - 2, h - 2, active and 0 or 15) end
      text(x + math.floor(w / 2), y + math.floor((h - 5) / 2), label, active and 0 or (row == i and 15 or 7), "c")
    end
    tile(1, 0, 10, 41, 14, "FILL", M.fill)
    tile(2, 43, 10, 41, 14, "HOME", false)
    tile(3, 86, 10, 42, 14, "FREEZE", M.frozen)
    tile(4, 0, 26, 63, 12, "KEEP", false)
    tile(5, 65, 26, 63, 12, "MUTATE", false)
    for i = 1, 4 do tile(5 + i, (i - 1) * 32, 40, 30, 14, "S" .. i, M.scenes[i] ~= nil) end
    local amount = params:get("amount") / 100
    text(0, 58, "AMT", 5)
    for i = 0, 19 do box(17 + i * 5, 58, 4, 5, (i < amount * 20 - 0.01) and 11 or 2) end
    text(128, 58, tostring(params:get("amount")), 10, "r")
  end

  -- ---------- STRAIN ----------
  local function draw_strain()
    header("STRAIN", "ALL")
    local row = M.row[M.page]
    local current = params:get("kit") - 1
    for i, name in ipairs(M.strain_names) do
      local x = ((i - 1) % 3) * 43
      local y = 9 + math.floor((i - 1) / 3) * 15
      if i == current then box(x, y, 42, 13, 9) else frame(x, y, 42, 13, row == i and 15 or 3) end
      if row == i then frame(x + 1, y + 1, 40, 11, i == current and 0 or 15) end
      text(x + 21, y + 4, name, i == current and 0 or (row == i and 15 or 7), "c")
    end
    text(64, 57, M.strain_notes[row], 6, "c")
  end

  -- ---------- EUCLID ----------
  local function draw_euclid(page)
    local t = M.sel_t
    local eu = M.euclid.ensure(M.tracks[t].euclid)
    M.tracks[t].euclid = eu
    header("EUCLID " .. M.euclid.mode_names[eu.mode], M.names[t], eu.enabled and "ON" or "OFF")
    local len = M.tracks[t].len
    local cx, cy = 28, 36
    for s = 1, len do
      local a = -math.pi / 2 + (s - 1) / len * 2 * math.pi
      local x, y = math.floor(cx + 23 * math.cos(a) + 0.5), math.floor(cy + 23 * math.sin(a) + 0.5)
      local e = M.effective(t, s)
      local hit = M.euclid.base_hit(s, eu)
      if e.on then box(x - 1, y - 1, 3, 3, 15) else dot(x, y, 4) end
      if hit then
        local ix, iy = math.floor(cx + 16 * math.cos(a) + 0.5), math.floor(cy + 16 * math.sin(a) + 0.5)
        box(ix - 1, iy - 1, 2, 2, eu.enabled and 11 or 4)
      end
      if M.shown[t] == s then
        screen.level(15); screen.move(cx + 0.5, cy + 0.5); screen.line(x + 0.5, y + 0.5); screen.stroke()
      end
    end
    local row = M.row[M.page]
    local first = M.clamp(row - 2, 1, #page.items - 5)
    for i = first, first + 5 do
      local it = page.items[i]
      local y = 10 + (i - first) * 9
      text(62, y, it.l, row == i and 15 or 4)
      text(128, y, (M.item_value(it)), row == i and 15 or 7, "r")
    end
  end

  -- ---------- lists ----------
  local function step_strip()
    local t = M.sel_t
    for s = 1, math.min(M.tracks[t].len, M.NS) do
      local x = (s - 1) * 8
      local e = M.effective(t, s)
      local h = e.on and ({2, 4, 6})[e.vel] or 0
      box(x, 15 - h, 6, h, M.shown[t] == s and 15 or 8)
      box(x, 16, 6, 1, s == M.sel_s and 15 or 2)
    end
  end

  local function draw_list(page)
    local is_step = page.name == "STEP" or page.name == "BASS"
    header(page.name, M.names[M.sel_t] .. (is_step and (" " .. M.sel_s) or ""), status())
    local top = 11
    local rows = 6
    if is_step then step_strip(); top, rows = 20, 5 end
    local sel = M.row[M.page]
    local first = M.clamp(sel - 2, 1, math.max(1, #page.items - rows + 1))
    local _, bank = M.arc_items()
    for i = first, math.min(#page.items, first + rows - 1) do
      local it = page.items[i]
      local y = top + (i - first) * 9
      local value, frac = M.item_value(it)
      if i >= bank and i < bank + 4 then box(0, y - 1, 1, 7, 6) end     -- held by the arc
      if i == sel then box(2, y - 1, 126, 7, 3) end
      text(4, y, it.l, i == sel and 15 or 5)
      text(126, y, value, i == sel and 15 or 8, "r")
      if not it.sample and not it.note then
        local x = 70
        local room = 126 - width(value) - 3 - x
        if room > 10 then
          local w = math.min(room, 28)
          box(x, y + 2, w, 1, 2)
          box(x, y + 1, math.floor(w * M.clamp(frac, 0, 1) + 0.5), 3, i == sel and 12 or 4)
        end
      end
    end
  end

  local drawers = { SEQ = draw_seq, SOUND = draw_sound, EQ = draw_eq, MIX = draw_mix,
    MUTATE = draw_mutate, GEN = draw_gen, PERF = draw_perf, EUCLID = draw_euclid,
    STRAIN = draw_strain }

  function M.redraw()
    screen.clear()
    screen.aa(0)
    screen.line_width(1)
    screen.font_face(1)
    screen.font_size(8)
    local page = M.pages[M.page]
    ;(drawers[page.name] or draw_list)(page)
    if M.msg_until > util.time() then
      box(8, 24, 112, 17, 0)
      frame(8, 24, 112, 17, 15)
      text(64, 30, M.msg_text, 15, "c")
    end
    screen.update()
    for t = 1, M.NT do M.flash[t] = (M.flash[t] or 0) * 0.6 end
  end
end
