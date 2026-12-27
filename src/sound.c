/* sound.c - the phone's three sounds, mixed and played.
 *
 * The car gives its sound to one app at a time. As music ("entertainment") we ask for it only when the phone wants to play, and stop
 * at once when the car takes it back. For a spoken direction while the radio plays, the unit has a second, "infotainment", output;
 * whether it gives that to an app like this one is not known, so it is tried, and written down. All of it happens on one thread. */
#include "unit.h"

typedef struct { WORD tag, channels; DWORD rate, bytes_per_second; WORD block, bits, extra; } wave_format;
typedef struct wave_header { char *data; DWORD length, recorded, user, flags, loops; struct wave_header *next; DWORD reserved; } wave_header;
#define DONE 1
#define FRAMES 480
#define BUFFERS 6                                      /* 60 ms in all */
static short samples[BUFFERS][FRAMES * 2];
static wave_header header[BUFFERS];
volatile int sound_ours;

/* ---- what has come from the phone ---- */
#define RING 262144u                                   /* samples; a power of two */
typedef struct { short s[RING]; volatile u32 in, out; u32 pos, lost, gaps; int playing; volatile int on; volatile u32 last; } ring;
static ring rings[AA_STREAMS];
static const int channels[AA_STREAMS] = { 2, 1, 1 };
static const u32 rates[AA_STREAMS] = { 48000, 16000, 16000 };
static const char *const names[AA_STREAMS] = { "music", "directions", "voice" };
static lock lk;
static HANDLE wake;
static int ready;

void sound_data(int stream, const u8 *p, u32 n)
{
  ring *r = &rings[stream];
  if (!ready) return;
  n /= 2;
  lock_in(&lk);
  if (n > RING - (r->in - r->out)) { if (r->lost++ < 10) LOGE("[sound] %s: %u samples do not fit and are dropped", names[stream], n); }
  else { for (u32 i = 0; i < n; i++) r->s[(r->in + i) % RING] = (short)(p[2 * i] | p[2 * i + 1] << 8); r->in += n; }
  r->last = GetTickCount();
  lock_out(&lk);
  SetEvent(wake);
}

void sound_stream(int stream, int on)
{
  LOG("[sound] %s %s", names[stream], on ? "starts" : "stops");
  rings[stream].on = on;
  SetEvent(wake);
}

static u32 waiting(int s) { return (rings[s].in - rings[s].out) / (u32)channels[s]; }      /* frames */
static int speaking(void) { return waiting(AA_GUIDANCE) || waiting(AA_SPEECH); }

/* ---- whose the sound is ---- */
typedef unsigned char (*member)(void *);               /* a bool member function: only the low byte counts */
static void *resources, *media;
static member ask, stopped, ask_info, give_info, ask_mic, give_mic;
static unsigned char (*device_id)(void *, int, DWORD *), (*mute)(void *, int), (*cancel_noise)(void *);
static volatile int info_ours, mic_ours, returned, wish, wish_new, quiet;

/* AbstractQVICIFResourceStatCallBack: a destructor and 13 calls, each with one answer. They may come on any thread; the answers
 * to a question come on ours, before the question returns. */
#define CALL(n, what, ...) static void call##n(void *self, int a) { (void)self; a &= 0xFF; LOGD("[sound] the car: " what ": %d", a); __VA_ARGS__; }
CALL(0, "?", (void)a)
CALL(1, "second output", info_ours = a)
CALL(2, "second output given back", info_ours = 0)
CALL(3, "second output has changed", info_ours = a)
static void call4(void *self, int a) { static int before = -1; (void)self; a &= 0xFF; if (a != before) LOGD("[sound] the car: its sound: %d", a); before = a; sound_ours = a; }
CALL(5, "its sound given back", sound_ours = 0)
CALL(6, "its sound has changed", if (a && !sound_ours) returned = 1; sound_ours = a; SetEvent(wake))
CALL(7, "first microphone", (void)a)
CALL(8, "first microphone given back", (void)a)
CALL(9, "first microphone has changed", (void)a)
CALL(10, "microphone", mic_ours = a)
CALL(11, "microphone given back", mic_ours = 0)
CALL(12, "microphone has changed", mic_ours = a)
CALL(13, "something else", (void)a)
static void *const calls[14] = { (void *)call0, (void *)call1, (void *)call2, (void *)call3, (void *)call4, (void *)call5, (void *)call6,
                                 (void *)call7, (void *)call8, (void *)call9, (void *)call10, (void *)call11, (void *)call12, (void *)call13 };
static const void *const listener[1] = { calls };

