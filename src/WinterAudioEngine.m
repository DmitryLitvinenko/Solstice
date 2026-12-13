#import "WinterAudioEngine.h"
#import <AVFoundation/AVFoundation.h>
#import <math.h>
#import <stdatomic.h>

typedef struct {
    // Atomic controls written from main thread, read from audio thread
    _Atomic int targetMode;
    _Atomic float targetVolume;
    _Atomic int sfxEnabled;
    _Atomic int triggerPurr;
    _Atomic int triggerMeow;
    _Atomic int triggerChime;
    _Atomic float chimePitchHz;
    _Atomic int triggerSleighBells;
    _Atomic int triggerPlow;
    _Atomic int triggerTornado;

    // Audio-thread only DSP state
    float sampleRate;
    float currentGain;
    uint32_t rng;
    double timeSec;

    // Fireplace & Wind state
    float brownL, brownR;
    float lpFireL, lpFireR;
    float prevWhiteL, prevWhiteR;
    float windBpL, windLpL;
    float windBpR, windLpR;
    float crackleEnv;
    float crackleDecay;
    float cracklePan;
    float cracklePrevW;
    int crackleBurstLeft;
    float crackleBurstDelay;

    // Cosmic pad state (6 stereo detuned voices)
    double padPhaseL[6];
    double padPhaseR[6];

    // Shimmer / Chime voices (4 polyphonic bell voices)
    double bellPhase[4];
    float bellFreq[4];
    float bellEnv[4];
    float bellPan[4];
    float nextBellTimer;
    int chimeStep;

    // Cat Purr & Meow one-shot synthesizers
    float purrTimeLeft;
    float purrTotal;
    double purrPhase;
    float purrLp;

    float meowTimeLeft;
    float meowTotal;
    double meowPhase;
    float meowBp;
    float meowLp;

    // Arcade game chime one-shot
    float gameChimeEnv;
    float gameChimeFreq;
    double gameChimePhase;

    // Santa's Sleigh jingle bells one-shot
    float bellsTimeLeft;
    float bellsTotal;
    double bellOsc1, bellOsc2, bellOsc3;

    // Winter Express Steam Train one-shot (warm "Choo-Choo" brass whistle + rhythmic rail clack + steam chuff!)
    float plowTimeLeft;
    float plowTotal;
    double whistlePh1, whistlePh2, whistlePh3;
    float plowScrapeLp;
    float plowScrapeBp;

    // Tornado wind whoosh one-shot
    float tornadoTimeLeft;
    float tornadoTotal;
    float tornadoLp;
    float tornadoBp;
    uint32_t sfxRng;
} SynthState;

static inline float fastRandSigned(uint32_t *state) {
    uint32_t x = *state;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    *state = x;
    return ((float)(x & 0xFFFFFFu) / 8388608.0f) - 1.0f;
}

static inline float fastRandUnit(uint32_t *state) {
    return (fastRandSigned(state) + 1.0f) * 0.5f;
}

static void triggerBell(SynthState *st, float freq, float amp, float pan) {
    int slot = 0;
    float lowest = 999.0f;
    for (int i = 0; i < 4; i++) {
        if (st->bellEnv[i] < lowest) {
            lowest = st->bellEnv[i];
            slot = i;
        }
    }
    st->bellFreq[slot] = freq;
    st->bellEnv[slot] = amp;
    st->bellPan[slot] = pan;
    st->bellPhase[slot] = 0.0;
}

@implementation WinterAudioEngine {
    AVAudioEngine *_engine;
    AVAudioSourceNode *_sourceNode; // Ambient soundscapes -> reverb
    AVAudioSourceNode *_sfxNode;    // Dry Action SFX -> direct to mixer (ZERO echo!)
    AVAudioUnitReverb *_reverb;
    SynthState _state;
    BOOL _isRunning;
}

