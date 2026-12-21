-- MUTR grid and arc
--  rows 1-6 : the six tracks. tap = step on/off. hold = copy (tap targets) or P-lock (row 7 -/+ or encoder)
--  row 7    : control strip of the current page (see below). On SEQ and PERF, and while key 16
--             is held on any other page, it is the LIVE strip:
--             1-4 scenes | 5 HOME | 6 FREEZE | 7 KEEP | 8 FILL (hold) | 9 RANDOM | 10 UNDO | 11-16 AMOUNT
--  row 8    : 1-8 pages (1 cycles SEQ/GEN/PERF, 2 cycles SOUND/STRAIN) | 9 FX/MASTER | 10 OUT/CLOCK
--             11 ACCENT | 12 RATCHET | 13 LENGTH (hold + step) | 14 P-LOCK | 15 MUTE (hold: row 7 keys 1-6 mute the tracks) | 16 PLAY
--             14 + 15 together: PRESET BROWSER (rows 1-7 = PSET slots 1-112; tap loads at the next bar, hold saves)
return function(M)
  local g, a
  local mods = {}          -- held modifier keys on row 8
  local scene_hold = {}
  local rnd = nil          -- RANDOM key held
  local down = {}          -- row 7: what to do when each key comes back up
  local peek = false       -- key 16 held: show the LIVE strip
  local anchor_key = nil   -- MUTATE strip: anchor key held
  local pages = {"SEQ", "SOUND", "MIX", "EQ", "STEP", "BASS", "MUTATE", "EUCLID"}

  local function release_step(t, s)
    local h = M.held
    if h and h.t == t and h.s == s then
      M.held = nil
      if not h.used and not h.armed then M.toggle_step(t, s) end
    end
  end

  local function press_step(t, s)
    M.sel_t = t
    if rnd then rnd.used = true; M.generate(t); return end
    if anchor_key then
      anchor_key.used = true
      M.tracks[t].anchor = not M.tracks[t].anchor
      M.msg(M.names[t] .. (M.tracks[t].anchor and " anchored" or " free"))
      return
    end
    if mods[15] then
      params:set("mute_" .. t, M.p("mute", t) == 2 and 1 or 2)
      M.msg((M.p("mute", t) == 2 and "mute " or "unmute ") .. M.names[t])
      return
    end
    local held = M.held
    if held and held.armed then
      M.paste_step(held.data, t, s)
      held.used = true
      return
    end
    M.sel_s = s
    if mods[14] then mods[14].used = true; M.clear_locks(t, s); return end
    if M.plock and not (mods[11] or mods[12] or mods[13]) then return end   -- P-LOCK mode: select only
    if mods[13] then M.tracks[t].len = s; M.msg(M.names[t] .. " length " .. s); return end
    local st = M.step(t, s)
    if mods[11] then
      local e = M.effective(t, s)
      M.unmutate(t, s)
      st.vel = e.on and M.wrap(e.vel + 1, 1, 3) or 3
      st.on = true
      return
    end
    if mods[12] then
      local e = M.effective(t, s)
      M.unmutate(t, s)
      st.ratchet = e.on and M.wrap(e.ratchet + 1, 1, 4) or 2
      st.on = true
      return
    end
    local h = { t = t, s = s }
    M.held = h
    clock.run(function()
      clock.sleep(0.4)
      if M.held == h and not h.used then
        h.armed = true
        h.data = M.copy(M.step(t, s))
        M.msg("hold: tap to copy, turn to lock")
      end
    end)
  end

  -- ---------- preset browser (press row-8 keys 14 + 15 together) ----------
  local presets = {}         -- [slot] = true when a PSET file exists
  local pkeys = {}           -- slot -> { t = press time, done = saved }
  M.browser = false
  M.cur_preset = nil
  M.pending_preset = nil

  -- PSET files live in norns.state.data (dust/data/<script shortname>/, e.g. mutr-01.pset)
  local function pset_dirs()
    local d = {}
    if norns and norns.state and type(norns.state.data) == "string" then d[#d + 1] = norns.state.data end
    d[#d + 1] = _path.data .. "mutr/"
    d[#d + 1] = _path.data .. "MUTR/"
    return d
  end

  local function scan_presets()
    presets = {}
    for _, dir in ipairs(pset_dirs()) do
      local ok, list = pcall(util.scandir, dir)
      if ok and type(list) == "table" then
        for _, f in ipairs(list) do
          local n = f:match("%-(%d+)%.pset$")
          if n then presets[tonumber(n)] = true end
        end
      end
    end
  end

  -- called by the sequencer on the first step of a bar, or at once when stopped
  function M.apply_preset()
    local n = M.pending_preset
    M.pending_preset = nil
    if not n or not presets[n] then return end
    local ok, err = pcall(function() params:read(n) end)
    if ok then
      M.cur_preset = n
      M.msg("preset " .. n .. " loaded")
    else
      print("MUTR preset error: " .. tostring(err))
      M.msg("preset error, see maiden")
    end
    M.dirty = true
  end

  local function request_preset(n)
    M.pending_preset = n
    if M.playing then M.msg("preset " .. n .. " queued") else M.apply_preset() end
  end

  local function save_preset(n)
    local ok, err = pcall(function() params:write(n, "MUTR " .. n) end)
    if ok then
      presets[n] = true
      M.cur_preset = n
      M.msg("preset " .. n .. " saved")
    else
      print("MUTR preset error: " .. tostring(err))
      M.msg("save error, see maiden")
    end
  end

  local function browser_toggle()
    M.browser = not M.browser
    pkeys = {}
    if M.browser then scan_presets(); M.msg("presets: tap load, hold save") end
  end

  local function browser_key(x, y, z)
    local slot = (y - 1) * 16 + x
    if z == 1 then
      local k = { t = util.time(), done = false }
      pkeys[slot] = k
      clock.run(function()
        clock.sleep(1.5)
        if pkeys[slot] == k and not k.done then
          k.done = true
          save_preset(slot)
          M.dirty = true
        end
      end)
    else
      local k = pkeys[slot]
      pkeys[slot] = nil
      if k and not k.done and util.time() - k.t < 0.8 then
        if presets[slot] then request_preset(slot) else M.msg("slot " .. slot .. " empty: hold to save") end
      end
    end
  end

  -- ---------- row 7 ----------
  local function strip()
    if mods[15] then return "mute" end
    local name = M.pages[M.page].name
    if peek or name == "SEQ" or name == "PERF" then return "live" end
    if name == "GEN" or name == "STRAIN" or name == "MUTATE" or name == "EUCLID" then return name end
    return "edit"
  end
  M.strip = strip

  -- repeats fn while the key stays down; returns the release function
  local function repeating(fn)
    local held = true
    fn()
    clock.run(function()
      clock.sleep(0.35)
      while held do fn(); M.dirty = true; clock.sleep(0.08) end
    end)
    return function() held = false end
  end

  -- tap does one thing, holding does another
  local function tap_or_hold(tap, hold)
    local state = {}
    clock.run(function()
      clock.sleep(0.5)
      if not state.done then state.done = true; hold(); M.dirty = true end
    end)
    return function()
      if not state.done then state.done = true; tap() end
    end
  end

  local function live(x)
    if x <= 4 then
      local h = {}
      scene_hold[x] = h
      clock.run(function()
        clock.sleep(0.6)
        if scene_hold[x] == h then h.saved = true; M.scene_save(x) end
      end)
      return function()
        local current = scene_hold[x]
        scene_hold[x] = nil
        if current and not current.saved then M.scene_recall(x) end
      end
    elseif x == 5 then M.home()
    elseif x == 6 then M.freeze()
    elseif x == 7 then M.keep()
    elseif x == 8 then
      M.fill = true
      return function() M.fill = false end
    elseif x == 9 then
      -- tap: random kit. hold + tap a track row: random that track only
      local mine = { used = false }
      rnd = mine
      return function()
        if not mine.used then M.generate(params:get("gen_target") == 2 and M.sel_t or nil) end
        rnd = nil
      end
    elseif x == 10 then M.undo()
    else params:set("amount", (x - 11) * 20)
    end
  end

  local function select_track(t)
    M.sel_t = t
    M.msg(M.names[t])
  end

  local function current_item()
    local page = M.pages[M.page]
    return page.items[M.row[M.page]]
  end

  local function show_row()
    local it = current_item()
    local value = M.item_value(it)
    M.msg(it.l .. "  " .. value)
  end

  local function move_row(d)
    local page = M.pages[M.page]
    M.row[M.page] = M.clamp(M.row[M.page] + d, 1, #page.items)
    show_row()
  end

  -- SOUND, MIX, EQ, STEP, BASS, FX, MASTER, OUT, CLOCK
  local function edit(x)
    if x <= M.NT then select_track(x)
    elseif x == 7 then return repeating(function() move_row(-1) end)
    elseif x == 8 then return repeating(function() move_row(1) end)
    elseif x == 9 then
      -- next group of four lines (the group the arc holds)
      M.next_bank()
    elseif x >= 10 and x <= 13 then
      local d = ({[10] = -5, [11] = -1, [12] = 1, [13] = 5})[x]
      return repeating(function()
        local it = current_item()
        if it.sample and math.abs(d) == 5 then M.sample_folder(d > 0 and 1 or -1)
        else M.item_edit(it, d); if not it.sample then show_row() end end
      end)
    elseif x == 14 then
      -- the K3 action of the line
      local it = current_item()
      if it.sample then M.sample_step(1)
      elseif M.pages[M.page].name == "STEP" or M.pages[M.page].name == "BASS" then M.toggle_step(M.sel_t, M.sel_s) end
    end
  end

  local function gen(x)
    if x <= #M.style_names then
      params:set("gen_style", x)
      M.msg(M.style_names[x])
    elseif x == 10 or x == 11 then
      return repeating(function()
        params:set("gen_density", M.clamp(params:get("gen_density") + (x == 10 and -5 or 5), 0, 100))
        M.msg("density " .. params:get("gen_density"))
      end)
    elseif x == 12 or x == 13 then
      return repeating(function()
        params:set("gen_complex", M.clamp(params:get("gen_complex") + (x == 12 and -5 or 5), 0, 100))
        M.msg("complexity " .. params:get("gen_complex"))
      end)
    elseif x == 14 then return live(9)
    elseif x == 15 then M.undo()
    end
  end

  local function strain(x)
    if x <= #M.strain_names then M.load_strain(x) end
  end

  local gestures = {"g_ghost", "g_drift", "g_ratchet", "g_thin", "g_swap", "g_timbre", "g_cond", "g_rotate", "g_swing"}
  local tunes = { {"amount", 5}, {"prop_mode", 1}, {"prop_spread", 1}, {"prop_decay", 5}, {"prop_chance", 5} }
  local tune = 1

  local function show_tune()
    local id = tunes[tune][1]
    M.msg(id:gsub("prop_", "") .. "  " .. params:string(id))
  end

  local function mutate(x)
    if x <= #gestures then
      local id = gestures[x]
      params:set(id, params:get(id) == 2 and 1 or 2)
      M.msg(id:sub(3) .. (params:get(id) == 2 and " on" or " off"))
    elseif x == 10 then
      -- hold + tap a track row: anchor it. tap alone: anchor the selected track
      local mine = { used = false }
      anchor_key = mine
      return function()
        if not mine.used then
          local tr = M.tracks[M.sel_t]
          tr.anchor = not tr.anchor
          M.msg(M.names[M.sel_t] .. (tr.anchor and " anchored" or " free"))
        end
        anchor_key = nil
      end
    elseif x == 11 then
      tune = M.wrap(tune + 1, 1, #tunes)
      show_tune()
    elseif x == 12 or x == 13 then
      return repeating(function()
        local id, step = tunes[tune][1], tunes[tune][2]
        local p = params:lookup_param(id)
        local v = params:get(id) + (x == 12 and -step or step)
        params:set(id, p.options and M.clamp(v, 1, #p.options) or M.clamp(v, p.min, p.max))
        show_tune()
      end)
    elseif x == 14 then M.mutate_now()
    end
  end

  -- same layout as the MUTA strip
  local function euclid(x)
    local tr = M.tracks[M.sel_t]
    local eu = M.euclid.ensure(tr.euclid)
    tr.euclid = eu
    if x <= M.NT then select_track(x); return end
    local function change(k, v) eu[k] = v; M.msg(k .. "  " .. tostring(v)) end
    local function add(d) change("add", M.clamp((eu.add or 0.25) + d, 0, 1)) end
    if x == 7 then change("pulses", M.clamp(eu.pulses - 1, 0, eu.steps))
    elseif x == 8 then change("pulses", M.clamp(eu.pulses + 1, 0, eu.steps))
    elseif x == 9 then change("rotation", M.wrap(eu.rotation - 1, 0, eu.steps - 1))
    elseif x == 10 then change("rotation", M.wrap(eu.rotation + 1, 0, eu.steps - 1))
    elseif x == 11 then
      change("steps", M.clamp(eu.steps - 1, 2, 32))
      eu.pulses = M.clamp(eu.pulses, 0, eu.steps)
      eu.rotation = eu.rotation % eu.steps
    elseif x == 12 then change("steps", M.clamp(eu.steps + 1, 2, 32))
    elseif x == 13 then
      return tap_or_hold(function() change("enabled", not eu.enabled) end, function()
        eu.mode = M.wrap(eu.mode + 1, 1, 4)
        M.msg("mode " .. M.euclid.mode_names[eu.mode])
      end)
    elseif x == 14 then
      return tap_or_hold(function() add(-0.05) end,
        function() change("morph", (math.floor((eu.morph or 0) * 4 + 0.5) + 1) % 5 / 4) end)
    elseif x == 15 then
      return tap_or_hold(function() add(0.05) end,
        function() change("drift", M.wrap((eu.drift or 0) + 1, -4, 4)) end)
    end
  end

  local function mute(x)
    if x <= M.NT then
      params:set("mute_" .. x, M.p("mute", x) == 2 and 1 or 2)
      M.msg((M.p("mute", x) == 2 and "mute " or "unmute ") .. M.names[x])
    end
  end

  local strips = { mute = mute, live = live, edit = edit, GEN = gen, STRAIN = strain, MUTATE = mutate, EUCLID = euclid }

  local function row7(x, z)
    if z == 0 then
      if x == 16 and peek then peek = false end
      local release = down[x]
      down[x] = nil
      if release then release() end
      return
    end
    local mode = strip()
    if x == 16 and mode ~= "live" then peek = true; return end
    down[x] = strips[mode](x)
  end

  function M.grid_key(x, y, z)
    if M.browser and y <= 7 then
      browser_key(x, y, z)
      M.dirty = true
      return
    end
    if y <= M.NT then
      if z == 1 then press_step(y, x) else release_step(y, x) end
    elseif y == 7 then
      row7(x, z)
    else
      if x == 15 then
        mods[15] = z == 1 or nil
        if z == 1 and mods[14] then mods[14].used = true; browser_toggle() end
      elseif x == 11 or x == 12 or x == 13 then
        mods[x] = z == 1 or nil
      elseif x == 14 then
        -- tap: P-LOCK mode. hold + tap a step: clear its locks. With key 15: preset browser
        if z == 1 then
          mods[14] = { used = false }
          if mods[15] then mods[14].used = true; browser_toggle() end
        else
          if mods[14] and not mods[14].used then
            M.plock = not M.plock
            M.msg(M.plock and "P-LOCK on" or "P-LOCK off")
          end
          mods[14] = nil
        end
      elseif z == 1 and x == 16 and mods[15] then
        params:set("rec_audio", 1 - params:get("rec_audio"))   -- 15 + 16: record the master
      elseif z == 1 then
        if x <= 10 and M.browser then M.browser = false; pkeys = {} end
        local now = M.pages[M.page].name
        local function to(name) M.set_page(M.page_index(name)) end
        if x == 1 then
          -- key 1 cycles SEQ > GEN > PERF
          to(now == "SEQ" and "GEN" or (now == "GEN" and "PERF" or "SEQ"))
        elseif x == 2 then to(now == "SOUND" and "STRAIN" or "SOUND")
        elseif x <= 8 then to(pages[x])
        elseif x == 9 then to(now == "FX" and "MASTER" or "FX")
        elseif x == 10 then to(now == "OUT" and "CLOCK" or "OUT")
        elseif x == 16 then M.key(2, 1)
        end
      end
    end
    M.dirty = true
  end

  -- LEDs of row 7, one layout per strip
  local function draw_row7()
    local mode = strip()
    local function led(x, l) g:led(x, 7, l) end
    local function tracks() for t = 1, M.NT do led(t, t == M.sel_t and 15 or 5) end end
    if mode == "mute" then
      local blink = math.floor(util.time() * 4) % 2 == 0
      for t = 1, M.NT do
        led(t, M.p("mute", t) == 2 and (blink and 15 or 2) or 9)
      end
      return
    end
    if mode == "live" then
      for i = 1, 4 do led(i, M.scenes[i] and 8 or 3) end
      led(5, 6); led(6, M.frozen and 15 or 4); led(7, 6); led(8, M.fill and 15 or 5)
      led(9, rnd and 15 or 10); led(10, M.undo_snap and 6 or 2)
      local bar = math.floor(params:get("amount") / 20 + 0.5)
      for i = 0, 5 do led(11 + i, (i <= bar) and (i == 0 and 4 or 9) or 1) end
      return
    end
    if mode == "edit" then
      tracks()
      led(7, 8); led(8, 8); led(9, 3)
      led(10, 4); led(11, 9); led(12, 9); led(13, 4)
      local name = M.pages[M.page].name
      local it = current_item()
      if it.sample or name == "STEP" or name == "BASS" then led(14, 12) end
    elseif mode == "GEN" then
      for x = 1, #M.style_names do led(x, params:get("gen_style") == x and 15 or 4) end
      led(10, 3); led(11, 7); led(12, 3); led(13, 7)
      led(14, rnd and 15 or 11); led(15, M.undo_snap and 6 or 2)
    elseif mode == "STRAIN" then
      for x = 1, #M.strain_names do led(x, params:get("kit") == x + 1 and 15 or 5) end
    elseif mode == "MUTATE" then
      for x, id in ipairs(gestures) do led(x, params:get(id) == 2 and 11 or 2) end
      led(10, M.tracks[M.sel_t].anchor and 12 or 4)
      led(11, 8); led(12, 5); led(13, 7); led(14, 12)
    elseif mode == "EUCLID" then
      -- the pattern runs behind the keys, as in MUTA
      local eu = M.euclid.ensure(M.tracks[M.sel_t].euclid)
      for x = 1, M.NS do
        local l = M.euclid.base_hit(x, eu) and 7 or 0
        if M.shown[M.sel_t] == x then l = l + 5 end
        led(x, l)
      end
      led(M.sel_t, 15)
      led(7, 3); led(8, 4); led(9, 3); led(10, 4); led(13, eu.enabled and 15 or 2)
    end
    led(16, 2)        -- hold for the LIVE strip
  end

  function M.grid_redraw()
    if not g or not g.device then return end
    g:all(0)
    if M.browser then
      local slow = math.floor(util.time() * 2) % 2 == 0
      local fast = math.floor(util.time() * 8) % 2 == 0
      for y = 1, 7 do
        for x = 1, 16 do
          local n = (y - 1) * 16 + x
          local l = presets[n] and 6 or 1
          if n == M.cur_preset then l = slow and 15 or 4 end
          if n == M.pending_preset then l = fast and 15 or 0 end
          if pkeys[n] then l = 12 end
          g:led(x, y, l)
        end
      end
    else
    for t = 1, M.NT do
      local tr = M.tracks[t]
      local muted = M.p("mute", t) == 2
      for s = 1, M.NS do
        local e = M.effective(t, s)
        local st = M.step(t, s)
        local l = 0
        if s <= tr.len then
          if e.on then
            l = ({4, 8, 11})[e.vel]
            if e.mutated and not e.written then l = 5 end
          else
            l = e.written and 2 or ((s - 1) % 4 == 0 and 1 or 0)
          end
          if next(st.locks) then l = l + 2 end
          if M.shown[t] == s then l = e.on and 15 or 3 end
          if t == M.sel_t and s == M.sel_s then l = math.max(l, 13) end
          if muted then l = math.ceil(l / 4) end
        end
        g:led(s, t, math.min(15, l))
      end
    end
    draw_row7()
    end

    local name = M.pages[M.page].name
    for x, p in ipairs(pages) do g:led(x, 8, (name == p or (x == 1 and (name == "GEN" or name == "PERF")) or (x == 2 and name == "STRAIN")) and 15 or 4) end
    g:led(9, 8, (name == "FX" or name == "MASTER") and 15 or 4)
    g:led(10, 8, (name == "OUT" or name == "CLOCK") and 15 or 4)
    for _, x in ipairs({11, 12, 13, 15}) do g:led(x, 8, (mods[x] or (M.browser and x == 15)) and 15 or 3) end
    g:led(14, 8, (M.plock or M.browser) and 15 or 3)
    g:led(16, 8, M.playing and 15 or 6)
    g:refresh()
  end

  -- arc: the four values shown on screen for this page
  local accum = {0, 0, 0, 0}
  local function arc_item(n)
    return (M.arc_items())[n]
  end

  function M.arc_delta(n, d)
    accum[n] = accum[n] + d
    local ticks = 0
    while accum[n] >= 10 do accum[n] = accum[n] - 10; ticks = ticks + 1 end
    while accum[n] <= -10 do accum[n] = accum[n] + 10; ticks = ticks - 1 end
    if ticks == 0 then return end
    local it = arc_item(n)
    if it then M.item_edit(it, ticks) end
  end

  function M.arc_redraw()
    if not a or not a.device then return end
    a:all(0)
    for n = 1, 4 do
      local it = arc_item(n)
      if it then
        local _, frac = M.item_value(it)
        local count = math.floor(M.clamp(frac, 0, 1) * 63) + 1
        for i = 1, 64 do a:led(n, i, i < count and 8 or (i == count and 15 or 1)) end
        if it.cursor == "s" and M.shown[M.sel_t] then a:led(n, (M.shown[M.sel_t] - 1) * 4 + 1, 12) end
      end
    end
    a:refresh()
  end

  -- arc button: next group of four lines
  function M.arc_key(n, z)
    if z == 1 then M.next_bank() end
  end

  function M.grid_init()
    g = grid.connect()
    if g then g.key = M.grid_key end
    a = arc.connect()
    if a then a.delta = M.arc_delta; a.key = M.arc_key end
  end

  function M.grid_clear()
    if g then g:all(0); g:refresh() end
    if a then a:all(0); a:refresh() end
  end
end
