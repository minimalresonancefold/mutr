-- MUTR mutation: the written pattern is never touched. Mutations live in a
-- separate layer that HOME clears, FREEZE locks and KEEP writes down.
return function(M)
  function M.empty_layer()
    local l = {}
    for t = 1, M.NT do l[t] = {} end
    return l
  end

  M.layer = M.empty_layer()
  M.scenes = {}
  M.frozen = false
  local stamp = 0

  -- what will actually play on (t, s)
  function M.effective(t, s)
    local st = M.step(t, s)
    local l = M.layer[t][M.src(t, s)]
    if not l then
      return { on = st.on, vel = st.vel, ratchet = st.ratchet, micro = st.micro, cond = st.cond, written = st.on }
    end
    local on = st.on
    if l.on ~= nil then on = l.on end
    return { on = on, vel = l.vel or st.vel, ratchet = l.ratchet or st.ratchet,
      micro = l.micro or st.micro, cond = l.cond or st.cond, off = l.off, written = st.on, mutated = true }
  end

  local function anchored(t, s)
    return M.tracks[t].anchor and (s - 1) % 4 == 0 and M.step(t, s).on
  end

  function M.unmutate(t, s)
    M.layer[t][M.src(t, s)] = nil
  end

  local function edit(t, s)
    local k = M.src(t, s)
    local l = M.layer[t][k]
    if not l then l = {}; M.layer[t][k] = l end
    stamp = stamp + 1
    l.stamp = stamp
    return l
  end

  local function hits(t, filter)
    local list = {}
    for s = 1, M.tracks[t].len do
      if M.effective(t, s).on and (not filter or filter(s)) then list[#list + 1] = s end
    end
    return list
  end

  local function pick(list)
    if #list == 0 then return nil end
    return list[math.random(#list)]
  end

  local gestures = {}

  -- add a weak hit next to a hit
  function gestures.ghost(t, s)
    local len = M.tracks[t].len
    s = s or pick(hits(t))
    if not s then return false end
    for _, d in ipairs(math.random() < 0.5 and {-1, 1, -2, 2} or {1, -1, 2, -2}) do
      local n = M.wrap(s + d, 1, len)
      if not M.effective(t, n).on then
        local l = edit(t, n)
        l.on, l.vel, l.ratchet = true, 1, 1
        return true
      end
    end
    return false
  end

  -- move a hit by one step, or just push it late
  function gestures.drift(t, s)
    local len = M.tracks[t].len
    s = s or pick(hits(t, function(x) return not anchored(t, x) end))
    if not s or anchored(t, s) then return false end
    local e = M.effective(t, s)
    if not e.on then return false end
    if math.random() < 0.5 then
      edit(t, s).micro = math.random(8, 30) / 100
      return true
    end
    local n = M.wrap(s + (math.random() < 0.5 and -1 or 1), 1, len)
    if M.effective(t, n).on then return false end
    edit(t, s).on = false
    local l = edit(t, n)
    l.on, l.vel, l.ratchet = true, e.vel, 1
    return true
  end

  function gestures.ratchet(t, s)
    s = s or pick(hits(t))
    if not s or not M.effective(t, s).on then return false end
    local r = math.random()
    edit(t, s).ratchet = r < 0.6 and 2 or (r < 0.85 and 3 or 4)
    return true
  end

  function gestures.thin(t, s)
    s = s or pick(hits(t, function(x) return not anchored(t, x) end))
    if not s or anchored(t, s) or not M.effective(t, s).on then return false end
    edit(t, s).on = false
    return true
  end

  -- trade one step between two instruments
  function gestures.swap(t, s)
    s = s or pick(hits(t))
    if not s then return false end
    local u = math.random(1, M.NT - 1)
    if u >= t then u = u + 1 end
    if s > M.tracks[u].len or anchored(t, s) or anchored(u, s) then return false end
    local a, b = M.effective(t, s), M.effective(u, s)
    if a.on == b.on then return false end
    local la, lb = edit(t, s), edit(u, s)
    la.on, lb.on = b.on, a.on
    if b.on then la.vel = b.vel end
    if a.on then lb.vel = a.vel end
    return true
  end

  -- MUTA's parameter mutation, on the drum's sound
  function gestures.timbre(t, s, scale)
    s = s or pick(hits(t))
    if not s then return false end
    scale = scale or 1
    local l = edit(t, s)
    l.off = l.off or {}
    local function nudge(k, amt, lim)
      l.off[k] = math.floor(M.clamp((l.off[k] or 0) + (math.random() * 2 - 1) * amt * scale, -lim, lim) + 0.5)
    end
    nudge("decay", 18, 35)
    nudge("snap", 20, 40)
    nudge("color", 25, 50)
    nudge("fold", 10, 30)
    if t ~= M.BASS then nudge("tune", 3, 7) end
    return true
  end

  -- a hit starts playing only on some cycles
  function gestures.cond(t, s)
    s = s or pick(hits(t, function(x) return not anchored(t, x) end))
    if not s or anchored(t, s) or not M.effective(t, s).on then return false end
    local names = {"1:2", "2:2", "3:4", "4:4", "1:3", "!fill", "prev"}
    edit(t, s).cond = M.cond_index(names[math.random(#names)])
    return true
  end

  -- the whole track slides by a step (anchored tracks stay put)
  function gestures.rotate(t)
    if M.tracks[t].anchor then return false end
    local r = M.clamp((M.lrot[t] or 0) + (math.random() < 0.5 and -1 or 1), -2, 2)
    M.lrot[t] = r ~= 0 and r or nil
    return true
  end

  function gestures.swing(t)
    M.lswing[t] = math.random(53, 66)
    return true
  end

  local weights = { {"ghost", 1}, {"drift", 1}, {"ratchet", 1}, {"thin", 1}, {"swap", 0.6},
    {"timbre", 1}, {"cond", 0.8}, {"rotate", 0.3}, {"swing", 0.3} }
  local track_wide = { rotate = true, swing = true }

  local function pick_kind()
    local total = 0
    for _, w in ipairs(weights) do
      if params:get("g_" .. w[1]) == 2 then total = total + w[2] end
    end
    if total == 0 then return nil end
    local r = math.random() * total
    for _, w in ipairs(weights) do
      if params:get("g_" .. w[1]) == 2 then
        r = r - w[2]
        if r <= 0 then return w[1] end
      end
    end
  end

  local function entries()
    local list = {}
    for t = 1, M.NT do
      for s, l in pairs(M.layer[t]) do list[#list + 1] = {t = t, s = s, stamp = l.stamp or 0} end
    end
    table.sort(list, function(a, b) return a.stamp < b.stamp end)
    return list
  end

  -- AMOUNT also limits how far the pattern may wander: oldest changes return home
  function M.mutation_cap()
    return math.max(2, math.ceil(params:get("amount") / 100 * 30))
  end

  function M.mutation_amount()
    return M.clamp(#entries() / 30, 0, 1)
  end

  local function enforce_cap()
    local list = entries()
    for i = 1, #list - M.mutation_cap() do
      M.layer[list[i].t][list[i].s] = nil
    end
  end

  -- MUTA propagation: a mutation can contaminate neighbouring steps and tracks
  local function propagate(t, s, kind)
    if track_wide[kind] then return end
    local spread = params:get("prop_spread")
    if spread <= 0 then return end
    local mode = params:get("prop_mode")
    local decay = params:get("prop_decay") / 100
    local chance = params:get("prop_chance") / 100
    local function contaminate(tt, ss, p)
      if math.random() >= p then return end
      tt = M.wrap(tt, 1, M.NT)
      ss = M.wrap(ss, 1, M.tracks[tt].len)
      if M.effective(tt, ss).on then
        -- timbre spreads as it is; rhythm gestures spread only to existing hits
        gestures[kind](tt, ss)
      end
    end
    for d = 1, spread do
      local p = chance * decay ^ (d - 1)
      if mode == 1 then      -- LINEAR
        contaminate(t, s - d, decay ^ (d - 1)); contaminate(t, s + d, decay ^ (d - 1))
      elseif mode == 2 then  -- ORGANIC
        contaminate(t, s - d, p); contaminate(t, s + d, p)
      elseif mode == 3 then  -- FUNGAL: same step, neighbouring tracks
        contaminate(t - d, s, p); contaminate(t + d, s, p)
      else                   -- VIRAL
        for _ = 1, 2 do contaminate(math.random(M.NT), s + math.random(-spread, spread), p) end
      end
    end
  end

  function M.mutate(t, s)
    local kind = pick_kind()
    if not kind then return false end
    if not gestures[kind](t, s) then return false end
    if s then propagate(t, s, kind) end
    enforce_cap()
    M.dirty = true
    return true
  end
  M.gestures = gestures

  -- once per track cycle
  function M.evolve(t)
    if M.frozen then return end
    local amount = params:get("amount") / 100
    if amount <= 0 then return end
    local n = math.floor(amount * 1.5 + math.random())
    for _ = 1, n do
      local s = math.random(M.tracks[t].len)
      -- aim at the gesture's own choice; the random step only seeds propagation
      if M.mutate(t, nil) then propagate(t, s, "timbre") end
    end
    if math.random() < 0.2 then M.lrot[t] = nil end
    if math.random() < 0.2 then M.lswing[t] = nil end
    -- breathing: now and then something goes back home
    if math.random() < 0.3 then
      local list = entries()
      if #list > 0 then
        local e = list[math.random(#list)]
        M.layer[e.t][e.s] = nil
      end
    end
    enforce_cap()
  end

  function M.mutate_now()
    local done = 0
    for _ = 1, 8 do
      local t = math.random(M.NT)
      if M.mutate(t, nil) then done = done + 1 end
      if done >= 3 then break end
    end
    M.msg("mutate")
  end

  function M.home()
    M.layer = M.empty_layer()
    M.lrot, M.lswing = {}, {}
    M.msg("HOME")
  end

  function M.freeze()
    M.frozen = not M.frozen
    M.msg(M.frozen and "FREEZE on" or "FREEZE off")
  end

  -- adopt the current variation as the written pattern
  function M.keep()
    for t = 1, M.NT do
      for s, l in pairs(M.layer[t]) do
        local st = M.tracks[t].steps[s]
        if l.on ~= nil then st.on = l.on end
        if l.vel then st.vel = l.vel end
        if l.ratchet then st.ratchet = l.ratchet end
        if l.micro then st.micro = l.micro end
        if l.cond then st.cond = l.cond end
        for k, v in pairs(l.off or {}) do
          local r = M.meta[k]
          st.locks[k] = M.clamp((st.locks[k] or M.p(k, t)) + v, r[1], r[2])
        end
      end
    end
    for t = 1, M.NT do
      local tr = M.tracks[t]
      tr.rot = ((tr.rot or 0) + (M.lrot[t] or 0)) % tr.len
      if M.lswing[t] then tr.swing = M.lswing[t] end
    end
    M.layer = M.empty_layer()
    M.lrot, M.lswing = {}, {}
    M.msg("KEEP")
  end

  function M.scene_save(i)
    M.scenes[i] = M.snapshot()
    M.msg("scene " .. i .. " saved")
  end

  function M.scene_recall(i)
    local sc = M.scenes[i]
    if not sc then M.msg("scene " .. i .. " empty"); return end
    M.restore(sc)
    M.msg("scene " .. i)
  end
end