+ (instancetype)shared {
    static WinterAudioEngine *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[WinterAudioEngine alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        memset(&_state, 0, sizeof(SynthState));
        _state.sampleRate = 44100.0f;
        _state.rng = 0x9E3779B9u;
        _state.sfxRng = 0x6A09E667u;
        _state.nextBellTimer = 0.4f;
        atomic_store(&_state.targetMode, (int)AudioModeOff);
        atomic_store(&_state.targetVolume, 0.45f);
        atomic_store(&_state.triggerPurr, 0);
        atomic_store(&_state.triggerMeow, 0);
    }
    return self;
}

- (void)setupEngineIfNeeded {
    if (_engine) return;

    _engine = [[AVAudioEngine alloc] init];
    _reverb = [[AVAudioUnitReverb alloc] init];
    [_reverb loadFactoryPreset:AVAudioUnitReverbPresetLargeHall2];
    _reverb.wetDryMix = 35.0f;

    AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100.0 channels:2];
    SynthState *st = &_state;

    static const float cosmicNotes[7] = { 523.25f, 587.33f, 659.25f, 739.99f, 783.99f, 987.77f, 1174.66f };
    static const float chimeNotes[16] = {
        523.25f, 659.25f, 783.99f, 987.77f,
        880.00f, 659.25f, 523.25f, 659.25f,
        587.33f, 783.99f, 987.77f, 1174.66f,
        783.99f, 659.25f, 587.33f, 523.25f
    };
    static const double padFreqs[6] = { 65.41, 98.00, 130.81, 146.83, 164.81, 246.94 };
    static const double padLfoRates[6] = { 0.045, 0.062, 0.051, 0.083, 0.071, 0.095 };

    _sourceNode = [[AVAudioSourceNode alloc] initWithFormat:format
                                                renderBlock:^OSStatus(BOOL *isSilence,
                                                                      const AudioTimeStamp *timestamp,
                                                                      AVAudioFrameCount frameCount,
                                                                      AudioBufferList *outputData) {
        int mode = atomic_load(&st->targetMode);
        float targetVol = (mode == AudioModeOff) ? 0.0f : atomic_load(&st->targetVolume);
        float sr = st->sampleRate;
        float invSr = 1.0f / sr;
        const double twoPi = 6.283185307179586;

        float *outL = (float *)outputData->mBuffers[0].mData;
        float *outR = (outputData->mNumberBuffers > 1) ? (float *)outputData->mBuffers[1].mData : outL;

        for (AVAudioFrameCount frame = 0; frame < frameCount; frame++) {
            st->currentGain += (targetVol - st->currentGain) * 0.0006f;
            float g = st->currentGain;
            st->timeSec += (double)invSr;
            double t = st->timeSec;

            float L = 0.0f;
            float R = 0.0f;

            if (g > 0.0001f) {
                if (mode == AudioModeHearth) {
                    // 1. Cozy Fireplace roaring ember bed (deep brown rumble + warm flame flutter)
                    float wL = fastRandSigned(&st->rng);
                    float wR = fastRandSigned(&st->rng);
                    st->brownL = (st->brownL + 0.025f * wL) * 0.991f;
                    st->brownR = (st->brownR + 0.025f * wR) * 0.991f;
                    st->lpFireL += 0.028f * (st->brownL - st->lpFireL);
                    st->lpFireR += 0.028f * (st->brownR - st->lpFireR);
                    float flameMod = 0.70f + 0.30f * sinf((float)(t * 2.7)) * cosf((float)(t * 1.4 + 0.5));
                    float fireL = st->lpFireL * 2.8f * flameMod;
                    float fireR = st->lpFireR * 2.8f * flameMod;

                    // Authentic dry wood crackles (pure high-pass filtered crisp noise snaps — ZERO pitched sine!)
                    if (st->crackleBurstDelay > 0.0f) {
                        st->crackleBurstDelay -= invSr;
                    } else if (st->crackleBurstLeft > 0) {
                        st->crackleBurstLeft--;
                        st->crackleEnv = 0.30f + 0.55f * fastRandUnit(&st->rng);
                        st->crackleDecay = 0.935f + 0.038f * fastRandUnit(&st->rng); // ultra-crisp 0.5..2ms snap
                        st->crackleBurstDelay = 0.008f + 0.028f * fastRandUnit(&st->rng);
                    } else if (st->crackleEnv < 0.003f && fastRandUnit(&st->rng) < 0.00038f) {
                        st->crackleEnv = 0.38f + 0.62f * fastRandUnit(&st->rng);
                        st->crackleDecay = 0.945f + 0.035f * fastRandUnit(&st->rng);
                        st->cracklePan = fastRandSigned(&st->rng) * 0.65f;
                        // Occasional rapid double/triple wood snap
                        st->crackleBurstLeft = (fastRandUnit(&st->rng) < 0.45f) ? (1 + (int)(fastRandUnit(&st->rng) * 2.0f)) : 0;
                        st->crackleBurstDelay = 0.012f + 0.025f * fastRandUnit(&st->rng);
                    }

                    if (st->crackleEnv > 0.001f) {
                        float rawW = fastRandSigned(&st->rng);
                        float hp = rawW - st->cracklePrevW; // crisp high-pass dry wood snap
                        st->cracklePrevW = rawW * 0.85f;
                        float snap = hp * st->crackleEnv * 0.28f;
                        st->crackleEnv *= st->crackleDecay;
                        fireL += snap * (0.5f - st->cracklePan * 0.5f);
                        fireR += snap * (0.5f + st->cracklePan * 0.5f);
                    }

                    // 2. Soft winter blizzard wind outside (drifting stereo resonant bandpass)
                    float windModL = 0.55f + 0.45f * sinf((float)(t * 0.27));
                    float windModR = 0.55f + 0.45f * sinf((float)(t * 0.23 + 1.4));
                    float fL = 0.028f + 0.036f * windModL;
                    float fR = 0.026f + 0.038f * windModR;
                    float q = 0.22f;
                    float hpL = wL * 0.35f - st->windLpL - q * st->windBpL;
                    st->windBpL += fL * hpL;
                    st->windLpL += fL * st->windBpL;
                    float hpR = wR * 0.35f - st->windLpR - q * st->windBpR;
                    st->windBpR += fR * hpR;
                    st->windLpR += fR * st->windBpR;

                    L = fireL + st->windBpL * (0.20f + 0.26f * windModL);
                    R = fireR + st->windBpR * (0.20f + 0.26f * windModR);

                } else if (mode == AudioModeCosmic) {
                    float padL = 0.0f;
                    float padR = 0.0f;
                    for (int v = 0; v < 6; v++) {
                        double detune = 0.14 + 0.05 * v;
                        st->padPhaseL[v] += (padFreqs[v] - detune) * (double)invSr * twoPi;
                        st->padPhaseR[v] += (padFreqs[v] + detune) * (double)invSr * twoPi;
                        if (st->padPhaseL[v] > twoPi) st->padPhaseL[v] -= twoPi;
                        if (st->padPhaseR[v] > twoPi) st->padPhaseR[v] -= twoPi;

                        float breath = 0.35f + 0.65f * (0.5f + 0.5f * sinf((float)(t * padLfoRates[v] * twoPi + v * 1.3)));
                        float voiceAmp = (v == 0 ? 0.22f : 0.12f) * breath;
                        float sL = (sinf((float)st->padPhaseL[v]) + 0.15f * sinf((float)(st->padPhaseL[v] * 2.0))) * voiceAmp;
                        float sR = (sinf((float)st->padPhaseR[v]) + 0.15f * sinf((float)(st->padPhaseR[v] * 2.0))) * voiceAmp;
                        padL += sL;
                        padR += sR;
                    }

                    st->nextBellTimer -= invSr;
                    if (st->nextBellTimer <= 0.0f) {
                        int idx = (int)(fastRandUnit(&st->rng) * 7.0f) % 7;
                        float pan = fastRandSigned(&st->rng) * 0.75f;
                        triggerBell(st, cosmicNotes[idx], 0.14f, pan);
                        st->nextBellTimer = 1.6f + 2.8f * fastRandUnit(&st->rng);
                    }

                    float chimeL = 0.0f, chimeR = 0.0f;
                    for (int b = 0; b < 4; b++) {
                        if (st->bellEnv[b] > 0.0005f) {
                            st->bellPhase[b] += (double)st->bellFreq[b] * (double)invSr * twoPi;
                            if (st->bellPhase[b] > twoPi) st->bellPhase[b] -= twoPi;
                            float sig = sinf((float)st->bellPhase[b]) * st->bellEnv[b];
                            chimeL += sig * (0.5f - st->bellPan[b] * 0.5f);
                            chimeR += sig * (0.5f + st->bellPan[b] * 0.5f);
                            st->bellEnv[b] *= 0.99992f;
                        }
                    }

                    float air = fastRandSigned(&st->rng) * 0.008f;
                    st->lpFireL += 0.02f * (air - st->lpFireL);

                    L = padL * 0.72f + chimeL + st->lpFireL;
                    R = padR * 0.72f + chimeR + st->lpFireL;

                } else if (mode == AudioModeChimes) {
                    st->nextBellTimer -= invSr;
                    if (st->nextBellTimer <= 0.0f) {
                        float note = chimeNotes[st->chimeStep % 16];
                        st->chimeStep = (st->chimeStep + 1) % 16;
                        float pan = sinf((float)st->chimeStep * 0.8f) * 0.45f;
                        triggerBell(st, note, 0.24f, pan);
                        st->nextBellTimer = (st->chimeStep % 4 == 0) ? 0.95f : 0.48f;
                    }

                    float chimeL = 0.0f, chimeR = 0.0f;
                    for (int b = 0; b < 4; b++) {
                        if (st->bellEnv[b] > 0.0005f) {
                            st->bellPhase[b] += (double)st->bellFreq[b] * (double)invSr * twoPi;
                            if (st->bellPhase[b] > twoPi) st->bellPhase[b] -= twoPi;
                            float tone = (sinf((float)st->bellPhase[b]) * 0.82f +
                                          sinf((float)(st->bellPhase[b] * 2.0)) * 0.18f) * st->bellEnv[b];
                            chimeL += tone * (0.5f - st->bellPan[b] * 0.5f);
                            chimeR += tone * (0.5f + st->bellPan[b] * 0.5f);
                            st->bellEnv[b] *= 0.99985f;
                        }
                    }
                    L = chimeL;
                    R = chimeR;
                }
            }

            // Apply ambient gain (ambient goes through _reverb for spacious atmosphere)
            L *= g;
            R *= g;

            outL[frame] = tanhf(L * 1.15f);
            outR[frame] = tanhf(R * 1.15f);
        }
        return noErr;
    }];

    // Dedicated DRY Action SFX node — bypasses _reverb completely so cat meow, purr,
    // snowplow engine & chimes are crisp, intimate, and have ZERO hall echo!
    _sfxNode = [[AVAudioSourceNode alloc] initWithFormat:format renderBlock:^OSStatus(BOOL *isSilence,
                                                                                       const AudioTimeStamp *timestamp,
                                                                                       AVAudioFrameCount frameCount,
                                                                                       AudioBufferList *outputData) {
        int sfxOn = atomic_load(&st->sfxEnabled);
        float sfxVol = MAX(0.32f, atomic_load(&st->targetVolume));
        float sr = st->sampleRate;
        float invSr = 1.0f / sr;
        const double twoPi = 6.283185307179586;

        if (atomic_exchange(&st->triggerPurr, 0)) {
            st->purrTotal = 2.2f;
            st->purrTimeLeft = 2.2f;
        }
        if (atomic_exchange(&st->triggerMeow, 0)) {
            st->meowTotal = 0.38f;
            st->meowTimeLeft = 0.38f;
            st->meowPhase = 0.0;
            st->meowBp = 0.0f;
            st->meowLp = 0.0f;
        }
        if (atomic_exchange(&st->triggerChime, 0)) {
            st->gameChimeFreq = atomic_load(&st->chimePitchHz);
            if (st->gameChimeFreq < 180.0f) st->gameChimeFreq = 523.25f;
            st->gameChimeEnv = 0.30f;
            st->gameChimePhase = 0.0;
        }
        if (atomic_exchange(&st->triggerSleighBells, 0)) {
            st->bellsTotal = 2.8f;
            st->bellsTimeLeft = 2.8f;
        }
        if (atomic_exchange(&st->triggerPlow, 0)) {
            st->plowTotal = 7.4f;
            st->plowTimeLeft = 7.4f;
            st->whistlePh1 = 0.0;
            st->whistlePh2 = 0.0;
            st->whistlePh3 = 0.0;
            st->plowScrapeLp = 0.0f;
            st->plowScrapeBp = 0.0f;
        }
        if (atomic_exchange(&st->triggerTornado, 0)) {
            st->tornadoTotal = 6.5f;
            st->tornadoTimeLeft = 6.5f;
            st->tornadoLp = 0.0f;
            st->tornadoBp = 0.0f;
        }

        float *outL = (float *)outputData->mBuffers[0].mData;
        float *outR = (outputData->mNumberBuffers > 1) ? (float *)outputData->mBuffers[1].mData : outL;

        if (!sfxOn) {
            memset(outL, 0, frameCount * sizeof(float));
            if (outR != outL) memset(outR, 0, frameCount * sizeof(float));
            *isSilence = YES;
            return noErr;
        }

        for (AVAudioFrameCount frame = 0; frame < frameCount; frame++) {
            float L = 0.0f;
            float R = 0.0f;

            // 1. Cozy dry Cat Purr (26 Hz warm rhythmic inhale/exhale rumble)
            if (st->purrTimeLeft > 0.0f) {
                st->purrTimeLeft -= invSr;
                float u = 1.0f - (st->purrTimeLeft / MAX(0.1f, st->purrTotal));
                float env = sinf(u * 3.1415926f);
                float breathCycle = 0.45f + 0.55f * (0.5f + 0.5f * sinf(u * 2.5f * (float)twoPi));
                st->purrPhase += 26.0 * (double)invSr * twoPi;
                if (st->purrPhase > twoPi) st->purrPhase -= twoPi;
                float pulse = 0.5f + 0.5f * sinf((float)st->purrPhase);
                float raw = (sinf((float)st->purrPhase * 2.0f) * 0.35f + fastRandSigned(&st->sfxRng) * 0.40f) * pulse;
                st->purrLp += 0.055f * (raw - st->purrLp);
                float purr = st->purrLp * env * breathCycle * 0.62f * sfxVol;
                L += purr;
                R += purr;
            }

            // 2. Soft, intimate DRY Cat Meow (ZERO echo, gentle feline "mrr-ow" contour!)
            if (st->meowTimeLeft > 0.0f) {
                st->meowTimeLeft -= invSr;
                float u = 1.0f - (st->meowTimeLeft / MAX(0.05f, st->meowTotal));
                float atk = MIN(1.0f, u / 0.12f);
                float rel = MIN(1.0f, (1.0f - u) / 0.32f);
                float env = atk * rel * rel;

                // Natural kitten/cat F0 contour: rises quickly to peak around u=0.28, then glides gently down
                float rise = sinf(MIN(1.0f, u / 0.35f) * 1.5707963f);
                float fall = MAX(0.0f, (u - 0.25f) / 0.75f);
                float f0 = 510.0f + 195.0f * rise - 210.0f * fall * fall + 6.0f * sinf(u * 26.0f);
                st->meowPhase += (double)f0 * (double)invSr * twoPi;
                if (st->meowPhase > twoPi) st->meowPhase -= twoPi;

                // Warm vocal harmonic stack (softer & much less harsh than raw sawtooth)
                float voice = sinf((float)st->meowPhase) * 0.58f +
                              sinf((float)(st->meowPhase * 2.0)) * 0.28f +
                              sinf((float)(st->meowPhase * 3.0)) * 0.10f +
                              fastRandSigned(&st->sfxRng) * 0.025f;

                // Gentle vowel formant glide ("ee" -> "aa" -> "ow")
                float formantHz = 1650.0f * (1.0f - u) * (1.0f - u) + 980.0f * 2.0f * u * (1.0f - u) + 560.0f * u * u;
                float fCut = MIN(0.42f, 2.0f * sinf(3.1415926f * formantHz * invSr));
                float hp = voice - st->meowLp - 0.38f * st->meowBp;
                st->meowBp += fCut * hp;
                st->meowLp += fCut * st->meowBp;

                float meow = (st->meowBp * 0.52f + st->meowLp * 0.38f) * env * 0.36f * sfxVol;
                L += meow;
                R += meow;
            }

            // 3. Crisp crystalline arcade chime (brick bounce / fish catch)
            if (st->gameChimeEnv > 0.0005f) {
                st->gameChimePhase += (double)st->gameChimeFreq * (double)invSr * twoPi;
                if (st->gameChimePhase > twoPi) st->gameChimePhase -= twoPi;
                float ch = (sinf((float)st->gameChimePhase) * 0.80f +
                            sinf((float)(st->gameChimePhase * 2.0)) * 0.20f) * st->gameChimeEnv * sfxVol;
                L += ch;
                R += ch;
                st->gameChimeEnv *= 0.99935f;
            }

            // 4. Santa's Sleigh festive jingle bells (pans left-to-right!)
            if (st->bellsTimeLeft > 0.0f) {
                st->bellsTimeLeft -= invSr;
                float u = 1.0f - (st->bellsTimeLeft / MAX(0.1f, st->bellsTotal));
                float fade = sinf(u * 3.14159265f);
                float shake = fmodf(u * 7.0f, 1.0f);
                float pulse = expf(-shake * 5.8f) * (0.35f + 0.65f * fade);
                st->bellOsc1 += 2637.0 * (double)invSr * twoPi;
                st->bellOsc2 += 3520.0 * (double)invSr * twoPi;
                st->bellOsc3 += 4435.0 * (double)invSr * twoPi;
                if (st->bellOsc1 > twoPi) st->bellOsc1 -= twoPi;
                if (st->bellOsc2 > twoPi) st->bellOsc2 -= twoPi;
                if (st->bellOsc3 > twoPi) st->bellOsc3 -= twoPi;
                float metallic = (sinf((float)st->bellOsc1) * 0.42f +
                                  sinf((float)st->bellOsc2) * 0.34f +
                                  sinf((float)st->bellOsc3) * 0.24f +
                                  fastRandSigned(&st->sfxRng) * 0.09f) * pulse * 0.24f * sfxVol;
                float pan = (u * 2.0f - 1.0f) * 0.65f;
                L += metallic * (0.5f - pan * 0.5f);
                R += metallic * (0.5f + pan * 0.5f);
            }

            // 5. Cozy Polar Express Steam Train: dual brass whistle ("Choo-Choo!") + gentle rail clack + soft steam chuffs!
            if (st->plowTimeLeft > 0.0f) {
                st->plowTimeLeft -= invSr;
                float u = 1.0f - (st->plowTimeLeft / MAX(0.1f, st->plowTotal));
                float tSec = u * st->plowTotal;
                float fade = MIN(1.0f, u / 0.08f) * MIN(1.0f, (1.0f - u) / 0.14f);

                // (a) Warm dual-toot vintage brass steam whistle ("Choo-Choo!") at 0.25..0.85s and 1.15..2.05s
                float wEnv = 0.0f;
                if (tSec > 0.25f && tSec < 0.85f) {
                    float wu = (tSec - 0.25f) / 0.60f;
                    wEnv = sinf(wu * 3.14159265f);
                } else if (tSec > 1.15f && tSec < 2.05f) {
                    float wu = (tSec - 1.15f) / 0.90f;
                    wEnv = sinf(wu * 3.14159265f);
                }
                float whistle = 0.0f;
                if (wEnv > 0.001f) {
                    // Warm nostalgic F-major train chord (F4 + A4 + C5) with soft airy breath
                    float pitchBend = 1.0f - 0.015f * (1.0f - wEnv);
                    st->whistlePh1 += 349.23 * (double)pitchBend * (double)invSr * twoPi;
                    st->whistlePh2 += 440.00 * (double)pitchBend * (double)invSr * twoPi;
                    st->whistlePh3 += 523.25 * (double)pitchBend * (double)invSr * twoPi;
                    if (st->whistlePh1 > twoPi) st->whistlePh1 -= twoPi;
                    if (st->whistlePh2 > twoPi) st->whistlePh2 -= twoPi;
                    if (st->whistlePh3 > twoPi) st->whistlePh3 -= twoPi;
                    whistle = (sinf((float)st->whistlePh1) * 0.45f +
                               sinf((float)st->whistlePh2) * 0.33f +
                               sinf((float)st->whistlePh3) * 0.22f) * wEnv * 0.19f;
                }

                // (b) Rhythmic soft steam chuffs ("ch-ch-ch-ch") + classic rail clack ("tu-dum... tu-dum...")
                float chuffPos = fmodf(tSec * 3.6f, 1.0f);
                float chuffEnv = expf(-chuffPos * 6.5f) * 0.72f + 0.12f;
                float railCycle = fmodf(tSec * 1.15f, 1.0f);
                float clack = (expf(-fabsf(railCycle - 0.10f) * 65.0f) +
                               expf(-fabsf(railCycle - 0.24f) * 65.0f)) * 0.45f;

                float wNoise = fastRandSigned(&st->sfxRng);
                st->plowScrapeLp += 0.16f * (wNoise - st->plowScrapeLp);
                st->plowScrapeBp += 0.04f * (st->plowScrapeLp - st->plowScrapeBp);
                float steamAndRails = (st->plowScrapeLp - st->plowScrapeBp) * (chuffEnv * 0.26f) +
                                      st->plowScrapeBp * (clack * 0.55f);

                float trainSig = (whistle + steamAndRails * fade) * sfxVol;
                float pan = (u * 2.0f - 1.0f) * 0.70f;
                L += trainSig * (0.5f - pan * 0.5f);
                R += trainSig * (0.5f + pan * 0.5f);
            }

            // 6. Swirling Snow Tornado wind whoosh
            if (st->tornadoTimeLeft > 0.0f) {
                st->tornadoTimeLeft -= invSr;
                float u = 1.0f - (st->tornadoTimeLeft / MAX(0.1f, st->tornadoTotal));
                float env = sinf(u * 3.14159265f);
                float w = fastRandSigned(&st->sfxRng);
                float fCut = 0.035f + 0.045f * sinf(u * 18.0f) * 0.5f + 0.03f * env;
                st->tornadoLp += fCut * (w - st->tornadoLp);
                st->tornadoBp += 0.012f * (st->tornadoLp - st->tornadoBp);
                float whoosh = (st->tornadoLp - st->tornadoBp * 0.55f) * env * 0.48f * sfxVol;
                float pan = (u * 2.0f - 1.0f) * 0.55f;
                L += whoosh * (0.5f - pan * 0.5f);
                R += whoosh * (0.5f + pan * 0.5f);
            }

            outL[frame] = tanhf(L * 1.1f);
            outR[frame] = tanhf(R * 1.1f);
        }
        return noErr;
    }];

    [_engine attachNode:_sourceNode];
    [_engine attachNode:_sfxNode];
    [_engine attachNode:_reverb];
    [_engine connect:_sourceNode to:_reverb format:format];
    [_engine connect:_reverb to:_engine.mainMixerNode format:format];
    [_engine connect:_sfxNode to:_engine.mainMixerNode format:format];
}

