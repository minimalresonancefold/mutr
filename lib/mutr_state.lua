-- MUTR state: constants, pattern model, helpers
return function(M)
  M.NT, M.NS = 6, 16
  M.KICK, M.SNARE, M.CHH, M.OHH, M.PERC, M.BASS = 1, 2, 3, 4, 5, 6
  M.names = {"KICK", "SNARE", "CHH", "OHH", "PERC", "BASS"}
  M.base_hz = {52, 185, 420, 420, 130, 65}
  M.inst_gain = {1.0, 1.0, 1.6, 1.5, 0.9, 1.2}
  M.vel_gain = {0.4, 0.75, 1.0}              -- ghost, normal, accent
  M.decay_range = { {0.08, 1.2}, {0.05, 0.6}, {0.02, 0.25}, {0.12, 1.4}, {0.05, 0.8}, {0.06, 1.5} }
  M.engine_names = {"FM", "PLAITS", "SAMPLE"}
  M.scale_names = {"chromatic", "minor", "major", "dorian", "pentatonic", "whole"}
  M.scales = {
    {0,1,2,3,4,5,6,7,8,9,10,11}, {0,2,3,5,7,8,10}, {0,2,4,5,7,9,11},
    {0,2,3,5,7,9,10}, {0,3,5,7,10}, {0,2,4,6,8,10},
  }
  M.data_dir = _path.data .. "MUTR/v2/"
  -- strains: the sound kits. SEED is the FM synthesis, the others are sample folders
  M.strain_names = {"SEED", "CELL", "RUST", "CHITIN", "SPORE", "SYNAPSE", "PRION", "PLASMID", "HUMUS"}
  M.strain_notes = {"fm synthesis", "round, clean", "dirty, short", "dry, woody", "minimal, airy",
    "pulses, clicks", "folded metal", "glitch, grains", "deep, warm"}
  M.audio_dir = _path.audio .. "MUTR/"
  function M.strain_dir(i) return M.audio_dir .. M.strain_names[i]:lower() .. "/" end
  M.kit_files = {"kick.wav", "snare.wav", "chh.wav", "ohh.wav", "perc.wav", "bass.wav"}

  -- trig conditions: A:B plays on cycle A of every B
  M.conds = { {name = "always"} }
  for b = 2, 4 do
    for a = 1, b do M.conds[#M.conds + 1] = { name = a .. ":" .. b, a = a, b = b } end
  end
  for _, name in ipairs({"8:8", "fill", "!fill", "prev", "!prev"}) do
    M.conds[#M.conds + 1] = { name = name, a = name == "8:8" and 8 or nil, b = name == "8:8" and 8 or nil }
  end
  function M.cond_index(name)
    for i, c in ipairs(M.conds) do if c.name == name then return i end end
    return 1
  end

  -- rotation: written (track) + mutation. Positions everywhere are what you hear.
  M.lrot, M.lswing = {}, {}
  function M.rotation(t) return (M.tracks[t].rot or 0) + (M.lrot[t] or 0) end
  function M.src(t, s)
    local len = M.tracks[t].len
    if s > len then return s end
    return (s - 1 - M.rotation(t)) % len + 1
  end

  M.sel_t, M.sel_s = 1, 1
  M.playing = false
  M.tick = 0
  M.cycle = {0, 0, 0, 0, 0, 0}
  M.shown = {}
  M.flash = {0, 0, 0, 0, 0, 0}   -- hit meters on screen
  M.plock = false
  M.held = nil        -- grid step being held
  M.fill = false
  M.dirty = true
  M.msg_text, M.msg_until = "", 0

  function M.clamp(x, lo, hi)
    x = tonumber(x) or lo
    if x < lo then return lo elseif x > hi then return hi end
    return x
  end

  function M.wrap(x, lo, hi)
    return ((x - lo) % (hi - lo + 1)) + lo
  end

  function M.copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = M.copy(x) end
    return out
  end

  function M.msg(text, secs)
    M.msg_text = text
    M.msg_until = util.time() + (secs or 1.2)
    M.dirty = true
  end

  function M.new_step()
    return { on = false, vel = 2, prob = 100, ratchet = 1, micro = 0, cond = 1, mut = 0, deg = 0, locks = {} }
  end

  function M.init_pattern()
    M.tracks = {}
    for t = 1, M.NT do
      local tr = { len = 16, rot = 0, swing = 0, anchor = (t == M.KICK or t == M.SNARE), euclid = M.euclid.default(), steps = {} }
      for s = 1, M.NS do tr.steps[s] = M.new_step() end
      M.tracks[t] = tr
    end
    M.lrot, M.lswing = {}, {}
    -- a plain starting groove, so PLAY makes sense right away
    local function on(t, list, vel)
      for _, s in ipairs(list) do
        M.tracks[t].steps[s].on = true
        M.tracks[t].steps[s].vel = vel or 2
      end
    end
    on(M.KICK, {1, 5, 9, 13})
    on(M.SNARE, {5, 13}, 3)
    on(M.CHH, {1, 3, 5, 7, 9, 11, 13})
    on(M.OHH, {15})
  end

  function M.step(t, s)
    t, s = t or M.sel_t, s or M.sel_s
    return M.tracks[t].steps[M.src(t, s)]
  end

  -- true while encoder edits go to the step instead of the track
  function M.locking()
    return M.plock or M.held ~= nil
  end

  function M.clear_locks(t, s)
    M.step(t, s).locks = {}
    M.msg("locks cleared " .. M.names[t] .. " " .. s)
  end
end
