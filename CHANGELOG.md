# Changelog

## 2.4.2
- Link: K2 / grid PLAY did nothing when the source was Link and `link start/stop sync` was off (the order went to the Link session, but no start/stop callback came back). Now: play locally when sync is off, go through the session when it is on, with a 0.3 s local fallback if the callback is missing.
- Warning when the source is Link and start/stop sync is off. `link start/stop` and `link quantum` added to the CLOCK page.

## 2.4.1
- Audio recording is now armed: switched on while stopped, the take starts with play (no silence before the first sound). Switched on while playing, it starts at once. Disarming before play leaves no file.

## 2.4.0
- Master audio recording to `dust/audio/mutr/mutr-YYYYMMDD-HHMMSS.wav` (24-bit stereo): `record audio` on the OUT page / params, or grid keys 15 + 16. REC timer on screen.

## 2.3.3
- Master: new `limiter dose` (0-100, MASTER page / params). 0 = limiter off (only a full-scale safety clip remains), 100 = full limiting, in between = parallel mix. The old `limiter` line is now `ceiling`.
- Limiter look-ahead raised from 5 ms to 8 ms (less grinding on low kicks); the final hard clip at the ceiling is replaced by a full-scale safety clip.

## 2.3.2
- Fix: the preset browser now scans the norns PSET folder (`dust/data/mutr/`), so existing presets show up.

## 2.3.1
- Grid: preset browser. Press row-8 keys 14 + 15 together; rows 1-7 show PSET slots 1-112. Tap loads (queued to the next bar while playing), hold saves.
- Docs: user guides (FR/EN) and README updated.

## 2.3.0
- Strains (sound sets), new GEN styles, row-7 control strips, mute strip (hold key 15), K1+E3 mute, arc button for the next group of 4 lines.
