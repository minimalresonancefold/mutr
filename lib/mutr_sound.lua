-- MUTR voices: turn a step into one engine trigger
return function(M)
  local function hz(note) return 440 * 2 ^ ((note - 69) / 12) end

  function M.bass_note(st, tune)
    local scale = M.scales[params:get("scale")]
    local deg = (st.locks.deg or st.deg or 0)
    local oct = math.floor(deg / #scale)
    return params:get("root") + oct * 12 + scale[(deg % #scale) + 1] + (tune or 0)
  end

  -- value of one sound key for a step: P-lock, else track value + mutation offset
  function M.value(t, key, st, off)
    local v = st.locks[key]
    if v == nil then
      v = M.p(key, t)
      if off and off[key] then
        local r = M.meta[key]
        v = M.clamp(v + off[key], r[1], r[2])
      end
    end
    return v
  end

  -- eff: {vel, off}. Returns the note (MIDI number) and the decay in seconds.
  function M.fire(t, st, eff)
    local vel = eff.vel or 2
    local off = eff.off
    local eng = M.value(t, "engine", st, off)
    local tune = M.value(t, "tune", st, off)
    local knob = M.value(t, "decay", st, off)
    local range = M.decay_range[t]
    local decay = range[1] * (range[2] / range[1]) ^ (knob / 100)
    local snap = M.value(t, "snap", st, off) / 100
    if vel == 1 then decay = decay * 0.6 end
    if vel == 3 then snap = math.min(1, snap + 0.15) end

    local note, freq
    if t == M.BASS then
      note = M.bass_note(st, tune)
      freq = hz(note)
    else
      note = params:get("note_" .. t)
      freq = M.base_hz[t] * 2 ^ (tune / 12)
    end

    local dest = params:get("out_dest")
    if dest == 1 or dest == 2 or dest == 3 or dest == 7 then
      local level = M.value(t, "level", st, off) / 100
      local amp = level * M.vel_gain[vel] * M.inst_gain[t]
      local color = M.value(t, "color", st, off) / 100
      local full = 0
      local rate = 2 ^ (tune / 12)
      if eng == 3 then
        -- bass samples are tuned to C2 and follow the notes
        if t == M.BASS then rate = freq / hz(36) end
        -- sample: decay 100 plays the whole file
        if knob >= 100 then full = 1 end
        decay = 0.02 + (knob / 100) ^ 2 * 3
      end
      M.send_eq(t, st.locks)
      if t == M.CHH then engine.choke(M.OHH) end
      engine.trig(t, eng, t, freq, amp, decay, snap, color,
        M.value(t, "fold", st, off) / 100,
        M.value(t, "pan", st, off) / 100,
        M.value(t, "dly", st, off) / 100,
        M.value(t, "rvb", st, off) / 100,
        M.value(t, "model", st, off),
        M.value(t, "start", st, off) / 100,
        rate, full)
    end
    return note, decay
  end
end
