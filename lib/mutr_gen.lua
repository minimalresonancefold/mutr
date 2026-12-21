-- MUTR generator: random patterns that stay musical.
-- Each style gives every drum a weight per step:
--   X = core hit (always)   x = likely   o = sometimes   . = rare   - = never
return function(M)
  -- names follow the organism: PULSE four on the floor, SWARM driving, FISSION broken,
  -- TORPOR slow swing, GALVANIC electro, DORMANT sparse, NERVE machine clicks,
  -- CHIMERA uneven loop lengths, FRAGMENT scattered bursts
  M.style_names = {"PULSE", "SWARM", "FISSION", "TORPOR", "GALVANIC", "DORMANT", "NERVE", "CHIMERA", "FRAGMENT"}

  --             1...5...9...13..
  local styles = {
    { swing = 54, -- PULSE
      {"X...X...X...X..."}, {"----X..-----X..o"}, {"o.x.o.x.o.x.o.xo"},
      {"--X---X---X---X-"}, {".o.-.x.o..o-.x.o"}, {"-.X--.x.-.X--ox."} },
    { swing = 50, -- SWARM
      {"X...X...X...X..."}, {"----x--.----x..."}, {"xoxoxoxoxoxoxoxo"},
      {"--x---x---x---x-"}, {"...o..x....o..x."}, {"-.xx-.xx-.xx-.xx"} },
    { swing = 52, -- FISSION
      {"X.o.....x.X..o.."}, {"----X..o.o..X..o"}, {"x.x.x.x.x.x.x.x."},
      {".......o......x."}, {"..o......o....o."}, {"X.-....ox.x...o."} },
    { swing = 58, -- TORPOR
      {"X......x..x..o.."}, {"----X.......X..."}, {"x.xox.x.x.xox.xo"},
      {"..............o."}, {".........o.....o"}, {"X......x..x....."} },
    { swing = 50, -- GALVANIC
      {"X.....x...X..o.."}, {"----X.......X..."}, {"x.x.x.xox.x.x.x."},
      {"......x.......o."}, {"..x..o....x..o.."}, {"X..x..o...x..x.."} },
    { swing = 50, -- DORMANT
      {"X.......X......."}, {"----o.......x..."}, {"..x...x...x...x."},
      {"-------------.o-"}, {".....o.....o...."}, {"X.........o....."} },
    { swing = 50, -- NERVE
      {"X...X...X...X..."}, {"--------X------o"}, {"XxoxXxoxXxoxXxox"},
      {"--o---------o---"}, {"X..o..X..o..X..o"}, {"X.x...x.X.x...x."} },
    { swing = 50, ratchet = 0.25, lens = {16, 14, 15, 11, 13, 12}, -- CHIMERA
      {"X..o..x...o.x..."}, {"----X..o.o..x..o"}, {"xx.ox.xxo.x.xo.x"},
      {".....o....o....."}, {"o.x..o.x..o.x.o."}, {"X..x.o...x.o..x."} },
    { swing = 50, ratchet = 0.45, -- FRAGMENT
      {"X....oo..x...o.."}, {"---oX..o...oX.oo"}, {"o.xoo.ox.oox.o.o"},
      {"...o.....o....o."}, {".o..o.x..o.o..o."}, {"X...o..o..x....."} },
  }
  local weight = { X = 1, x = 0.7, o = 0.35, ["."] = 0.1, ["-"] = 0 }

  local function choose(list) return list[math.random(#list)] end

  local function fifth_degree()
    local scale = M.scales[params:get("scale")]
    for i, semi in ipairs(scale) do if semi == 7 then return i - 1 end end
    return math.floor(#scale / 2)
  end

  local function make_track(t, style, density, complexity, so_far)
    local pattern = style[t][1]
    local old = M.tracks[t]
    local tr = { len = 16, anchor = old.anchor, rot = 0, swing = 0, euclid = old.euclid, steps = {} }
    local n = #M.scales[params:get("scale")]
    for s = 1, M.NS do
      local st = M.new_step()
      local ch = pattern:sub(s, s)
      local core = ch == "X"
      local p = core and 1 or weight[ch] * density * 2
      st.on = math.random() < p
      -- rules that keep it playable
      if st.on and t == M.CHH and so_far[M.OHH] and so_far[M.OHH].steps[s].on then st.on = false end
      if st.on and t == M.OHH and so_far[M.CHH] then so_far[M.CHH].steps[s].on = false end
      if st.on and t == M.BASS and not core and s ~= 1 and so_far[M.KICK].steps[s].on
          and math.random() < 0.5 then st.on = false end
      if st.on then
        local beat = (s - 1) % 4 == 0
        if core then st.vel = (t == M.SNARE) and 3 or (beat and 3 or 2)
        elseif t == M.SNARE or t == M.KICK then st.vel = 1          -- ghost notes
        elseif t == M.CHH then st.vel = beat and 3 or ((s % 2 == 0) and 1 or 2)
        else st.vel = choose({1, 2, 2}) end
        if not core then
          if (t == M.CHH or t == M.PERC or t == M.SNARE) and math.random() < complexity * 0.2 + (style.ratchet or 0) then
            st.ratchet = math.random() < 0.7 and 2 or choose({3, 4})
          end
          if math.random() < complexity * 0.4 then
            st.cond = M.cond_index(choose({"1:2", "2:2", "4:4", "3:4", "!fill"}))
          elseif math.random() < complexity * 0.3 then
            st.prob = choose({50, 70, 85})
          end
        end
        if t == M.BASS then
          if s == 1 then st.deg = 0
          else st.deg = choose({0, 0, 0, 0, fifth_degree(), n, -1, 2}) end
        end
      end
      tr.steps[s] = st
    end
    -- never leave a track that should play completely silent
    if (t == M.KICK or t == M.BASS) and not tr.steps[1].on then
      tr.steps[1].on, tr.steps[1].vel = true, 3
    end
    -- polyrhythm: at high complexity the small percussion can loop shorter
    if (t == M.PERC or t == M.CHH) and complexity > 0.6 and math.random() < 0.4 then
      tr.len = choose({12, 14})
    end
    if style.lens then tr.len = style.lens[t] end      -- loops that drift apart
    return tr
  end

  function M.snapshot()
    return { tracks = M.copy(M.tracks), layer = M.copy(M.layer), lrot = M.copy(M.lrot),
      lswing = M.copy(M.lswing) }
  end

  function M.restore(snap)
    M.tracks, M.layer = M.copy(snap.tracks), M.copy(snap.layer)
    M.lrot, M.lswing = M.copy(snap.lrot or {}), M.copy(snap.lswing or {})
    M.dirty = true
  end

  -- target: a track number, or nil for the whole kit
  function M.generate(target)
    local style = styles[params:get("gen_style")]
    local density = params:get("gen_density") / 100
    local complexity = params:get("gen_complex") / 100
    M.undo_snap = M.snapshot()
    local built = {}
    if target then
      built[M.KICK] = M.tracks[M.KICK]
      if target == M.OHH then built[M.CHH] = M.tracks[M.CHH] end
      if target == M.CHH then built[M.OHH] = M.tracks[M.OHH] end
    end
    for t = 1, M.NT do
      if not target or t == target then
        built[t] = make_track(t, style, density, complexity, built)
      end
    end
    for t = 1, M.NT do
      if built[t] then M.tracks[t] = built[t] end
      if not target or t == target then
        M.layer[t], M.lrot[t], M.lswing[t] = {}, nil, nil
      end
    end
    if not target then params:set("swing", style.swing) end
    M.msg("random " .. (target and M.names[target] or M.style_names[params:get("gen_style")]))
  end

  -- one level; calling it again brings the random pattern back
  function M.undo()
    if not M.undo_snap then M.msg("nothing to undo"); return end
    local now = M.snapshot()
    M.restore(M.undo_snap)
    M.undo_snap = now
    M.msg("undo")
  end
end
