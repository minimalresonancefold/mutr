// Engine_Mutr : drum engine for MUTR 2
// 6 tracks. Each track is monophonic: FM voice, PLAITS (optional mi-UGens) or SAMPLE.
// voices -> track channel strip (EQ, pan, sends, duck) -> delay / reverb returns -> master
Engine_Mutr : CroneEngine {
	var voiceGroup, trackGroups, stripGroup, fxGroup, masterGroup;
	var trackBus, dlyBus, rvbBus, mixBus, recBus, recGroup, recBuf, recSynth, recReady;
	var strips, dlySynth, rvbSynth, masterSynth;
	var buffers, plaits, plaitsPaused, plaitsEnd, plaitsOK, idleTask;

	alloc {
		var server = Crone.server;
		var fmNames = ["mutrKick", "mutrSnare", "mutrHat", "mutrHat", "mutrPerc", "mutrBass"];
		var plaitsCls = 'MiPlaits'.asClass;

		voiceGroup = Group.new(server);
		stripGroup = Group.after(voiceGroup);
		fxGroup = Group.after(stripGroup);
		masterGroup = Group.after(fxGroup);
		trackGroups = Array.fill(6, { Group.new(voiceGroup, \addToTail) });
		trackBus = Array.fill(6, { Bus.audio(server, 1) });
		dlyBus = Bus.audio(server, 2);
		rvbBus = Bus.audio(server, 2);
		mixBus = Bus.audio(server, 2);
		recBus = Bus.audio(server, 2);
		recGroup = Group.after(masterGroup);
		buffers = Array.newClear(6);

		// ---------------- FM voices ----------------
		// freq (Hz), amp, decay (s), snap, color, fold : all 0..1 except freq/decay.
		// kill: fast fade and free (mono per track, choke).

		SynthDef(\mutrKick, {
			arg out = 0, freq = 52, amp = 0.5, decay = 0.4, snap = 0.5, color = 0.2, fold = 0, kill = 0;
			var env, pEnv, f, mod, sig, click, drive;
			env = EnvGen.ar(Env.perc(0.001, decay.max(0.02), 1, -5), doneAction: 2);
			env = env * EnvGen.ar(Env([1, 0], [0.006], releaseNode: 0), 1 - kill, doneAction: 2);
			pEnv = EnvGen.ar(Env.perc(0.0005, 0.02 + (snap * 0.07), 1, -6));
			f = freq * (1 + (pEnv * (1.5 + (snap * 5))));
			mod = SinOsc.ar(f * 1.5) * f * color * 4 * pEnv;
			sig = SinOsc.ar((f + mod).clip(20, 18000), 0.5pi * snap);
			click = HPF.ar(WhiteNoise.ar, 2500) * EnvGen.ar(Env.perc(0.0002, 0.006)) * snap * 0.5;
			drive = 1 + (color * 2) + (fold * 8);
			sig = (sig * drive).tanh / drive.tanh;
			sig = (sig * (1 - (fold * 0.5))) + ((sig * drive).fold2(1) * fold * 0.5);
			Out.ar(out, LeakDC.ar(sig + click) * env * amp);
		}).add;

		SynthDef(\mutrSnare, {
			arg out = 0, freq = 185, amp = 0.5, decay = 0.2, snap = 0.5, color = 0.5, fold = 0, kill = 0;
			var env, bodyEnv, pEnv, body, noise, sig, kenv;
			kenv = EnvGen.ar(Env([1, 0], [0.006], releaseNode: 0), 1 - kill, doneAction: 2);
			env = EnvGen.ar(Env.perc(0.001, decay.max(0.02), 1, -4), doneAction: 2);
			bodyEnv = EnvGen.ar(Env.perc(0.001, (decay * 0.55).max(0.02), 1, -4));
			pEnv = EnvGen.ar(Env.perc(0.0005, 0.025, 1, -6));
			body = SinOsc.ar(freq * (1 + (pEnv * snap * 1.5)) + (SinOsc.ar(freq * 1.62) * freq * (0.4 + (color * 3)) * pEnv));
			body = body + (SinOsc.ar(freq * 1.83) * 0.4);
			noise = BPF.ar(WhiteNoise.ar, 2000 + (color * 5000), 0.9) * 2;
			noise = noise + (HPF.ar(WhiteNoise.ar, 6000) * snap * 0.4);
			sig = (body * bodyEnv * (1 - (color * 0.6)) * 0.8) + (noise * env * (0.25 + (color * 0.75)));
			sig = (sig * (1 + (fold * 6))).fold2(1) * (1 - (fold * 0.3));
			Out.ar(out, LeakDC.ar(sig) * kenv * amp);
		}).add;

		SynthDef(\mutrHat, {
			arg out = 0, freq = 420, amp = 0.4, decay = 0.05, snap = 0.5, color = 0.5, fold = 0, kill = 0;
			var env, metal, noise, sig, kenv;
			kenv = EnvGen.ar(Env([1, 0], [0.008], releaseNode: 0), 1 - kill, doneAction: 2);
			env = EnvGen.ar(Env.perc(0.001, decay.max(0.01), 1, -4), doneAction: 2);
			metal = Mix.ar(Pulse.ar(freq * [1, 1.342, 1.2312, 1.6532, 1.9523, 2.1523], 0.5)) * 0.2;
			noise = WhiteNoise.ar(0.7);
			sig = XFade2.ar(metal, noise, (color * 2) - 1);
			sig = BPF.ar(sig, 9000, 0.7) * 1.6;
			sig = HPF.ar(sig, 4000 + (snap * 4000));
			sig = sig + (HPF.ar(WhiteNoise.ar, 8000) * EnvGen.ar(Env.perc(0.0002, 0.004)) * snap * 0.4);
			sig = (sig * (1 + (fold * 6))).fold2(1) * (1 - (fold * 0.3));
			Out.ar(out, sig * env * kenv * amp);
		}).add;

		SynthDef(\mutrPerc, {
			arg out = 0, freq = 130, amp = 0.5, decay = 0.25, snap = 0.5, color = 0.3, fold = 0, kill = 0;
			var env, pEnv, f, mod, sig, kenv;
			kenv = EnvGen.ar(Env([1, 0], [0.006], releaseNode: 0), 1 - kill, doneAction: 2);
			env = EnvGen.ar(Env.perc(0.001, decay.max(0.02), 1, -5), doneAction: 2);
			pEnv = EnvGen.ar(Env.perc(0.0005, 0.04, 1, -5));
			f = freq * (1 + (pEnv * snap * 1.2));
			// color moves from a tom to a metallic FM percussion
			mod = SinOsc.ar(f * (1.4 + (color * 2.1))) * f * color * 6 * (0.3 + (env * 0.7));
			sig = SinOsc.ar((f + mod).clip(20, 18000));
			sig = sig + (BPF.ar(WhiteNoise.ar, 3000, 0.5) * pEnv * snap * 0.4);
			sig = (sig * (1 + (fold * 6))).fold2(1) * (1 - (fold * 0.3));
			Out.ar(out, LeakDC.ar(sig) * env * kenv * amp);
		}).add;

		SynthDef(\mutrBass, {
			arg out = 0, freq = 65, amp = 0.5, decay = 0.3, snap = 0.3, color = 0.3, fold = 0, kill = 0;
			var env, fEnv, mod, sig, kenv;
			kenv = EnvGen.ar(Env([1, 0], [0.008], releaseNode: 0), 1 - kill, doneAction: 2);
			env = EnvGen.ar(Env([0, 1, 0.7, 0], [0.003, decay * 0.5, decay.max(0.03)], [-3, -3, -4]), doneAction: 2);
			fEnv = EnvGen.ar(Env.perc(0.001, 0.03 + (decay * 0.3), 1, -4));
			mod = SinOsc.ar(freq) * freq * (color * 5) * (0.25 + (fEnv * 0.75));
			sig = SinOsc.ar((freq + mod).clip(10, 18000)) + (SinOsc.ar(freq * 0.5) * 0.3);
			sig = RLPF.ar(sig, (freq * (3 + (color * 12) + (fEnv * snap * 20))).clip(60, 14000), 0.6);
			sig = (sig * (0.8 + (fold * 5))).tanh;
			Out.ar(out, LeakDC.ar(sig) * env * kenv * amp);
		}).add;

		// ---------------- SAMPLE voice ----------------
		SynthDef(\mutrSample, {
			arg out = 0, bufnum = 0, rate = 1, start = 0, amp = 0.5, decay = 1, full = 0,
				snap = 0, color = 1, fold = 0, kill = 0;
			var frames, len, env, sig, kenv, r, hold;
			kenv = EnvGen.ar(Env([1, 0], [0.006], releaseNode: 0), 1 - kill, doneAction: 2);
			frames = BufFrames.kr(bufnum);
			r = rate * BufRateScale.kr(bufnum);
			len = (frames * (1 - start)) / (BufSampleRate.kr(bufnum) * rate.max(0.01));
			hold = Select.kr(full > 0.5, [decay, len]);
			env = EnvGen.ar(Env([0, 1, 1, 0], [0.001, (hold * 0.3).max(0.002), (hold * 0.7).max(0.005)], [0, 0, -4]), doneAction: 2);
			sig = PlayBuf.ar(1, bufnum, r, 1, start * frames, 0, doneAction: 2);
			sig = sig * (1 + (snap * 2 * EnvGen.ar(Env.perc(0.001, 0.02))));
			sig = LPF.ar(sig, color.clip(0, 0.2).linexp(0, 0.2, 900, 19000).min(SampleRate.ir * 0.45));
			sig = (sig * (1 + (fold * 6))).fold2(1) * (1 - (fold * 0.3));
			Out.ar(out, sig * env * kenv * amp);
		}).add;

		// ---------------- channel strip ----------------
		SynthDef(\mutrStrip, {
			arg in = 0, mix = 0, dly = 0, rvb = 0, pan = 0, level = 1,
				dlySend = 0, rvbSend = 0, duck = 0, t_hit = 0,
				low = 0, lomid = 0, himid = 0, high = 0,
				lowX = 0.10, lomidX = 0.36, himidX = 0.64, highX = 0.90;
			var sig, lowF, loMidF, hiMidF, highF, duckEnv, st;
			sig = In.ar(in, 1);
			lowF = lowX.clip(0, 0.30).linexp(0, 0.30, 30, 300);
			loMidF = lomidX.clip(0.18, 0.52).linexp(0.18, 0.52, 100, 2000);
			hiMidF = himidX.clip(0.48, 0.82).linexp(0.48, 0.82, 500, 8000);
			highF = highX.clip(0.70, 1).linexp(0.70, 1, 2000, 16000);
			sig = BLowShelf.ar(sig, lowF, 0.85, (low.clip(-1, 0) * 24) + (low.clip(0, 1) * 12));
			sig = BPeakEQ.ar(sig, loMidF, 0.8, lomid.clip(-1, 1) * 15);
			sig = BPeakEQ.ar(sig, hiMidF, 0.8, himid.clip(-1, 1) * 15);
			sig = BHiShelf.ar(sig, highF, 0.85, (high.clip(-1, 0) * 24) + (high.clip(0, 1) * 12));
			duckEnv = EnvGen.ar(Env.perc(0.004, 0.18, 1, -3), t_hit);
			sig = sig * (1 - (duck.clip(0, 1) * duckEnv)) * Lag.kr(level, 0.02);
			st = Pan2.ar(sig, pan.clip(-1, 1));
			Out.ar(mix, st);
			Out.ar(dly, st * dlySend.clip(0, 1));
			Out.ar(rvb, st * rvbSend.clip(0, 1));
		}).add;

		SynthDef(\mutrDelay, {
			arg in = 0, out = 0, time = 0.375, feedback = 0.4, tone = 0.6, level = 0.8;
			var sig, fb, t;
			t = Lag.kr(time.clip(0.02, 2.0), 0.15);
			sig = In.ar(in, 2);
			fb = LocalIn.ar(2);
			fb = LPF.ar(HPF.ar(sig + (fb.reverse * feedback.clip(0, 0.92)), 120), tone.linexp(0, 1, 500, 12000));
			fb = DelayC.ar(fb, 2.0, (t - ControlDur.ir).max(0.001));
			LocalOut.ar(fb.softclip);
			Out.ar(out, fb * level);
		}).add;

		SynthDef(\mutrReverb, {
			arg in = 0, out = 0, size = 0.6, damp = 0.5, level = 0.8;
			var sig = In.ar(in, 2);
			sig = FreeVerb2.ar(sig[0], sig[1], 1, size.clip(0, 1), damp.clip(0, 1));
			Out.ar(out, HPF.ar(sig, 150) * level);
		}).add;

		SynthDef(\mutrMaster, {
			arg in = 0, out = 0, level = 0.8, comp = 0.4, threshold = 0.5, ratio = 0.35, ceiling = 0.95,
				crush = 0, fold = 0, instability = 0, dropout = 0, limit = 1, rec = 0;
			var sig, wet, bits, sr, gate, th, slope, amount, c, lim, ceil, look;
			sig = In.ar(in, 2);
			// DAMAGE
			bits = crush.linlin(0, 1, 32768, 12);
			sr = crush.linexp(0, 1, 40000, 1800);
			wet = Select.ar(crush > 0.001, [sig, (Latch.ar(sig, Impulse.ar(sr)) * bits).round / bits]);
			wet = (wet * (1 + (fold * 8))).fold2(1) * (1 / (1 + (fold * 3)));
			gate = Lag.kr(LFNoise0.kr(8 + (dropout * 35)).range(0, 1) > (dropout * 0.8), 0.008);
			wet = wet * gate;
			wet = DelayC.ar(wet, 0.02, 0.006 + (LFNoise2.kr(1.3 ! 2) * instability * 0.005));
			amount = (crush + fold + instability + dropout).clip(0, 1);
			sig = (sig * (1 - amount)) + (wet * amount);
			// dynamics
			th = threshold.linexp(0, 1, 0.05, 0.8);
			slope = ratio.linlin(0, 1, 0.9, 0.1);
			c = Compander.ar(sig, sig, th, 1, slope, 0.004, 0.12) * (1 + ((1 - th) * 0.8));
			sig = (sig * (1 - comp)) + (c * comp);
			sig = LeakDC.ar(sig);
			// LIMITER: look-ahead 8 ms (the old 5 ms window ground low kicks), dosed in parallel.
			// Limiter delays its signal by 2 x look, so the dry path gets the same delay.
			ceil = ceiling.clip(0.3, 0.98);
			look = 0.008;
			lim = Limiter.ar(sig, ceil, look);
			sig = (DelayN.ar(sig, 2 * look, 2 * look) * (1 - limit.clip(0, 1))) + (lim * limit.clip(0, 1));
			sig = sig.clip2(1);
			sig = sig * level.clip(0, 1);
			Out.ar(out, sig);
			Out.ar(rec, sig);   // private tap of the final master, for audio recording
		}).add;

		// disk recorder: DiskOut needs a power-of-two buffer
		SynthDef(\mutrRec, { arg bus = 0, buf = 0, mute = 0;
			DiskOut.ar(buf, In.ar(bus, 2) * Lag.kr(1 - mute, 0.005));
		}).add;

		// ---------------- PLAITS (optional) ----------------
		plaitsOK = false;
		if(plaitsCls.notNil, {
			try {
				SynthDef(\mutrPlaits, {
					arg out = 0, pitch = 36, model = 13, harm = 0.5, timbre = 0.5, morph = 0.5,
						amp = 0.5, decay = 0.3, fold = 0, t_trig = 0, kill = 0;
					var env, sound, sig;
					env = EnvGen.ar(Env([0, 1, 1, 0], [0.001, (decay * 0.5).max(0.01), decay.max(0.02)], [0, 0, -4]), t_trig);
					sound = plaitsCls.ar(pitch: pitch.clip(0, 127), engine: model.clip(0, 15),
						harm: harm.clip(0, 1), timbre: timbre.clip(0, 1), morph: morph.clip(0, 1),
						trigger: t_trig, level: 1, decay: (decay / 1.8).clip(0, 1), lpg_colour: 0.2, mul: 1.0);
					sig = sound[0] * (1 + ((model >= 13) * 1.2));
					sig = (sig * (1 + (fold * 5))).fold2(1) * (1 - (fold * 0.3));
					sig = LeakDC.ar(sig) * env * amp * (1 - Lag.ar(K2A.ar(kill), 0.005));
					Out.ar(out, sig);
				}).add;
				plaitsOK = true;
			} { |err|
				("MUTR: PLAITS disabled (" ++ err.errorString ++ ")").postln;
			};
		}, {
			"MUTR: mi-UGens (MiPlaits) not found - PLAITS tracks fall back to FM".postln;
		});

		server.sync;

		strips = Array.fill(6, { arg i;
			Synth.new(\mutrStrip, [\in, trackBus[i], \mix, mixBus, \dly, dlyBus, \rvb, rvbBus], stripGroup, \addToTail);
		});
		dlySynth = Synth.new(\mutrDelay, [\in, dlyBus, \out, mixBus], fxGroup, \addToTail);
		rvbSynth = Synth.new(\mutrReverb, [\in, rvbBus, \out, mixBus], fxGroup, \addToTail);
		masterSynth = Synth.new(\mutrMaster, [\in, mixBus, \out, 0, \rec, recBus], masterGroup);

		plaits = Array.newClear(6);
		plaitsPaused = Array.fill(6, { true });
		plaitsEnd = Array.fill(6, { 0.0 });
		if(plaitsOK, {
			6.do({ arg i;
				plaits[i] = Synth.newPaused(\mutrPlaits, [\out, trackBus[i]], trackGroups[i], \addToHead);
			});
			idleTask = Routine({
				loop {
					0.25.wait;
					6.do({ arg i;
						if(plaitsPaused[i].not and: { plaitsEnd[i] < SystemClock.seconds }, {
							plaits[i].run(false);
							plaitsPaused[i] = true;
						});
					});
				}
			}).play(SystemClock);
		});

		// ---------------- commands ----------------
		// trig: track(1-6) engine(1 FM, 2 PLAITS, 3 SAMPLE) inst(1-6) freq amp decay
		//       snap color fold pan dly rvb model start rate full
		this.addCommand(\trig, "iiiffffffffffffi", { arg msg;
			var t, eng, inst, freq, amp, decay, snap, color, fold, model, start, rate, full;
			t = (msg[1].asInteger - 1).clip(0, 5);
			eng = msg[2].asInteger;
			inst = (msg[3].asInteger - 1).clip(0, 5);
			freq = msg[4].asFloat; amp = msg[5].asFloat.clip(0, 1.5); decay = msg[6].asFloat;
			snap = msg[7].asFloat; color = msg[8].asFloat; fold = msg[9].asFloat;
			strips[t].set(\pan, msg[10].asFloat, \dlySend, msg[11].asFloat, \rvbSend, msg[12].asFloat);
			model = msg[13].asFloat; start = msg[14].asFloat.clip(0, 0.98); rate = msg[15].asFloat;
			full = msg[16].asInteger;
			// mono per track: fade whatever is still sounding
			trackGroups[t].set(\kill, 1);
			if(inst == 0, { strips.do({ arg s; s.set(\t_hit, 1) }) });
			case
			{ eng == 2 and: { plaitsOK } } {
				if(plaitsPaused[t], { plaits[t].run(true); plaitsPaused[t] = false; });
				plaitsEnd[t] = SystemClock.seconds + (decay * 1.6) + 0.2;
				plaits[t].set(\kill, 0, \pitch, freq.max(8.2).cpsmidi, \model, model, \harm, snap,
					\timbre, color, \morph, (decay / 1.5).clip(0, 1), \amp, amp, \decay, decay,
					\fold, fold, \t_trig, 1);
			}
			{ eng == 3 and: { buffers[t].notNil } and: { buffers[t].numFrames.notNil } } {
				Synth.new(\mutrSample, [\out, trackBus[t], \bufnum, buffers[t], \rate, rate,
					\start, start, \amp, amp, \decay, decay, \full, full, \snap, snap,
					\color, color, \fold, fold], trackGroups[t], \addToTail);
			}
			{ eng != 3 } {
				Synth.new(fmNames[inst].asSymbol, [\out, trackBus[t], \freq, freq, \amp, amp,
					\decay, decay, \snap, snap, \color, color, \fold, fold], trackGroups[t], \addToTail);
			};
		});

		this.addCommand(\choke, "i", { arg msg;
			trackGroups[(msg[1].asInteger - 1).clip(0, 5)].set(\kill, 1);
		});

		this.addCommand(\strip, "iff", { arg msg;
			var t = (msg[1].asInteger - 1).clip(0, 5);
			strips[t].set(\level, msg[2].asFloat.clip(0, 1.5), \duck, msg[3].asFloat.clip(0, 1));
		});

		this.addCommand(\eq, "iffffffff", { arg msg;
			var t = (msg[1].asInteger - 1).clip(0, 5);
			strips[t].set(\low, msg[2], \lomid, msg[3], \himid, msg[4], \high, msg[5],
				\lowX, msg[6], \lomidX, msg[7], \himidX, msg[8], \highX, msg[9]);
		});

		this.addCommand(\load_sample, "is", { arg msg;
			var t = (msg[1].asInteger - 1).clip(0, 5);
			var path = msg[2].asString;
			if(File.exists(path), {
				Buffer.readChannel(server, path, channels: [0], action: { arg b;
					var old = buffers[t];
					buffers[t] = b;
					if(old.notNil, { old.free });
				});
			}, { ("MUTR: sample not found " ++ path).postln });
		});

		this.addCommand(\delay, "ffff", { arg msg;
			dlySynth.set(\time, msg[1], \feedback, msg[2], \tone, msg[3], \level, msg[4]);
		});
		this.addCommand(\reverb, "fff", { arg msg;
			rvbSynth.set(\size, msg[1], \damp, msg[2], \level, msg[3]);
		});
		this.addCommand(\damage, "ffff", { arg msg;
			masterSynth.set(\crush, msg[1], \fold, msg[2], \instability, msg[3], \dropout, msg[4]);
		});
		this.addCommand(\master, "ffffff", { arg msg;
			masterSynth.set(\level, msg[1], \comp, msg[2], \threshold, msg[3], \ratio, msg[4], \ceiling, msg[5], \limit, msg[6]);
		});

		// rec_arm: open the file and prepare a paused recorder; rec_go: run it (one message, no lag).
		this.addCommand(\rec_arm, "s", { arg msg;
			var path = msg[1].asString;
			if(recSynth.isNil, {
				fork {
					File.mkdir(path.dirname);
					recBuf = Buffer.alloc(context.server, 65536, 2);
					context.server.sync;
					recBuf.write(path, "wav", "int24", 0, 0, true);
					context.server.sync;
					recSynth = Synth.newPaused(\mutrRec, [\bus, recBus, \buf, recBuf], recGroup);
					recReady = true;
				};
			});
		});
		this.addCommand(\rec_go, "", {
			if(recSynth.notNil, { recSynth.run(true) });
		});
		this.addCommand(\rec_stop, "", {
			if(recSynth.notNil, {
				// DiskOut only writes whole half buffers (0.68 s at 48 kHz): mute the input and let
				// one more half pass so the last audio is flushed to the file, then close.
				recSynth.set(\mute, 1);
				fork {
					1.0.wait;
					recSynth.free; recSynth = nil;
					context.server.sync;
					recBuf.close; context.server.sync;
					recBuf.free; recBuf = nil;
				};
			});
		});
		this.addCommand(\panic, "", {
			trackGroups.do({ arg g; g.set(\kill, 1) });
		});
	}

	free {
		if(idleTask.notNil, { idleTask.stop });
		if(voiceGroup.notNil, { voiceGroup.free });
		if(stripGroup.notNil, { stripGroup.free });
		if(fxGroup.notNil, { fxGroup.free });
		if(recSynth.notNil, { recSynth.free; if(recBuf.notNil, { recBuf.close; recBuf.free }) });
		if(recGroup.notNil, { recGroup.free });
		if(masterGroup.notNil, { masterGroup.free });
		(trackBus ++ [dlyBus, rvbBus, mixBus, recBus]).do({ arg b; if(b.notNil, { b.free }) });
		buffers.do({ arg b; if(b.notNil, { b.free }) });
	}
}
