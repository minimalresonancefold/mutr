-- MUTR outputs: MIDI and crow (matrix of 4 assignable outputs)
return function(M)
  local m = nil
  local active = {}   -- notes waiting for their note off

  function M.io_connect(dev)
    m = midi.connect(dev)
  end

  function M.io_crow_input(mode)
    if not crow then return end
    local ok = pcall(function()
      if mode == 2 or mode == 3 then
        crow.input[2].stream = function(v)
          if mode == 2 then params:set("amount", math.floor(M.clamp(v / 5, 0, 1) * 100))
          else M.cv_density = M.clamp(v / 5, 0, 1) end
        end
        crow.input[2].mode("stream", 0.05)
      elseif mode == 4 or mode == 5 then
        crow.input[2].change = function()
          if mode == 4 then M.mutate_now() else M.home() end
        end
        crow.input[2].mode("change", 2.0, 0.25, "rising")
      else
        crow.input[2].mode("none")
      end
    end)
    if mode ~= 3 then M.cv_density = nil end
    if not ok then print("MUTR: crow input unavailable") end
  end

  function M.io_init()
    M.io_connect(1)
  end

  function M.output(t, vel, note, dur)
    local dest = params:get("out_dest")
    if (dest == 2 or dest == 4 or dest == 6 or dest == 7) and m then
      local ch = params:get(t == M.BASS and "midi_bass_ch" or "midi_ch")
      local velocity = ({45, 95, 127})[vel]
      local id = ch * 128 + note
      active[id] = (active[id] or 0) + 1
      local mine = active[id]
      m:note_on(note, velocity, ch)
      clock.run(function()
        clock.sleep(math.max(0.01, dur))
        if active[id] == mine then m:note_off(note, 0, ch) end
      end)
    end
    if (dest == 3 or dest == 5 or dest == 6 or dest == 7) and crow then
      pcall(function()
        for i = 1, 4 do
          local mode, trk = params:get("crow_mode_" .. i), params:get("crow_trk_" .. i)
          if trk == 0 or trk == t then
            local o = crow.output[i]
            if mode == 2 then o.action = "pulse(0.008,5)"; o()
            elseif mode == 3 then o.action = "pulse(" .. string.format("%.3f", math.max(0.01, dur)) .. ",5)"; o()
            elseif mode == 4 then o.volts = vel / 3 * 5
            elseif mode == 5 then o.volts = (note - 60) / 12
            elseif mode == 6 then o.volts = M.mutation_amount() * 5
            end
          end
        end
      end)
    end
  end

  function M.all_notes_off()
    if not m then return end
    for id in pairs(active) do
      m:note_off(id % 128, 0, math.floor(id / 128))
    end
    active = {}
  end
end