static int find_owner(void)
{
  void *(*stat)(void) = qvi("?GetInstance@QVICIFResourceStat@@SAPAV1@XZ");
  void *(*med)(void) = qvi("?GetInstance@QVICIFMedia@@SAPAV1@XZ");
  unsigned char (*listen)(void *, const void *) = qvi("?SetOnEventCallback@QVICIFResourceStat@@QAA_NPAVAbstractQVICIFResourceStatCallBack@@@Z");
  int (*priority)(void *) = qvi("?GetAudioPriority@QVICIFResourceStat@@QBA?AW4QVICIF_AUDIO_PRIORITY@QtVictoriaIF_Common@@XZ");
  ask = qvi("?RequestAudioOutputEntertainment@QVICIFResourceStat@@QBA_NXZ");
  stopped = qvi("?ReportStoppedOutEntertainment@QVICIFResourceStat@@QBA_NXZ");
  ask_info = qvi("?RequestAudioOutputInfotainment@QVICIFResourceStat@@QBA_NXZ");
  give_info = qvi("?ReleaseAudioOutputInfotainment@QVICIFResourceStat@@QBA_NXZ");
  ask_mic = qvi("?RequestAudioInputEntertainment@QVICIFResourceStat@@QBA_NXZ");
  give_mic = qvi("?ReleaseAudioInputEntertainment@QVICIFResourceStat@@QBA_NXZ");
  device_id = qvi("?GetWaveDeviceId@QVICIFMedia@@QBA_NW4QVICIF_SOUND_WAVE_DEVICE_TYPE@1@PAK@Z");
  mute = qvi("?RequestSetMuteStatus@QVICIFMedia@@QAA_N_N@Z");
  cancel_noise = qvi("?RequestStartNoiseCanceler@QVICIFMedia@@QAA_NXZ");
  if (!stat || !med || !listen || !ask || !stopped || !device_id || !mute) return 0;
  if (!(resources = stat()) || !(media = med())) return 0;
  int heard = listen(resources, listener) & 0xFF;
  LOG("[sound] audio priority %d (0 is media), the car's answers are heard: %d", priority ? priority(resources) : -1, heard);
  return heard;
}

int sound_mic_ours(void) { return mic_ours; }
int sound_mic(int on)
{
  if (!resources || !ask_mic) return !resources;       /* nobody to ask: just try */
  if (!on) { int r = give_mic ? give_mic(resources) & 0xFF : 0; LOGD("[mic] given back: %d", r); mic_ours = 0; return 0; }
  int r = ask_mic(resources) & 0xFF;
  for (int i = 0; i < 20 && !mic_ours; i++) Sleep(25);
  LOG("[mic] asked the car for it: %d, it is %s", r, mic_ours ? "ours" : "not ours");
  if (mic_ours && cancel_noise) LOGD("[mic] noise canceler: %d", cancel_noise(media) & 0xFF);
  return mic_ours;
}

DWORD sound_device(int type, const char *what)
{
  DWORD d = 0xFFFFFFFFu;
  int ok = media && device_id && (device_id(media, type, &d) & 0xFF);
  LOGD("[sound] wave device for %s (type %d): %s %d", what, type, ok ? "" : "none told,", (int)d);
  return ok ? d : 0xFFFFFFFFu;
}

/* ---- mixing ---- */
static int music_level = 256;

/* adds a stream to the mix, brought to the output's rate; a stream starts with 80 ms in hand and again after a gap */
static int add(int s, int *mix, int frames, u32 rate, int level)
{
  ring *r = &rings[s];
  u32 step = (rates[s] << 16) / rate, have = waiting(s);
  int c = channels[s];
  if (!r->playing) {
    if (have < rates[s] * 8 / 100 && !(have && GetTickCount() - r->last > 60)) return 0;
    r->playing = 1; r->pos = 0;
  }
  if (s == AA_MEDIA && have > rates[s] * 15 / 10) {    /* the phone's clock runs faster, or something held us up. Speech is never cut */
    u32 cut = have - rates[s] * 3 / 10;
    r->out += cut * (u32)c; have -= cut;
    LOGD("[sound] %s was %u ms behind, brought up", names[s], cut * 1000 / rates[s]);
  }
  for (int i = 0; i < frames; i++) {
    if (have < 2) {
      r->playing = 0; r->out = r->in;
      if (r->on && r->gaps++ < 40) LOGD("[sound] %s: nothing more to play at the moment", names[s]);
      return 1;
    }
    u32 at = r->out;
    int f = (int)(r->pos >> 8);                        /* 0 to 255 */
    int a = r->s[at % RING], b = r->s[(at + (u32)c) % RING], left = a + ((b - a) * f >> 8), right = left;
    if (c == 2) { a = r->s[(at + 1) % RING]; b = r->s[(at + 3) % RING]; right = a + ((b - a) * f >> 8); }
    mix[2 * i] += left * level >> 8;
    mix[2 * i + 1] += right * level >> 8;
    r->pos += step;
    u32 whole = r->pos >> 16;
    r->pos &= 0xFFFF;
    if (whole > have) whole = have;
    r->out += whole * (u32)c; have -= whole;
  }
  return 1;
}

