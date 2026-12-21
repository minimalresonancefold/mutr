-- MUTR params. Params are the single source of truth for every sound and global
-- value: screen, grid and arc edit them, and their actions talk to the engine.
return function(M)
  -- per-track values: {min, max, step}
  M.meta = {
    tune = {-24, 24, 1}, decay = {0, 100, 2}, snap = {0, 100, 2}, color = {0, 100, 2},
    fold = {0, 100, 2}, level = {0, 100, 2}, pan = {-100, 100, 5}, dly = {0, 100, 2},
    rvb = {0, 100, 2}, duck = {0, 100, 5}, model = {0, 15, 1}, start = {0, 95, 1},
    low = {-100, 100, 4}, lomid = {-100, 100, 4}, himid = {-100, 100, 4}, high = {-100, 100, 4},
    lowx = {0, 30, 1}, lomidx = {18, 52, 1}, himidx = {48, 82, 1}, highx = {70, 100, 1},
    engine = {1, 3, 1},
  }
  M.track_keys = {"engine", "tune", "decay", "snap", "color", "fold", "level", "pan", "dly", "rvb",
    "duck", "model", "start", "low", "lomid", "himid", "high", "lowx", "lomidx", "himidx", "highx"}

  local defaults = {
    decay = {35, 40, 35, 50, 40, 40}, snap = {50, 50, 50, 50, 50, 30}, color = {20, 55, 45, 55, 30, 30},
    level = {80, 70, 55, 55, 65, 70}, pan = {0, 0, 20, -20, 30, 0}, duck = {0, 0, 0, 0, 0, 60},
    model = {13, 14, 15, 15, 12, 0},
  }
  local function apply_kit(k)
    if k == 1 then return end            -- "-": leave the sounds alone
    for t = 1, M.NT do
      if k == 2 then
        params:set("engine_" .. t, 1)
      else
        local file = M.strain_dir(k - 1) .. M.kit_files[t]
        if util.file_exists(file) then
          params:set("sample_" .. t, file)
          params:set("engine_" .. t, 3)
        end
      end
    end
  end

  function M.p(key, t) return params:get(key .. "_" .. t) end

  function M.send_eq(t, locks)
    locks = locks or {}
    local function v(k) return (locks[k] or M.p(k, t)) / 100 end
    local e = {v("low"), v("lomid"), v("himid"), v("high"), v("lowx"), v("lomidx"), v("himidx"), v("highx")}
    local sig = table.concat(e, ",")
    M.eq_cache = M.eq_cache or {}
    if M.eq_cache[t] == sig then return end
    M.eq_cache[t] = sig
    engine.eq(t, table.unpack(e))
  end

  local function touched() M.dirty = true end

  local function send_delay()
    local beats = ({0.25, 0.5, 0.75, 1, 1.5, 2})[params:get("dly_div")]
    local time = M.clamp(clock.get_beat_sec() * beats, 0.02, 2)
    engine.delay(time, params:get("dly_fb") / 100, params:get("dly_tone") / 100, params:get("dly_level") / 100)
  end
  M.send_delay = send_delay
  local function send_reverb()
    engine.reverb(params:get("rvb_size") / 100, params:get("rvb_damp") / 100, params:get("rvb_level") / 100)
  end
  local function send_damage()
    engine.damage(params:get("dmg_crush") / 100, params:get("dmg_fold") / 100,
      params:get("dmg_inst") / 100, params:get("dmg_drop") / 100)
  end
  local function send_master()
    engine.master(params:get("mst_level") / 100, params:get("mst_comp") / 100, params:get("mst_thresh") / 100,
      params:get("mst_ratio") / 100, params:get("mst_ceiling") / 100, params:get("mst_limit") / 100)
  end

  local function number(id, name, lo, hi, def, action)
    params:add_number(id, name, lo, hi, def)
    params:set_action(id, function(x) if action then action(x) end; touched() end)
  end
  local function option(id, name, opts, def, action)
    params:add_option(id, name, opts, def)
    params:set_action(id, function(x) if action then action(x) end; touched() end)
  end

  function M.add_params()
    params:add_separator("mutr_sep", "MUTR " .. M.version)
    local strains = {"-"}
    for i, name in ipairs(M.strain_names) do strains[i + 1] = name end
    option("kit", "strain", strains, 1, apply_kit)

    for t = 1, M.NT do
      params:add_group("trk_" .. t, "TRACK " .. t .. " " .. M.names[t], #M.track_keys + 2)
      option("engine_" .. t, "engine", M.engine_names, 1)
      for _, k in ipairs(M.track_keys) do
        if k ~= "engine" then
          local r = M.meta[k]
          local def = defaults[k] and defaults[k][t] or 0
          if k == "lowx" then def = 10 elseif k == "lomidx" then def = 36
          elseif k == "himidx" then def = 64 elseif k == "highx" then def = 90 end
          local action
          if k == "duck" then
            action = function(x) engine.strip(t, 1, x / 100) end
          elseif k == "low" or k == "lomid" or k == "himid" or k == "high"
              or k == "lowx" or k == "lomidx" or k == "himidx" or k == "highx" then
            action = function() if M.ready then M.send_eq(t) end end
          end
          number(k .. "_" .. t, k, r[1], r[2], def, action)
        end
      end
      option("mute_" .. t, "mute", {"off", "on"}, 1)
      local def_path = _path.audio
      local candidate = M.strain_dir(2) .. M.kit_files[t]
      if util.file_exists(candidate) then def_path = candidate end
      params:add_file("sample_" .. t, "sample", def_path)
      params:set_action("sample_" .. t, function(path)
        if path and path ~= "-" and path ~= "" and path:sub(-1) ~= "/" and util.file_exists(path) then
          engine.load_sample(t, path)
        end
        touched()
      end)
    end

    params:add_group("g_mutate", "MUTATION", 14)
    number("amount", "amount", 0, 100, 0)
    option("g_ghost", "ghost", {"off", "on"}, 2)
    option("g_drift", "drift", {"off", "on"}, 2)
    option("g_ratchet", "ratchet", {"off", "on"}, 2)
    option("g_thin", "thin", {"off", "on"}, 2)
    option("g_swap", "swap", {"off", "on"}, 1)
    option("g_timbre", "timbre", {"off", "on"}, 2)
    option("g_cond", "conditions", {"off", "on"}, 2)
    option("g_rotate", "rotation", {"off", "on"}, 2)
    option("g_swing", "swing", {"off", "on"}, 2)
    option("prop_mode", "propagation", {"LINEAR", "ORGANIC", "FUNGAL", "VIRAL"}, 2)
    number("prop_spread", "spread", 0, 4, 1)
    number("prop_decay", "decay", 10, 100, 62)
    number("prop_chance", "chance", 0, 100, 40)

    params:add_group("g_gen", "RANDOM", 4)
    option("gen_style", "style", M.style_names, 1)
    number("gen_density", "density", 0, 100, 50)
    number("gen_complex", "complexity", 0, 100, 35)
    option("gen_target", "target", {"KIT", "TRACK"}, 1)

    params:add_group("g_scale", "BASS SCALE", 2)
    number("root", "root", 24, 60, 36)
    option("scale", "scale", M.scale_names, 2)

    params:add_group("g_time", "TIMING", 2)
    option("division", "step", {"1/8", "1/16", "1/32"}, 2)
    number("swing", "swing", 50, 75, 50)

    params:add_group("g_fx", "FX", 11)
    option("dly_div", "delay time", {"1/16", "1/8", "3/16", "1/4", "3/8", "1/2"}, 3, send_delay)
    number("dly_fb", "delay feedback", 0, 92, 35, send_delay)
    number("dly_tone", "delay tone", 0, 100, 55, send_delay)
    number("dly_level", "delay return", 0, 100, 80, send_delay)
    number("rvb_size", "reverb size", 0, 100, 60, send_reverb)
    number("rvb_damp", "reverb damp", 0, 100, 50, send_reverb)
    number("rvb_level", "reverb return", 0, 100, 80, send_reverb)
    number("dmg_crush", "crush", 0, 100, 0, send_damage)
    number("dmg_fold", "fold", 0, 100, 0, send_damage)
    number("dmg_inst", "instability", 0, 100, 0, send_damage)
    number("dmg_drop", "dropout", 0, 100, 0, send_damage)

    params:add_group("g_master", "MASTER", 6)
    number("mst_level", "master", 0, 100, 80, send_master)
    number("mst_comp", "compressor", 0, 100, 40, send_master)
    number("mst_thresh", "threshold", 0, 100, 50, send_master)
    number("mst_ratio", "ratio", 0, 100, 35, send_master)
    number("mst_ceiling", "limiter ceiling", 30, 98, 95, send_master)
    number("mst_limit", "limiter dose", 0, 100, 100, send_master)

    params:add_group("g_out", "OUTPUT", 19)
    option("out_dest", "output", {"NORNS", "N+MIDI", "N+CV", "MIDI", "CV", "MIDI+CV", "ALL"}, 1)
    number("midi_dev", "midi device", 1, 16, 1, function(x) if M.io_connect then M.io_connect(x) end end)
    number("midi_ch", "drum channel", 1, 16, 10)
    number("midi_bass_ch", "bass channel", 1, 16, 2)
    local notes = {36, 38, 42, 46, 45}
    for t = 1, 5 do number("note_" .. t, M.names[t] .. " note", 0, 127, notes[t]) end
    local modes = {"OFF", "TRIG", "GATE", "VELOCITY", "NOTE CV", "MUT CV"}
    local cdef = { {2, 1}, {2, 2}, {2, 3}, {5, 6} }
    for i = 1, 4 do
      option("crow_mode_" .. i, "crow " .. i, modes, cdef[i][1])
      number("crow_trk_" .. i, "crow " .. i .. " track", 0, 6, cdef[i][2])
    end
    option("crow_in2", "crow in 2", {"OFF", "AMOUNT", "DENSITY", "MUTATE", "HOME"}, 1,
      function(x) if M.io_crow_input then M.io_crow_input(x) end end)

    params:add_binary("rec_audio", "record audio", "toggle", 0)
    params:set_action("rec_audio", function(x) if M.rec_set then M.rec_set(x == 1) end end)

    params.action_write = function(_, _, num) M.save_pattern(num) end
    params.action_read = function(_, _, num) M.load_pattern(num) end
    params.action_delete = function(_, _, num) os.remove(M.data_dir .. "pattern-" .. num .. ".data") end
  end

  function M.save_pattern(num)
    util.make_dir(M.data_dir)
    tab.save({ version = M.version, tracks = M.tracks, layer = M.layer, scenes = M.scenes,
      lrot = M.lrot, lswing = M.lswing, frozen = M.frozen }, M.data_dir .. "pattern-" .. num .. ".data")
  end

  function M.load_pattern(num)
    local file = M.data_dir .. "pattern-" .. num .. ".data"
    if not util.file_exists(file) then return end
    local d = tab.load(file)
    if not d or type(d.tracks) ~= "table" then M.msg("bad pattern file"); return end
    M.tracks = d.tracks
    M.layer = d.layer or M.empty_layer()
    M.scenes = d.scenes or {}
    M.lrot, M.lswing = d.lrot or {}, d.lswing or {}
    for _, tr in ipairs(M.tracks) do          -- 2.0 patterns had "every N cycles"
      tr.rot, tr.swing = tr.rot or 0, tr.swing or 0
      for _, st in ipairs(tr.steps) do
        if not st.cond then
          st.cond = (st.every and st.every > 1 and st.every <= 4) and M.cond_index(st.every .. ":" .. st.every) or 1
        end
      end
    end
    M.frozen = d.frozen == true
    M.msg("pattern loaded")
  end
end
