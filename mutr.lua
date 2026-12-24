-- MUTR
-- v2.3.0
-- a self-evolving drum organism
-- (MUTA, the drum variant)
--
-- K2 play/stop   K3 step on/off
-- E1 page  E2 select  E3 value
-- K1+E1 track  K1+E2 step
-- K1+K3 P-lock  K1+K2 clear lock

engine.name = "Mutr"

local M = { version = "2.4.2" }
M.euclid = include("lib/mutr_euclid")
for _, name in ipairs({"state", "params", "sound", "io", "mutate", "seq", "gen", "ui", "screen", "grid"}) do
  include("lib/mutr_" .. name)(M)
end

function key(n, z) M.key(n, z) end
function enc(n, d) M.enc(n, d) end
function redraw() M.redraw() end

function init()
  math.randomseed(os.time())
  util.make_dir(M.data_dir)
  M.init_pattern()
  M.add_params()
  M.io_init()
  params:bang()
  M.ready = true
  M.grid_init()

  clock.transport.start = function() M.start() end
  clock.transport.stop = function() M.stop() end
  M.clock_id = clock.run(M.seq_loop)

  M.redraw_metro = metro.init(function()
    M.link_check()
    if M.dirty or M.playing or M.recording or M.rec_armed or M.msg_until >= util.time() - 0.2 then
      M.dirty = false
      redraw()
      M.grid_redraw()
      M.arc_redraw()
    end
  end, 1 / 15, -1)
  M.redraw_metro:start()
end

-- record the final master to dust/audio/mutr/mutr-YYYYMMDD-HHMMSS.wav (24 bit stereo).
-- Switching it on ARMS the recorder; the take starts when playback starts (or at once if playing).
function M.rec_go()
  if not M.rec_armed then return end
  engine.rec_go()
  M.rec_armed, M.recording, M.rec_t0 = false, true, util.time()
  M.msg("REC started")
  M.dirty = true
end

function M.rec_set(on)
  if on and not M.recording and not M.rec_armed then
    if util.time() < (M.rec_free_at or 0) then
      params:set("rec_audio", 0, true)
      M.msg("REC closing, retry in 2 s")
      return
    end
    local dir = _path.audio .. "mutr/"
    util.make_dir(dir)
    local file = dir .. os.date("mutr-%Y%m%d-%H%M%S") .. ".wav"
    engine.rec_arm(file)
    M.rec_armed, M.rec_file = true, file
    clock.run(function()
      clock.sleep(1.5)
      if (M.rec_armed or M.recording) and M.rec_file == file and not util.file_exists(file) then
        M.rec_armed, M.recording = false, false
        params:set("rec_audio", 0, true)
        M.msg("REC failed (no file)")
      end
    end)
    if M.playing then M.rec_go() else M.msg("REC armed: press play") end
  elseif not on and M.recording then
    engine.rec_stop()
    M.recording = false
    M.rec_free_at = util.time() + 1.6
    M.msg("REC saved: " .. (M.rec_file or ""):match("[^/]+$"))
  elseif not on and M.rec_armed then
    local file = M.rec_file
    engine.rec_stop()
    M.rec_armed = false
    M.rec_free_at = util.time() + 1.6
    M.msg("REC disarmed")
    clock.run(function() clock.sleep(1.7); os.remove(file) end)   -- nothing was recorded: drop the empty file
  end
  M.dirty = true
end

function cleanup()
  if M.recording or M.rec_armed then engine.rec_stop(); M.recording, M.rec_armed = false, false end
  M.stop()
  if M.clock_id then clock.cancel(M.clock_id) end
  if M.redraw_metro then M.redraw_metro:stop() end
  M.grid_clear()
end