- (void)ensureStartedForSFX {
    [self setupEngineIfNeeded];
    if (!_isRunning) {
        _reverb.wetDryMix = 18.0f;
        NSError *err = nil;
        if ([_engine startAndReturnError:&err]) {
            _isRunning = YES;
        }
    }
}

- (void)scheduleIdlePauseIfAmbientOff:(NSTimeInterval)delay {
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        WinterAudioEngine *s = weakSelf;
        if (!s || !s->_isRunning) return;
        if (atomic_load(&s->_state.targetMode) == AudioModeOff &&
            s->_state.purrTimeLeft <= 0.0f &&
            s->_state.meowTimeLeft <= 0.0f &&
            s->_state.bellsTimeLeft <= 0.0f &&
            s->_state.plowTimeLeft <= 0.0f &&
            s->_state.tornadoTimeLeft <= 0.0f &&
            s->_state.gameChimeEnv <= 0.001f) {
            [s->_engine pause];
            s->_isRunning = NO;
        }
    });
}

- (void)playCatPurr {
    if (!atomic_load(&_state.sfxEnabled)) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.triggerPurr, 1);
    [self scheduleIdlePauseIfAmbientOff:2.8];
}

- (void)playCatMeow {
    if (!atomic_load(&_state.sfxEnabled)) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.triggerMeow, 1);
    [self scheduleIdlePauseIfAmbientOff:0.8];
}

