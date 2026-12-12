#import "WinterAudioEngine.h"
#import <AVFoundation/AVFoundation.h>
#import <math.h>
#import <stdatomic.h>

typedef struct {
    // Atomic controls written from main thread, read from audio thread
    _Atomic int targetMode;
    _Atomic float targetVolume;
    _Atomic int triggerPurr;
    _Atomic int triggerMeow;
    _Atomic int triggerChime;
    _Atomic float chimePitchHz;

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
    AVAudioSourceNode *_sourceNode;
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
        float sfxVol = MAX(0.32f, atomic_load(&st->targetVolume));
        float sr = st->sampleRate;
        float invSr = 1.0f / sr;
        const double twoPi = 6.283185307179586;

        if (atomic_exchange(&st->triggerPurr, 0)) {
            st->purrTotal = 2.4f;
            st->purrTimeLeft = 2.4f;
        }
        if (atomic_exchange(&st->triggerMeow, 0)) {
            st->meowTotal = 0.48f;
            st->meowTimeLeft = 0.48f;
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

            // Apply ambient gain
            L *= g;
            R *= g;

            // Only play cat sounds when audio is NOT Off!
            if (mode != AudioModeOff && g > 0.001f) {
                // Cozy Cat Purr synthesizer (26 Hz warm rhythmic inhale/exhale rumble)
                if (st->purrTimeLeft > 0.0f) {
                    st->purrTimeLeft -= invSr;
                    float u = 1.0f - (st->purrTimeLeft / MAX(0.1f, st->purrTotal));
                    float env = sinf(u * 3.1415926f);
                    float breathCycle = 0.45f + 0.55f * (0.5f + 0.5f * sinf(u * 2.5f * (float)twoPi));
                    st->purrPhase += 26.0 * (double)invSr * twoPi;
                    if (st->purrPhase > twoPi) st->purrPhase -= twoPi;
                    float pulse = 0.5f + 0.5f * sinf((float)st->purrPhase);
                    float raw = (sinf((float)st->purrPhase * 2.0f) * 0.35f + fastRandSigned(&st->rng) * 0.45f) * pulse;
                    st->purrLp += 0.06f * (raw - st->purrLp);
                    float purr = st->purrLp * env * breathCycle * 0.65f * sfxVol;
                    L += purr;
                    R += purr;
                }

                // Realistic formant-swept Cat Meow ("mee-aa-oww": glottal sawtooth + resonant vowel filter!)
                if (st->meowTimeLeft > 0.0f) {
                    st->meowTimeLeft -= invSr;
                    float u = 1.0f - (st->meowTimeLeft / MAX(0.05f, st->meowTotal));
                    // Smooth vocal envelope: soft onset, sustained middle, gentle tail
                    float atk = MIN(1.0f, u / 0.14f);
                    float rel = MIN(1.0f, (1.0f - u) / 0.28f);
                    float env = atk * rel;

                    // Fundamental F0 pitch glide: 470Hz -> 670Hz -> 390Hz with subtle natural vibrato
                    float pitchArc = sinf(u * 3.1415926f);
                    float f0 = 430.0f + 240.0f * pitchArc - 55.0f * u + 12.0f * sinf(u * 28.0f);
                    st->meowPhase += (double)f0 * (double)invSr;
                    if (st->meowPhase >= 1.0) st->meowPhase -= 1.0;

                    // Soft glottal pulse (band-limited-ish saw + breathiness)
                    float saw = (float)(2.0 * st->meowPhase - 1.0);
                    float glottal = saw * 0.72f + fastRandSigned(&st->rng) * 0.07f;

                    // Vowel formant sweep: "ee" (1950 Hz) -> "aa" (1150 Hz) -> "ow" (620 Hz)
                    float formantHz = 1950.0f * (1.0f - u) * (1.0f - u) + 1100.0f * 2.0f * u * (1.0f - u) + 600.0f * u * u;
                    float fCut = MIN(0.45f, 2.0f * sinf(3.1415926f * formantHz * invSr));
                    float qRes = 0.24f; // vocal tract resonance
                    float hp = glottal - st->meowLp - qRes * st->meowBp;
                    st->meowBp += fCut * hp;
                    st->meowLp += fCut * st->meowBp;

                    float meow = (st->meowBp * 0.65f + st->meowLp * 0.20f) * env * 0.42f * sfxVol;
                    L += meow;
                    R += meow;
                }

                // Crisp crystalline arcade chime (brick bounce / fish catch)
                if (st->gameChimeEnv > 0.0005f) {
                    st->gameChimePhase += (double)st->gameChimeFreq * (double)invSr * twoPi;
                    if (st->gameChimePhase > twoPi) st->gameChimePhase -= twoPi;
                    float ch = (sinf((float)st->gameChimePhase) * 0.80f +
                                sinf((float)(st->gameChimePhase * 2.0)) * 0.20f) * st->gameChimeEnv * sfxVol;
                    L += ch;
                    R += ch;
                    st->gameChimeEnv *= 0.99935f;
                }
            }

            outL[frame] = tanhf(L * 1.15f);
            outR[frame] = tanhf(R * 1.15f);
        }
        return noErr;
    }];

    [_engine attachNode:_sourceNode];
    [_engine attachNode:_reverb];
    [_engine connect:_sourceNode to:_reverb format:format];
    [_engine connect:_reverb to:_engine.mainMixerNode format:format];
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

- (void)playCatPurr {
    if (atomic_load(&_state.targetMode) == AudioModeOff) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.triggerPurr, 1);
}

- (void)playCatMeow {
    if (atomic_load(&_state.targetMode) == AudioModeOff) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.triggerMeow, 1);
}

- (void)playGameChimeWithPitch:(float)pitchHz {
    if (atomic_load(&_state.targetMode) == AudioModeOff) return;
    [self ensureStartedForSFX];
    atomic_store(&_state.chimePitchHz, pitchHz);
    atomic_store(&_state.triggerChime, 1);
}

- (void)applySettings:(SnowSettings *)settings {
    AudioMode mode = settings.isEnabled ? settings.audioMode : AudioModeOff;
    float vol = (float)MAX(0.0, MIN(1.0, settings.audioVolume));

    atomic_store(&_state.targetMode, (int)mode);
    atomic_store(&_state.targetVolume, vol);

    if (mode == AudioModeOff) {
        if (_isRunning && _state.purrTimeLeft <= 0.0f && _state.meowTimeLeft <= 0.0f) {
            [_engine pause];
            _isRunning = NO;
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
