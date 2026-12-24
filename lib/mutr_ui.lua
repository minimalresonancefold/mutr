-- MUTR screen, keys and encoders
return function(M)
  local ok_fs, fileselect = pcall(require, "fileselect")

  -- ---------- item builders ----------
  -- per-track sound value (P-lockable)
  local function snd(label, key, fmt)
    return { l = label, key = key, fmt = fmt }
  end
  -- global param
  local function glob(label, id, step)
    return { l = label, id = id, step = step or 1 }
  end
  -- written step field (selected step)
  local function field(label, name, lo, hi, step, fmt)
    return { l = label, step_field = name, lo = lo, hi = hi, step = step, fmt = fmt }
  end

  local vel_names = {"ghost", "normal", "ACCENT"}
  local mode_on = {"off", "on"}

  M.pages = {
    { name = "SEQ", items = {}, arc = {
      { l = "track", cursor = "t" }, { l = "step", cursor = "s" },
      glob("amount", "amount", 2), glob("swing", "swing") } },
    { name = "GEN", items = {
      { l = "K3: RANDOM", action = function()
          M.generate(params:get("gen_target") == 2 and M.sel_t or nil) end },
      glob("style", "gen_style"), glob("density", "gen_density", 2), glob("complexity", "gen_complex", 2),
      glob("target", "gen_target"),
      { l = "K3: UNDO", action = function() M.undo() end },
      glob("strain", "kit"),
    } },
    { name = "SOUND", items = {
      snd("tune", "tune"), snd("decay", "decay"), snd("snap", "snap"), snd("color", "color"),
      snd("engine", "engine", function(v) return M.engine_names[v] end),
      snd("fold", "fold"), snd("level", "level"), snd("model", "model"),
      snd("start", "start"), { l = "sample", sample = true },
    } },
    { name = "STRAIN", arc = {
        snd("tune", "tune"), snd("decay", "decay"), snd("color", "color"), snd("level", "level") },
      items = {} },
    { name = "MIX", items = {
      snd("level", "level"), snd("pan", "pan"), snd("dly", "dly"), snd("rvb", "rvb"),
      snd("duck", "duck"),
      { l = "mute", track_param = "mute", fmt = function(v) return mode_on[v] end },
    } },
    { name = "EQ", items = {
      snd("low", "low"), snd("lmid", "lomid"), snd("hmid", "himid"), snd("high", "high"),
      snd("lowf", "lowx"), snd("lmidf", "lomidx"), snd("hmidf", "himidx"), snd("highf", "highx"),
    } },
    { name = "PERF", arc = {
        glob("amount", "amount", 2), glob("swing", "swing"),
        glob("density", "gen_density", 2), glob("complex", "gen_complex", 2) },
      items = {
        { l = "FILL", perf = "fill" }, { l = "HOME", perf = "home" }, { l = "FREEZE", perf = "freeze" },
        { l = "KEEP", perf = "keep" }, { l = "MUTATE", perf = "mutate" },
        { l = "S1", scene = 1 }, { l = "S2", scene = 2 }, { l = "S3", scene = 3 }, { l = "S4", scene = 4 },
      } },
    { name = "STEP", items = {
      field("on", "on", 0, 1, 1, function(v) return v == 1 and "on" or "off" end),
      field("velocity", "vel", 1, 3, 1, function(v) return vel_names[v] end),
      field("probability", "prob", 0, 100, 5),
      field("ratchet", "ratchet", 1, 4, 1, function(v) return "x" .. v end),
      field("late", "micro", 0, 0.5, 0.02, function(v) return math.floor(v * 100 + 0.5) .. "%" end),
      field("condition", "cond", 1, #M.conds, 1, function(v) return M.conds[v].name end),
      field("mutation prob", "mut", 0, 100, 5),
      { l = "track length", length = true },
      { l = "track rotation", rotation = true },
      { l = "track swing", tswing = true },
    } },
    { name = "BASS", items = {
      field("note (degree)", "deg", -14, 21, 1),
      glob("root", "root"),
      glob("scale", "scale"),
    } },
    { name = "MUTATE", items = {
      glob("AMOUNT", "amount", 2),
      { l = "anchor beats", anchor = true },
      glob("ghost", "g_ghost"), glob("drift", "g_drift"), glob("ratch", "g_ratchet"),
      glob("thin", "g_thin"), glob("swap", "g_swap"), glob("timbre", "g_timbre"),
      glob("cond", "g_cond"), glob("rotate", "g_rotate"), glob("swing", "g_swing"),
      glob("propagation", "prop_mode"), glob("spread", "prop_spread"),
      glob("prop decay", "prop_decay", 2), glob("prop chance", "prop_chance", 2),
    } },
    { name = "EUCLID", items = {
      { l = "enabled", eu = "enabled" }, { l = "mode", eu = "mode" }, { l = "steps", eu = "steps" },
      { l = "pulses", eu = "pulses" }, { l = "rotation", eu = "rotation" }, { l = "morph", eu = "morph" },
      { l = "drift", eu = "drift" }, { l = "fill add", eu = "add" },
    } },
    { name = "FX", items = {
      glob("delay time", "dly_div"), glob("delay fbk", "dly_fb", 2), glob("delay tone", "dly_tone", 2),
      glob("delay return", "dly_level", 2), glob("reverb size", "rvb_size", 2), glob("reverb damp", "rvb_damp", 2),
      glob("reverb return", "rvb_level", 2), glob("crush", "dmg_crush", 2), glob("fold", "dmg_fold", 2),
      glob("instability", "dmg_inst", 2), glob("dropout", "dmg_drop", 2),
    } },
    { name = "MASTER", items = {
      glob("master", "mst_level", 2), glob("compressor", "mst_comp", 2), glob("threshold", "mst_thresh", 2),
      glob("ratio", "mst_ratio", 2), glob("limiter", "mst_limit", 2), glob("ceiling", "mst_ceiling", 1),
    } },
    { name = "OUT", items = {
      glob("record audio", "rec_audio"), glob("output", "out_dest"), glob("midi device", "midi_dev"), glob("drum channel", "midi_ch"),
      glob("bass channel", "midi_bass_ch"),
      { l = "drum note", note = true },
      glob("crow 1", "crow_mode_1"), glob("crow 1 track", "crow_trk_1"),
      glob("crow 2", "crow_mode_2"), glob("crow 2 track", "crow_trk_2"),
      glob("crow 3", "crow_mode_3"), glob("crow 3 track", "crow_trk_3"),
      glob("crow 4", "crow_mode_4"), glob("crow 4 track", "crow_trk_4"),
      glob("crow in 2", "crow_in2"),
    } },
    { name = "CLOCK", items = {
      glob("tempo", "clock_tempo"), glob("source", "clock_source"),
      glob("step", "division"), glob("swing", "swing"),
      glob("link start/stop", "link_start_stop_sync"), glob("link quantum", "link_quantum"),
    } },
  }
  -- drop lines whose system param does not exist (older norns)
  for _, p in ipairs(M.pages) do
    if p.name == "CLOCK" then
      for i = #p.items, 1, -1 do
        local id = p.items[i].id
        if id and not pcall(params.lookup_param, params, id) then table.remove(p.items, i) end
      end
    end
  end
  for _, p in ipairs(M.pages) do
    if p.name == "STRAIN" then
      for i, name in ipairs(M.strain_names) do p.items[i] = { l = name, strain = i } end
    end
  end

  -- loads a strain on all six tracks, even if it is already the current one
  function M.load_strain(i)
    if params:get("kit") == i + 1 then params:set("kit", 1, true) end
    params:set("kit", i + 1)
    M.msg("strain " .. M.strain_names[i])
  end

  -- browse the sample folder of the selected track without the file browser
  local function listing(dir, want_dirs)
    local out = {}
    for _, f in ipairs(util.scandir(dir) or {}) do
      if want_dirs then
        if f:sub(-1) == "/" then out[#out + 1] = f end
      elseif f:lower():match("%.wav$") or f:lower():match("%.aiff?$") then
        out[#out + 1] = f
      end
    end
    table.sort(out)
    return out
  end

  local function load_sample(t, path)
    params:set("sample_" .. t, path)
    params:set("engine_" .. t, 3)
  end

  local function sample_place(t)
    local path = params:get("sample_" .. t) or ""
    local dir, file = path:match("^(.*/)([^/]*)$")
    if not dir then dir, file = M.strain_dir(2), "" end
    return dir, file
  end

  function M.sample_step(dir_step)
    local t = M.sel_t
    local dir, file = sample_place(t)
    local files = listing(dir)
    if #files == 0 then dir = M.strain_dir(2); files = listing(dir) end
    if #files == 0 then M.msg("no sample found"); return end
    local at
    for i, f in ipairs(files) do if f == file then at = i end end
    at = at and M.wrap(at + dir_step, 1, #files) or 1
    load_sample(t, dir .. files[at])
    M.msg(files[at])
  end

  -- next folder of dust/audio/MUTR, keeping the same file name when it exists
  function M.sample_folder(dir_step)
    local t = M.sel_t
    local dir, file = sample_place(t)
    local folders = listing(M.audio_dir, true)
    if #folders == 0 then M.msg("no folder in audio/MUTR"); return end
    local at
    for i, f in ipairs(folders) do if M.audio_dir .. f == dir then at = i end end
    at = at and M.wrap(at + dir_step, 1, #folders) or 1
    local folder = M.audio_dir .. folders[at]
    local files = listing(folder)
    if #files == 0 then M.msg("empty folder " .. folders[at]); return end
    local pick = files[1]
    for _, f in ipairs(files) do if f == file then pick = f end end
    load_sample(t, folder .. pick)
    M.msg(folders[at] .. pick)
  end

  M.page = 1
  M.row = {}
  for i = 1, #M.pages do M.row[i] = 1 end

  function M.set_page(i)
    M.page = M.wrap(i, 1, #M.pages)
    M.dirty = true
  end

  function M.page_index(name)
    for i, p in ipairs(M.pages) do if p.name == name then return i end end
    return 1
  end

  -- the four items the arc is holding on this page
  -- next group of four lines (the group the arc holds); wraps to the first
  function M.next_bank()
    local page = M.pages[M.page]
    if page.arc then M.msg("arc: fixed on this page"); return end
    local n = #page.items
    local first = math.floor((M.row[M.page] - 1) / 4) * 4 + 5
    M.row[M.page] = first > n and 1 or first
    local it = page.items[M.row[M.page]]
    M.msg("lines " .. M.row[M.page] .. "-" .. math.min(n, M.row[M.page] + 3) .. "  " .. it.l)
    M.dirty = true
  end

  function M.arc_items()
    local page = M.pages[M.page]
    if page.arc then return page.arc, 1 end
    local n = #page.items
    local first = math.floor((M.row[M.page] - 1) / 4) * 4 + 1
    first = math.max(1, math.min(first, n - 3))
    local list = {}
    for i = 0, 3 do list[i + 1] = page.items[first + i] end
    return list, first
  end

  local function eu_of(t)
    M.tracks[t].euclid = M.euclid.ensure(M.tracks[t].euclid)
    return M.tracks[t].euclid
  end

  -- text, and 0..1 position for the arc
  function M.item_value(it)
    local t = M.sel_t
    local tr, st = M.tracks[t], M.step()
    if it.cursor then
      if it.cursor == "t" then return M.names[t], (t - 1) / (M.NT - 1) end
      return tostring(M.sel_s), (M.sel_s - 1) / (M.NS - 1)
    elseif it.strain then
      return "", (it.strain - 1) / (#M.strain_names - 1)
    elseif it.perf or it.scene then
      return "", 0
    elseif it.key then
      local v = M.p(it.key, t)
      local star = ""
      if st.locks[it.key] ~= nil then
        star = "*"
        if M.locking() then v = st.locks[it.key] end
      end
      local r = M.meta[it.key]
      return (it.fmt and it.fmt(v) or tostring(v)) .. star, (v - r[1]) / (r[2] - r[1])
    elseif it.id then
      local p = params:lookup_param(it.id)
      local v = params:get(it.id)
      local lo, hi = p.min, p.max
      if p.options then lo, hi = 1, #p.options end
      local frac = (lo and hi and hi > lo) and (v - lo) / (hi - lo) or 0
      return tostring(params:string(it.id)), M.clamp(frac, 0, 1)
    elseif it.step_field then
      local v = st[it.step_field]
      if it.step_field == "on" then v = v and 1 or 0 end
      if it.step_field == "deg" and M.locking() and st.locks.deg then v = st.locks.deg end
      local frac = (v - it.lo) / (it.hi - it.lo)
      return it.fmt and it.fmt(v) or tostring(v), frac
    elseif it.length then
      return tostring(tr.len), tr.len / M.NS
    elseif it.rotation then
      local mut = M.lrot[t] and ("  (mut " .. M.lrot[t] .. ")") or ""
      return tostring(tr.rot or 0) .. mut, (tr.rot or 0) / 15
    elseif it.tswing then
      local v = tr.swing or 0
      local text = v == 0 and "global" or (v .. "%")
      if M.lswing[t] then text = text .. "  (mut " .. M.lswing[t] .. ")" end
      return text, v == 0 and 0 or (v - 50) / 25
    elseif it.action then
      return "", 0
    elseif it.anchor then
      return tr.anchor and "on" or "off", tr.anchor and 1 or 0
    elseif it.eu then
      local eu = eu_of(t)
      local k = it.eu
      if k == "enabled" then return eu.enabled and "on" or "off", eu.enabled and 1 or 0 end
      if k == "mode" then return M.euclid.mode_names[eu.mode], (eu.mode - 1) / 3 end
      if k == "morph" or k == "add" then return math.floor(eu[k] * 100 + 0.5) .. "%", eu[k] end
      if k == "drift" then return tostring(eu.drift), (eu.drift + 4) / 8 end
      return tostring(eu[k]), eu[k] / 32
    elseif it.sample then
      local path = params:get("sample_" .. t)
      local name = path and path:match("([^/]+)$") or nil
      return name or "K3 to load", 0
    elseif it.note then
      if t == M.BASS then return "follows pitch", 0 end
      local v = params:get("note_" .. t)
      return tostring(v), v / 127
    elseif it.track_param then
      local v = M.p(it.track_param, t)
      return it.fmt(v), v - 1
    end
    return "", 0
  end

  local function bump(id, d, step)
    local p = params:lookup_param(id)
    if p.options then
      params:set(id, M.clamp(params:get(id) + (d > 0 and 1 or -1), 1, #p.options))
    elseif id == "clock_tempo" or id == "clock_source" then
      params:delta(id, d)
    else
      params:set(id, M.clamp(params:get(id) + d * step, p.min, p.max))
    end
  end

  function M.item_edit(it, d)
    local t = M.sel_t
    local tr, st = M.tracks[t], M.step()
    if d == 0 then return end
    local dir = d > 0 and 1 or -1
    if it.cursor then
      if it.cursor == "t" then M.sel_t = M.clamp(t + dir, 1, M.NT)
      else M.sel_s = M.wrap(M.sel_s + dir, 1, M.NS) end
    elseif it.key then
      local r = M.meta[it.key]
      local step = (it.key == "engine" or it.key == "model") and dir or d * r[3]
      if M.locking() then
        local cur = st.locks[it.key]
        if cur == nil then cur = M.p(it.key, t) end
        st.locks[it.key] = M.clamp(cur + step, r[1], r[2])
        if M.held then M.held.used = true end
      else
        params:set(it.key .. "_" .. t, M.clamp(M.p(it.key, t) + step, r[1], r[2]))
      end
    elseif it.id then
      bump(it.id, d, it.step)
    elseif it.step_field then
      local f = it.step_field
      if f == "on" then
        st.on = d > 0
      elseif f == "deg" and M.locking() then
        st.locks.deg = M.clamp((st.locks.deg or st.deg) + d, it.lo, it.hi)
      else
        local v = M.clamp(st[f] + dir * it.step, it.lo, it.hi)
        if f == "micro" then v = math.floor(v * 100 + 0.5) / 100 end
        st[f] = v
      end
      -- editing a step overrides whatever mutation was sitting on it
      M.unmutate(t, M.sel_s)
      if M.held then M.held.used = true end
    elseif it.length then
      tr.len = M.clamp(tr.len + dir, 1, M.NS)
    elseif it.rotation then
      tr.rot = (tr.rot + dir) % tr.len
    elseif it.tswing then
      local v = tr.swing or 0
      if v == 0 then v = 49 end
      v = M.clamp(v + dir, 49, 75)
      tr.swing = v == 49 and 0 or v
    elseif it.anchor then
      tr.anchor = d > 0
    elseif it.eu then
      local eu = eu_of(t)
      local k = it.eu
      local focus = { enabled = {1, 1}, mode = {2, 1}, steps = {3, 1}, pulses = {4, 1}, rotation = {5, 1},
        morph = {1, 2}, drift = {2, 2}, add = {3, 2} }
      tr.euclid = M.euclid.edit(eu, focus[k][1], (k == "morph" or k == "add") and d * 2 or dir, focus[k][2])
    elseif it.note then
      if t ~= M.BASS then params:set("note_" .. t, M.clamp(params:get("note_" .. t) + d, 0, 127)) end
    elseif it.sample then
      M.sample_step(dir)
    elseif it.track_param then
      params:set(it.track_param .. "_" .. t, d > 0 and 2 or 1)
    end
    M.dirty = true
  end

  function M.toggle_step(t, s)
    local e = M.effective(t, s)
    local st = M.step(t, s)
    M.unmutate(t, s)
    st.on = not e.on
    M.dirty = true
  end

  function M.paste_step(src, t, s)
    M.tracks[t].steps[M.src(t, s)] = M.copy(src)
    M.unmutate(t, s)
    M.msg("pasted " .. M.names[t] .. " " .. s)
  end

  local function load_sample_dialog()
    if not ok_fs then M.msg("use PARAMETERS to load"); return end
    local t = M.sel_t
    fileselect.enter(_path.audio, function(path)
      if path and path ~= "cancel" then
        params:set("sample_" .. t, path)
        params:set("engine_" .. t, 3)
      end
      M.dirty = true
    end)
  end

  -- ---------- keys / encoders ----------
  local k1, k3_time, k3_fired = false, nil, false
  local clipboard = nil

  function M.key(n, z)
    if n == 1 then k1 = (z == 1); M.dirty = true; return end
    local page = M.pages[M.page]
    if n == 2 and z == 1 then
      if k1 then
        M.clear_locks(M.sel_t, M.sel_s)
      else
        M.transport_toggle()
      end
    elseif n == 3 then
      if z == 1 then
        if k1 then
          M.plock = not M.plock
          M.msg(M.plock and "P-LOCK on" or "P-LOCK off")
          return
        end
        k3_time, k3_fired = util.time(), false
        local it = page.items[M.row[M.page]]
        if it and it.perf == "fill" then
          M.fill = true
        elseif it and it.scene then
          local mine = k3_time
          clock.run(function()
            clock.sleep(0.6)
            if k3_time ~= mine then return end
            k3_fired = true
            M.scene_save(it.scene)
          end)
        end
        if page.name == "SEQ" then
          local mine = k3_time
          clock.run(function()
            clock.sleep(0.5)
            if k3_time ~= mine then return end
            k3_fired = true
            if clipboard then
              M.paste_step(clipboard, M.sel_t, M.sel_s)
              clipboard = nil
            else
              clipboard = M.copy(M.step())
              M.msg("step copied, long K3 to paste")
            end
          end)
        end
      else
        M.fill = false
        if not k3_time then return end
        k3_time = nil
        if k3_fired then return end
        local it = page.items[M.row[M.page]]
        if page.name == "SEQ" then M.toggle_step(M.sel_t, M.sel_s)
        elseif it and it.strain then M.load_strain(it.strain)
        elseif it and it.scene then M.scene_recall(it.scene)
        elseif it and it.perf then
          if it.perf == "home" then M.home()
          elseif it.perf == "freeze" then M.freeze()
          elseif it.perf == "keep" then M.keep()
          elseif it.perf == "mutate" then M.mutate_now() end
        elseif it and it.sample then load_sample_dialog()
        elseif page.name == "GEN" then
          if it and it.action then it.action()
          else M.generate(params:get("gen_target") == 2 and M.sel_t or nil) end
        elseif page.name == "MUTATE" then M.mutate_now()
        elseif page.name == "EUCLID" then
          local eu = eu_of(M.sel_t)
          eu.enabled = not eu.enabled
        else M.toggle_step(M.sel_t, M.sel_s) end
      end
    end
    M.dirty = true
  end

  function M.enc(n, d)
    local page = M.pages[M.page]
    if k1 and n == 1 then
      M.sel_t = M.clamp(M.sel_t + (d > 0 and 1 or -1), 1, M.NT)
    elseif k1 and n == 3 then
      -- K1 + E3: mute (right) / unmute (left) the selected track, on any page
      local t = M.sel_t
      params:set("mute_" .. t, d > 0 and 2 or 1)
      M.msg(M.names[t] .. (d > 0 and " muted" or " unmuted"))
    elseif k1 and n == 2 then
      M.sel_s = M.clamp(M.sel_s + (d > 0 and 1 or -1), 1, M.NS)
    elseif n == 1 then
      M.set_page(M.page + (d > 0 and 1 or -1))
    elseif page.name == "SEQ" then
      if n == 2 then M.sel_s = M.wrap(M.sel_s + (d > 0 and 1 or -1), 1, M.NS)
      else M.sel_t = M.clamp(M.sel_t + (d > 0 and 1 or -1), 1, M.NT) end
    elseif page.name == "PERF" and n == 3 then
      bump("amount", d, 2)
    elseif n == 2 then
      M.row[M.page] = M.clamp(M.row[M.page] + (d > 0 and 1 or -1), 1, #page.items)
    else
      M.item_edit(page.items[M.row[M.page]], d)
    end
    M.dirty = true
  end
end