static void fill(short *out, u32 rate, int with_music)
{
  static int mix[FRAMES * 2];
  memset(mix, 0, sizeof mix);
  int voice = add(AA_GUIDANCE, mix, FRAMES, rate, 256) | add(AA_SPEECH, mix, FRAMES, rate, 256);
  music_level += voice ? (music_level > 90 ? -16 : 0) : music_level < 256 ? 4 : 0;       /* softer while somebody speaks */
  if (music_level > 256) music_level = 256;
  if (with_music) add(AA_MEDIA, mix, FRAMES, rate, music_level);
  else { rings[AA_MEDIA].out = rings[AA_MEDIA].in; rings[AA_MEDIA].playing = 0; }
  for (int i = 0; i < FRAMES * 2; i++) out[i] = (short)(mix[i] > 32767 ? 32767 : mix[i] < -32768 ? -32768 : mix[i]);
}

/* ---- playing ---- */
static int (*w_open)(HANDLE *, UINT, const wave_format *, DWORD, DWORD, DWORD);
static int (*w_prepare)(HANDLE, wave_header *, UINT), (*w_unprepare)(HANDLE, wave_header *, UINT), (*w_write)(HANDLE, wave_header *, UINT);
static int (*w_reset)(HANDLE), (*w_close)(HANDLE);

static int told_state;                                 /* what the phone was told last */
static void answer(int state, int by_itself)
{
  told_state = state;
  static const char *const n[] = { "0", "gain", "gain for a moment", "loss", "loss, softly", "loss for a moment", "6", "directions only" };
  LOG("[sound] the phone is told: %s%s", n[state & 7], by_itself ? ", because the car says so" : "");
  session_audio_focus(state, by_itself);
}

static int music_wanted;                               /* the phone has asked for the sound and not given it back */
static int info_kept;

static void wishes(void)
{
  if (quiet) {                                         /* the session is over */
    quiet = 0; wish_new = 0; music_wanted = 0; returned = 0; told_state = 0;
    for (int i = 0; i < AA_STREAMS; i++) { rings[i].out = rings[i].in; rings[i].playing = rings[i].on = 0; }
  }
  if (told_state == AA_FOCUS_GAIN && !sound_ours) { LOG("[sound] another source has the car's sound now"); answer(AA_FOCUS_LOSS, 1); }
  if (returned) { returned = 0; if (music_wanted && sound_ours) { LOG("[sound] the car's sound is ours again"); answer(AA_FOCUS_GAIN, 1); } }
  if (!wish_new) return;
  int w = wish;
  wish_new = 0;
  LOG("[sound] the phone %s", w == 1 ? "wants the sound" : w == 2 ? "wants the sound for a moment" : w == 3 ? "wants to speak over other sound" : "gives the sound back");
  if (w == 1) {
    music_wanted = 0;
    LOG("[sound] Radio Lab declines music focus; the entertainment source is left alone");
    answer(AA_FOCUS_LOSS, 0);
  } else if (w == 2 || w == 3) {
    if (g_set.radio_guidance && resources && ask_info && !info_ours) { int r = ask_info(resources) & 0xFF; for (int i = 0; i < 12 && !info_ours; i++) Sleep(25); LOG("[sound] asked the car for its second output: %d, it is %s", r, info_ours ? "ours" : "not ours"); }
    info_kept = info_ours;
    answer(!info_ours ? AA_FOCUS_LOSS : w == 2 ? AA_FOCUS_GAIN_TRANSIENT : AA_FOCUS_GUIDANCE, 0);
  } else {
    if (!sound_ours) music_wanted = 0;                 /* else it is kept, silent: the phone gives it back after every song and direction */
    info_kept = 0;
    answer(AA_FOCUS_LOSS, 0);
  }
}

