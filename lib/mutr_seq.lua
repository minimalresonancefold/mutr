-- MUTR sequencer: clock, Euclid transformer (from MUTA), ratchets, swing
return function(M)
  local token = 0   -- cancels pending delayed hits on stop

  local function step_beats()
    return ({0.5, 0.25, 0.125})[params:get("division")]
  end

  local function fill_candidate(t, s, eu)
    local len = M.tracks[t].len
    local rank, count = 0, 0
    for i = 1, len do
      if not M.effective(t, i).on and M.euclid.base_hit(i, eu) then
        count = count + 1
        if i <= s then rank = rank + 1 end
      end
    end
    return M.euclid.density_pick(rank, count, eu.add or 0.25)
  end

  local function previous_hit(t, s)
    local len = M.tracks[t].len
    for d = 1, len do
      local src = M.wrap(s - d, 1, len)
      if M.effective(t, src).on then return src end
    end
    return s
  end

  local function shift_source(t, out, eu)
    local len = M.tracks[t].len
    local active = {}
    for i = 1, len do if M.effective(t, i).on then active[#active + 1] = i end end
    for rank, src in ipairs(active) do
      local target = src
      if M.euclid.density_pick(rank, #active, eu.morph or 0) then
        target = M.euclid.nearest_hit(src, eu, len)
      end
      if target == out then return src end
    end
    return nil
  end

  -- which step (if any) sounds at position s, after Euclid
  function M.resolve(t, s)
    local e = M.effective(t, s)
    local eu = M.euclid.ensure(M.tracks[t].euclid)
    if not eu.enabled then return e.on and s or nil, 1 end
    if eu.mode == 1 then       -- MASK
      return (e.on and M.euclid.base_hit(s, eu)) and s or nil, 1
    elseif eu.mode == 2 then   -- FILL
      if e.on then return s, 1 end
      if fill_candidate(t, s, eu) then return previous_hit(t, s), 0.82 end
      return nil, 1
    elseif eu.mode == 3 then   -- SHIFT
      return shift_source(t, s, eu), 1
    else                       -- ORBIT
      if not e.on then return nil, 1 end
      if M.euclid.base_hit(s, eu) then return s, 1 end
      local rank, count = 0, 0
      for i = 1, M.tracks[t].len do
        if M.effective(t, i).on then
          count = count + 1
          if i <= s then rank = rank + 1 end
        end
      end
      return (not M.euclid.density_pick(rank, count, eu.morph or 1)) and s or nil, 1
    end
  end

  local function hit(t, src, vel, off)
    local st = M.step(t, src)
    local note, decay = M.fire(t, st, { vel = vel, off = off })
    M.flash[t] = M.vel_gain[vel]
    M.output(t, vel, note, math.min(decay, clock.get_beat_sec() * step_beats() * 0.9))
  end

  M.last_cond = {}
  local function condition(t, index)
    local c = M.conds[index or 1] or M.conds[1]
    if c.name == "always" then return true end
    if c.name == "prev" then return M.last_cond[t] == true end
    if c.name == "!prev" then return M.last_cond[t] ~= true end
    local ok
    if c.name == "fill" then ok = M.fill
    elseif c.name == "!fill" then ok = not M.fill
    else ok = M.cycle[t] % c.b == c.a - 1 end
    M.last_cond[t] = ok
    return ok
  end

  local function trigger(t, pos)
    local tr = M.tracks[t]
    if M.p("mute", t) == 2 then return end
    local src, scale = M.resolve(t, pos)
    local vel, ratchet, micro, off

    if src then
      local st = M.step(t, src)
      local e = M.effective(t, src)
      if not condition(t, e.cond) then return end
      local prob = st.prob / 100
      if M.cv_density then prob = prob * (0.12 + 0.88 * M.cv_density) end
      if math.random() > prob then return end
      vel, ratchet, micro, off = e.vel, e.ratchet, e.micro, e.off
      if scale < 1 then vel = 1 end
    end

    -- FILL (momentary): extra rolls and ghosts in the last quarter
    if M.fill and pos > tr.len * 3 / 4 then
      if src then
        ratchet = math.max(ratchet, 2)
      elseif (t == M.SNARE or t == M.PERC or t == M.CHH) and math.random() < 0.5 then
        src, vel, ratchet, micro = pos, (pos == tr.len) and 2 or 1, 1, 0
      end
    end
    if not src then return end

    local dur = clock.get_beat_sec() * step_beats()
    local delay = (micro or 0) * dur
    local swing = M.lswing[t] or ((tr.swing or 0) > 0 and tr.swing) or params:get("swing")
    if M.tick % 2 == 1 then delay = delay + (swing - 50) / 50 * dur end

    if delay <= 0 and ratchet <= 1 then
      hit(t, src, vel, off)
    else
      local mine = token
      clock.run(function()
        if delay > 0 then clock.sleep(delay) end
        for i = 1, ratchet do
          if mine ~= token then return end
          -- a roll fades in slightly towards the last hit
          hit(t, src, (i < ratchet and vel > 1) and vel - 1 or vel, off)
          if i < ratchet then clock.sleep(dur / ratchet) end
        end
      end)
    end

    local st = M.step(t, src)
    if not M.frozen and st.mut > 0 and math.random() * 100 < st.mut then
      M.mutate(t, src)
    end
  end

  function M.run_column()
    if not M.playing then return end
    if M.pending_preset and M.tick % 16 == 0 and M.apply_preset then M.apply_preset() end
    for t = 1, M.NT do
      local ok, err = pcall(function()
        local len = M.tracks[t].len
        local pos = M.tick % len + 1
        if pos == 1 and M.tick > 0 then
          M.cycle[t] = M.cycle[t] + 1
          local eu = M.euclid.ensure(M.tracks[t].euclid)
          if eu.enabled then M.tracks[t].euclid = M.euclid.advance_cycle(eu) end
          M.evolve(t)
        end
        M.shown[t] = pos
        trigger(t, pos)
      end)
      if not ok then
        print("MUTR SEQ ERROR track " .. t .. ": " .. tostring(err))
        M.msg("seq error, see maiden")
      end
    end
    M.tick = M.tick + 1
    M.dirty = true
  end

  function M.seq_loop()
    while true do
      clock.sync(step_beats())
      local bpm = clock.get_beat_sec()
      if bpm ~= M.last_beat_sec then
        M.last_beat_sec = bpm
        M.send_delay()
      end
      M.run_column()
    end
  end

  function M.start()
    M.tick = 0
    M.cycle = {0, 0, 0, 0, 0, 0}
    M.last_cond = {}
    for t = 1, M.NT do
      local eu = M.tracks[t].euclid
      eu.cycle = 0
    end
    M.playing = true
    if M.rec_armed and M.rec_go then M.rec_go() end   -- armed recording starts with the sound
    M.dirty = true
  end

  function M.stop()
    token = token + 1
    M.playing = false
    M.shown = {}
    if M.all_notes_off then M.all_notes_off() end
    M.dirty = true
  end

  function M.toggle_play()
    if M.playing then M.stop() else M.start() end
  end

  -- Ableton Link: norns only calls clock.transport.start/stop (from or to the Link session)
  -- when the system param "link start/stop sync" is enabled.
  function M.link_sync_on()
    local ok, v = pcall(params.get, params, "link_start_stop_sync")
    return ok and v == 2
  end

  -- K2 / grid PLAY. With Link and sync on, the order goes through the session (so Live follows);
  -- if the callback does not come back, play locally. With sync off, play locally.
  function M.transport_toggle()
    local want = not M.playing
    if params:get("clock_source") == 3 and clock.link and M.link_sync_on() then
      if want then clock.link.start() else clock.link.stop() end
      clock.run(function()
        clock.sleep(0.3)
        if M.playing ~= want then
          if want then M.start() else M.stop() end
        end
      end)
    else
      M.toggle_play()
    end
  end

  -- warn once when Link is the source but start/stop sync is off (Live's Play would be ignored)
  function M.link_check()
    local src = params:get("clock_source")
    local ok, sync = pcall(params.get, params, "link_start_stop_sync")
    local key = src .. ":" .. tostring(ok and sync or "-")
    if key ~= M.link_key then
      M.link_key = key
      if src == 3 and ok and sync == 1 then
        M.msg("LINK: start/stop sync is OFF (CLOCK page)", 3)
      end
    end
  end
end