- (void)playGameChimeWithPitch:(float)pitchHz {
    if (!atomic_load(&_state.sfxEnabled)) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.chimePitchHz, pitchHz);
    atomic_store(&_state.triggerChime, 1);
    [self scheduleIdlePauseIfAmbientOff:0.6];
}

- (void)playSleighBells {
    if (!atomic_load(&_state.sfxEnabled)) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.triggerSleighBells, 1);
    [self scheduleIdlePauseIfAmbientOff:3.2];
}

- (void)playSnowplowEngine {
    if (!atomic_load(&_state.sfxEnabled)) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.triggerPlow, 1);
    [self scheduleIdlePauseIfAmbientOff:7.8];
}

- (void)playTornadoWhoosh {
    if (!atomic_load(&_state.sfxEnabled)) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.triggerTornado, 1);
    [self scheduleIdlePauseIfAmbientOff:7.0];
}

- (void)applySettings:(SnowSettings *)settings {
    AudioMode mode = settings.isEnabled ? settings.audioMode : AudioModeOff;
    int sfxOn = (settings.isEnabled && settings.soundEffectsEnabled) ? 1 : 0;
    float vol = (float)MAX(0.0, MIN(1.0, settings.audioVolume));

    atomic_store(&_state.targetMode, (int)mode);
    atomic_store(&_state.sfxEnabled, sfxOn);
    atomic_store(&_state.targetVolume, vol);

    if (mode == AudioModeOff) {
        if (_isRunning && !sfxOn) {
            [_engine pause];
            _isRunning = NO;
        } else if (_isRunning) {
            [self scheduleIdlePauseIfAmbientOff:0.5];
        }
        return;
    }

    [self setupEngineIfNeeded];
    if (mode == AudioModeCosmic) {
        _reverb.wetDryMix = 68.0f;
    } else if (mode == AudioModeChimes) {
        _reverb.wetDryMix = 52.0f;
    } else {
        _reverb.wetDryMix = 18.0f;
    }

    if (!_isRunning) {
        NSError *err = nil;
        if ([_engine startAndReturnError:&err]) {
            _isRunning = YES;
        }
    }
}

- (void)stop {
    atomic_store(&_state.targetMode, (int)AudioModeOff);
    if (_engine && _isRunning) {
        [_engine stop];
        _isRunning = NO;
    }
}

@end
