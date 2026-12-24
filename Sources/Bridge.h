#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
 const float *left,*right;
 int frames;
 double hz,bpm,anchor,gain,confidence;
} CPClip;
typedef struct {
 double other,tempo,parked;
 int manual,secondPlaying,following,manualSwap;
} CPDesk;
typedef struct {double speed,remaining,gain; int returning;} CPDrive;
CPDrive driveState(void);
typedef struct {
 double speed,next,from,to,trim,tempo;
 int key,gain,bars;
} CPMixSettings;
CPMixSettings mixSettings(void);
int mixExcerpt(CPClip a,CPClip b,void* raw,double start,CPMixSettings settings,int review,float* dst,int capacity);
void setAssist(int key,int gain,int bars);
void setClassic(void* raw);
void setLocalTrim(void* raw,double gain);
double localTrim(CPClip a,CPClip b,double out,double full);
int returnTempo(int bars);
int resetOverlap(void);
CPDesk deskState(void);
int manualMode(int on);
void moveFader(double position);
int takeOverMix(void);
int leaveMix(void);
void playManual(int live,int play);
void scrubDeck(int live,double seconds);
int latchTempo(int on);
void monitorSource(CPClip clip,double seconds,double speed);
void monitorPosition(double seconds);
void monitorKey(int enabled);
void monitorVolume(float gain);
double monitorTime(void);
void monitorRender(float *left,float *right,int frames,double sampleRate);
void inspectClip(CPClip audio, double *stats, float *wave, int count, unsigned char *bands);
void cpPitch(CPClip audio,double *values);
typedef struct {double time,other,progress,wait; int playing,swapped,queued,preview; double scheduled; int onHold; double mixBPM;} CPState;
int startPreview(void);
int startRehearsal(void);
int loopRehearsal(void);
int flipDeckSides(void);
void selectLiveSide(int side);
void setDeckControls(int side,float level,double rate);
int takeQueuedDeck(void);
int takeQueuedDeckAt(double);
void stopPreview(void);
double cueEnd(void *p);
void loadA(CPClip a);
void *prepareIntro(CPClip b,double outgoingBPM,int bars,int sync);
typedef struct {const short *data; int frames;} CPParts;
typedef struct {double start,entry; int rootA,rootB,mode,seed,edgeBars,layers;} CPRecipe;
typedef struct {double fit,level,pulse,bass,peak,voice;} CPGrade;
typedef struct {int kind,target; float beats,amount;} CPBreak;
void *compose(CPClip a,CPClip b,CPParts x,CPParts y,CPRecipe recipe,const CPBreak *effects,int count,int *selected,int *hasHook,float *overview,int bins);
double flattenBlend(CPClip from,CPClip to,double startAt,void *raw);
int printFrames(void *p);
void printStereo(void *p,int offset,int count,float *out);
void freeIntro(void *p);
void cpSurvey(CPClip,CPParts,double start,int beats,float *energy);
double cpLoop(CPClip,CPParts,int role,double start,int frames,float *out,double *pitch);
void *cpSong(int frames);
void cpDestroySong(void*);
void cpPlace(void*,int lane,const float *pcm,int count,int offset,float gain,int tail);
void cpListen(void*,int mask);
void cpSeek(void*,int frame);
int cpPosition(void*);
void cpHear(void*,float *left,float *right,int count);
void cpBounce(void*,int mask,int start,int count,float *out);
void queueDeck(CPClip b,void *p,double start,int hold);
void loadB(CPClip b,void *p);
int removeB(void);
void setPlaying(int value);
void seekTo(double seconds);
void mixSoon(void);
int armMix(int enabled);
void setBlendStart(double t);
CPState readState(void);
void render(float *left,float *right,int frames);
void styleBlend(void *raw,CPClip a,CPClip b,CPParts parts,double start,int style,int layer,float amount);
void prepareComparison(void *raw,CPClip a,CPClip b,double start);
int startComparison(void);
int comparisonLead(void *raw);
int comparisonFrames(void *raw);
void comparisonStereo(void *raw,float *dest);
void *inspectorNew(const int16_t*,const int16_t*,int);
void inspectorFree(void*);
void inspectorPeaks(void*,float*,int);
void inspectorSet(void*,int,int,int,int,int,int);
int inspectorPosition(void*,int*);
void inspectorRender(void*,float*,float*,int);
void waveDetail(CPClip audio,float *out,int bins);
#ifdef __cplusplus
}
#endif
