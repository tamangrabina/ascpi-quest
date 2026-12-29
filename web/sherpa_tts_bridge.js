/**
 * ASCPi Quest — Sherpa-ONNX WebAssembly (sherpa_onnx_web) Bridge
 *
 * Attempts to initialize and synthesize speech using the quantized int8 multi-speaker
 * Sherpa-ONNX WASM TTS runtime (vits-vctk int8, 109 distinct speakers) inside WebAudio.
 * If the WASM runtime/model is not yet cached or unsupported in the current browser,
 * returns `false` cleanly so Dart falls back seamlessly to gender-matched Web Speech API.
 */
(function () {
  const state = {
    wasmLoaded: false,
    wasmDownloading: false,
    numSpeakers: 53,
    audioCtx: null,
    currentSource: null,
    ttsModule: null,
    modelName: 'kokoro-int8-multi-lang-v1_0',
  };

  function getAudioCtx() {
    if (!state.audioCtx) {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (Ctx) state.audioCtx = new Ctx();
    }
    if (state.audioCtx && state.audioCtx.state === 'suspended') {
      state.audioCtx.resume().catch(() => {});
    }
    return state.audioCtx;
  }

  window.AscpiSherpaWasm = {
    isAvailable: function () {
      return typeof WebAssembly === 'object';
    },
    isReady: function () {
      return state.wasmLoaded;
    },
    getNumSpeakers: function () {
      return state.numSpeakers;
    },
    getModelName: function () {
      return state.modelName;
    },
    initModel: async function () {
      if (state.wasmLoaded) return true;
      if (typeof WebAssembly !== 'object') return false;
      state.wasmDownloading = true;
      try {
        // Hook for bundled sherpa-onnx-wasm-main-tts.js if hosted alongside web/
        if (typeof window.createOfflineTts === 'function') {
          state.ttsModule = await window.createOfflineTts();
          if (state.ttsModule && typeof state.ttsModule.numSpeakers === 'number') {
            state.numSpeakers = Math.max(1, state.ttsModule.numSpeakers);
          }
          state.wasmLoaded = true;
          return true;
        }
        return false;
      } catch (_) {
        return false;
      } finally {
        state.wasmDownloading = false;
      }
    },
    speak: async function (text, speakerId, speed, noiseScale) {
      if (!state.wasmLoaded || !state.ttsModule) {
        return false;
      }
      try {
        const safeSid = Math.abs(speakerId | 0) % Math.max(1, state.numSpeakers);
        const audio = state.ttsModule.generate({
          text: String(text),
          sid: safeSid,
          speed: Number(speed) || 1.0,
          noiseScale: Number(noiseScale) || 0.66,
        });
        if (!audio || !audio.samples || !audio.samples.length) return false;

        const ctx = getAudioCtx();
        if (!ctx) return false;
        window.AscpiSherpaWasm.stop();

        const buffer = ctx.createBuffer(1, audio.samples.length, audio.sampleRate || 22050);
        buffer.getChannelData(0).set(audio.samples);
        const src = ctx.createBufferSource();
        src.buffer = buffer;
        src.connect(ctx.destination);
        state.currentSource = src;

        await new Promise((resolve) => {
          src.onended = () => resolve(true);
          src.start();
        });
        return true;
      } catch (_) {
        return false;
      }
    },
    stop: function () {
      try {
        if (state.currentSource) {
          state.currentSource.stop();
          state.currentSource.disconnect();
          state.currentSource = null;
        }
      } catch (_) {}
    },
  };
})();