/* plays until the output is not ours any more, or there is nothing left to say on the second one; 0: it does not work */
static int play_on(int music)
{
  static const DWORD tries[] = { 48000, 44100 };
  HANDLE out = 0;
  int e = 0, result = 1, k;
  u32 written = 0, asked = GetTickCount(), idle = asked, short_of = 0;
  DWORD device = sound_device(music ? 4 : 3, music ? "music" : "the second output");
  for (k = 0; k < 2; k++) {
    wave_format f = { 1, 2, tries[k], tries[k] * 4, 4, 16, 0 };
    e = w_open(&out, device, &f, 0, 0, 0);
    LOG("[sound] waveOutOpen, device %d, %u Hz: %d (0 is good)", (int)device, tries[k], e);
    if (!e) break;
  }
  if (e) return 0;
  for (int i = 0; i < BUFFERS; i++) {
    memset(&header[i], 0, sizeof header[i]);
    header[i].data = (char *)samples[i];
    header[i].length = FRAMES * 4;
    if ((e = w_prepare(out, &header[i], sizeof header[i]))) { LOGE("[sound] waveOutPrepareHeader: %d", e); w_close(out); return 0; }
    header[i].flags |= DONE;
  }
  if (music && mute) LOG("[sound] mute off: %d", mute(media, 0) & 0xFF);
  for (int i = 0; ; i = (i + 1) % BUFFERS) {
    u32 t = GetTickCount();
    volatile DWORD *flags = &header[i].flags;
    if (written > BUFFERS && (*flags & DONE)) { int all = 1; for (int j = 0; j < BUFFERS; j++) all &= (int)(*(volatile DWORD *)&header[j].flags & DONE); if (all) short_of++; }
    while (!(*flags & DONE)) {
      if (GetTickCount() - t > 3000) { LOGE("[sound] the output has stopped taking anything"); result = 0; goto done; }
      if (music ? !sound_ours : !info_ours) break;
      Sleep(3);
    }
    wishes();
    if (music) {
      if (!sound_ours) break;                          /* first: asking again would take the sound back from whoever has just got it */
      if (GetTickCount() - asked > 1000) { ask(resources); asked = GetTickCount(); }
      if (!sound_ours) break;
    } else {
      if (!info_ours) break;
      if (speaking() || info_kept) idle = GetTickCount();
      if (GetTickCount() - idle > 1500) break;
    }
    fill(samples[i], tries[k], music);
    header[i].flags &= ~(DWORD)DONE;
    if ((e = w_write(out, &header[i], sizeof header[i]))) { LOGE("[sound] waveOutWrite: %d", e); result = 0; break; }
    if (++written % 3000 == 0) LOGD("[sound] 30 s played; the output ran dry %u times; waiting: %u, %u, %u frames", short_of, waiting(0), waiting(1), waiting(2));
  }
done:
  if (w_reset) w_reset(out);
  if (w_unprepare) for (int i = 0; i < BUFFERS; i++) w_unprepare(out, &header[i], sizeof header[i]);
  LOG("[sound] waveOutClose: %d, %u ms were played", w_close(out), written * 10);
  return result;
}

static DWORD sound_thread(void *unused)
{
  int failed = 0;
  (void)unused;
  Sleep(1200);
  HANDLE dll = dll_load("coredll.dll");
  w_open = dll_function(dll, "waveOutOpen"); w_close = dll_function(dll, "waveOutClose");
  w_prepare = dll_function(dll, "waveOutPrepareHeader"); w_unprepare = dll_function(dll, "waveOutUnprepareHeader");
  w_write = dll_function(dll, "waveOutWrite"); w_reset = dll_function(dll, "waveOutReset");
  int asks = find_owner();
  if (!asks) LOGE("[sound] nobody to ask for the car's sound: there will be none");
  else for (int i = 0; i < 6; i++) sound_device(i, "type");
  ready = asks && w_open && w_close && w_prepare && w_write;
  for (;;) {
    WaitForSingleObject(wake, 100);
    if (!ready) { if (wish_new) { wish_new = 0; answer(AA_FOCUS_LOSS, 0); } continue; }
    wishes();
    int music = 0, second = info_ours;
    if (failed > 5) { music = second = 0; }
    if (music) {
      failed = play_on(1) ? 0 : failed + 1;
      if (!sound_ours) LOG("[sound] stopped, the car is told: %d", stopped(resources) & 0xFF);
    } else if (second) {
      failed = play_on(0) ? 0 : failed + 1;
      if (info_ours && !info_kept) { LOG("[sound] the second output is given back: %d", give_info ? give_info(resources) & 0xFF : -1); info_ours = 0; }
    } else for (int i = 0; i < AA_STREAMS; i++) if (waiting(i)) {      /* nowhere to play it */
      static u32 told;
      if (GetTickCount() - told > 5000) { told = GetTickCount(); LOG("[sound] %s from the phone is not played: the car's sound is another's", names[i]); }
      rings[i].out = rings[i].in; rings[i].playing = 0;
    }
    if (failed == 5) { failed++; LOGE("[sound] given up until the app is started again"); }
    if (failed) Sleep(500);
  }
  return 0;
}

void sound_focus(int w) { wish = w; wish_new = 1; SetEvent(wake); }
void sound_quiet(void) { quiet = 1; SetEvent(wake); }
void sound_start(void)
{
  lock_init(&lk);
  wake = CreateEventW(0, 0, 0, 0);
  thread_start("sound", sound_thread, 0, 0, 235);
}
