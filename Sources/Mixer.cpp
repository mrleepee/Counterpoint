#include "PhraseClock.hpp"
#include "ManualDesk.hpp"
#include "Elastic.hpp"
#include "DeckFaders.hpp"
#include <algorithm>
#include <cmath>
#include <mutex>
using namespace std;
namespace {
// One transport for the audio device. Each export gets its own instance
// and shares only immutable clip samples and the prepared transition.
struct Transport {
mutex gate;
CPClip a={},b={};
Intro *intro=nullptr;
double pos=0,start=0,planned=-1;
double cursor=0;
DeckFader faders[2];
ManualDesk desk;
int side=0;
bool keyLock=false,autoGain=false;
int recovery=-1;
double trim=1;
TempoReturn returning;
Elastic heads[2],blendHead;
double liveRate(){return returning.active()?returning.rate():desk.rate(a,faders[side]);}
double nextTrim(){return autoGain && intro ? clamp(trim*intro->trim,.50,2.):1;}
void startReturn(TempoReturn& motion,double speed){
    motion.begin(speed,b.bpm,recovery);
}
void resetHeads(){for(auto& head:heads)head.reset();blendHead.reset();}

static constexpr int switchFrames=288;
int switchLeft=0;
Stereo switchTail[switchFrames]{};
bool held=false,playing=false,swapped=false;
bool jumped=false;
// Counts down while an abandoned mix fades back to the outgoing deck.
static constexpr int leaveFrames=clockHz/4;
int leaving=0;
Stereo bassA={},bassB={};
struct Audition {
 double frame=-1,tailRate=0;int lead=0,tail=0;
 bool comparing=false,repeatMix=false;
 Elastic song,transition;
 TempoReturn motion;
 bool tailStarted=false;
 Stereo lowA={},lowB={};
} preview;
double duration(){return a.hz?a.frames/a.hz:0;}
double length(){return intro?intro->pcm.size()/double(clockHz):0;}
void schedule(bool now){
 cursor=0;leaving=0;bassA=bassB={};
 if(!intro)return;
 double last=duration()-(intro->printed?intro->dry:length())-.18;
 double bar=240./a.bpm;
 double aligned=now?ceil((pos+.05-a.anchor)/bar):floor((last-a.anchor)/bar);
 double when=intro->sync?a.anchor+aligned*bar:(now?pos:last);
 if(!now && planned>=0 && planned<pos) {held=true;start=planned;return;}
 if(!now && planned>=pos && planned<=last)when=planned;
 start=max(pos,min(last,when));
}
float limit(float x){
 float m=abs(x);
 return m<.83f?x:copysignf(.83f+.16f*tanhf((m-.83f)/.16f),x);
}
static float split(float x,float &low,float cut){
 low+=.01945f*(x-low);
 return x-low*cut;
}
static Stereo cross(Stereo x,Stereo y,float gain,const Intro& data,int cursor,Stereo& leftLow,Stereo& rightLow){
  float t=float(cursor)/data.pcm.size();
  float f=cosf(t*float(M_PI_2)),g=sinf(t*float(M_PI_2))*gain;
  // Classic holds the new channel at half level through the first half.
  // A short entry ramp prevents a step at nonzero samples.
  if(data.classic){
    f=1-t;
    g=gain*max(.5f,t)*ramp(cursor,0,240);
  }
  float trade=clamp((t-.39f)*4.55f,0.f,1.f);
  float cut=data.sync?.94f:0;
  x={f*split(x.l,leftLow.l,cut*trade)+g*split(y.l,rightLow.l,cut*(1-trade)),
     f*split(x.r,leftLow.r,cut*trade)+g*split(y.r,rightLow.r,cut*(1-trade))};
  return x;
}
Stereo overlap(Stereo x,double phase,bool aligned,Stereo& lowA,Stereo& lowB){
 const float live=faders[side].gain*trim,idle=faders[1-side].gain*nextTrim();
 auto& head=preview.frame>=0 ? preview.transition:blendHead;
 const double speed=preview.frame>=0 ? desk.rate(a,faders[side]):liveRate();
 auto read=[&](double index){
    index=clamp(index,0.,double(intro->pcm.size()-1));
    return intro->printed || (aligned && !intro->styled.empty()) ?
        fadePrint(*intro,index,live,idle):interpolated(intro->pcm,index);
 };
 auto stretched=head.process(phase,speed,keyLock,read);
 if(intro->printed || (aligned && !intro->styled.empty())){
    float wet=aligned?1.f:ramp(phase/clockHz,0.f,240./a.bpm);
    return x*(1-wet)+stretched*wet;
 }
 return cross(x,stretched,b.gain*idle,*intro,int(phase),lowA,lowB);
}

Stereo byHand(){
    Stereo x{},y{};
    if(playing){
        x=heads[side].track(a,pos,liveRate(),keyLock)*(a.gain*faders[side].gain*trim);
        pos+=(returning.active()?returning.step():liveRate())/clockHz;
        if(pos>=duration())playing=false;
    }
    if(desk.running){
        y=heads[1-side].track(b,desk.second,desk.rate(b,faders[1-side]),keyLock)*(b.gain*faders[1-side].gain*nextTrim());
        desk.advance(b,desk.rate(b,faders[1-side]));
    }
    auto v=desk.blend(x,y,side);
    return {limit(v.l),limit(v.r)};
}
Stereo frame(){
 const double speed=liveRate();
 desk.advancePending();
 if(desk.follow && intro)desk.advance(b,desk.rate(b,faders[1-side]));
 Stereo x=heads[side].track(a,pos,liveRate(),keyLock)*(a.gain*faders[side].gain*trim);
 if(switchLeft>0){
    int i=switchFrames-switchLeft--;
    float w=ramp(i,0,switchFrames-1);
    x=switchTail[i]*(1-w)+x*w;
 }
 const bool mix=intro && !held && pos>=start-.5*speed/clockHz;
 pos+=speed/clockHz;
 if(returning.active())returning.step();
 if(mix){
  const Stereo dry=x;
  x=overlap(x,cursor,abs(start-intro->start)<.0001,bassA,bassB);
  cursor+=speed;
  if(leaving>0){
   const float w=ramp(leaving,0,leaveFrames);
   x=x*w+dry*(1-w);
   if(--leaving==0){cursor=0;held=true;bassA=bassB={};blendHead.reset();}
  }else if(cursor>=intro->pcm.size()){
   if(!intro->sync)desk.tempo=0;
   trim=nextTrim();
   returning={};
   if(intro->sync && !desk.tempo && recovery>=0){
       startReturn(returning,speed*a.bpm/b.bpm);
       faders[1-side].speed=faders[1-side].rate=1;
   }
   resetHeads();
   desk.park(a,pos,true);desk.manualSwap=false;
   pos=intro->end+(cursor-intro->pcm.size())/clockHz;
   a=b;b={};intro=nullptr;cursor=0;swapped=true;side=1-side;
  }
 }
 if(pos>=duration() && (!intro || held))playing=false;
 return {limit(x.l),limit(x.r)};
}

Stereo previewFrame(){
 if(preview.comparing){
    auto v=intro->review[int(preview.frame++)];
    if(preview.frame>=intro->review.size())preview.frame=-1;
    return {limit(v.l),limit(v.r)};
 }
 const double i=preview.frame-preview.lead,n=intro->pcm.size();
 const double t=planned+i/clockHz;
 Stereo x{};
 double rate=desk.rate(a,faders[side]);
 if(i>=n){
    if(!preview.tailStarted){
        preview.tailStarted=true;
        preview.song.reset();
        if(intro->sync && !desk.tempo)startReturn(preview.motion,rate*a.bpm/b.bpm);
    }
    rate=preview.motion.active()?preview.motion.step():(intro->sync && !desk.tempo && recovery>=0 ? 1:desk.rate(b,faders[1-side]));
    preview.tailRate=rate;
    x=preview.song.track(b,intro->end+(i-n)/clockHz,rate,keyLock)*(b.gain*faders[1-side].gain*nextTrim());
 }else{
    x=preview.song.track(a,t,rate,keyLock)*(a.gain*faders[side].gain*trim);
    if(i>=0)x=overlap(x,i,true,preview.lowA,preview.lowB);
 }
 float fade=clamp(min(preview.frame/960.,(n+preview.tail-i)/4800.),0.,1.);
 preview.frame+=rate;
 if(preview.frame>=preview.lead+n+preview.tail){
    if(preview.repeatMix){
        const int lead=preview.lead,tail=preview.tail;
        preview={};
        preview.frame=0;
        preview.lead=lead;
        preview.tail=tail;
        preview.repeatMix=true;
    }else preview.frame=-1;
 }
 return {limit(x.l*fade),limit(x.r*fade)};
}
int audition(bool context,bool repeatMix=false){
 lock_guard<mutex> l(gate);
 if(desk.active || !intro || playing || cursor || swapped || planned<0 || !b.hz)return 0;
 preview={};
 preview.frame=0;
 preview.repeatMix=repeatMix;
 if(context || !intro->printed){
    preview.lead=int(min(4.,planned)*clockHz);
    preview.tail=int(clamp(b.frames/b.hz-intro->end,0.,6.)*clockHz);
 }
 return 1;
}
void setAssist(int key,int gain,int bars){
 lock_guard<mutex> l(gate);
 keyLock=key;autoGain=gain;recovery=bars;
 if(!autoGain)trim=1;
}
CPDrive driveState(){
 lock_guard<mutex> l(gate);
 return {liveRate(),max(0.,returning.span-returning.elapsed),nextTrim(),returning.active()};
}
int resetOverlap(){
 lock_guard<mutex> l(gate);
 if(playing || !intro || !cursor || swapped || preview.frame>=0 || desk.active)return 0;
 jumped=true;pos=max(0.,start-4);planned=start;held=false;resetHeads();schedule(false);return 1;
}
int returnTempo(int bars){
 lock_guard<mutex> l(gate);
 if(!a.bpm || swapped || cursor || preview.frame>=0 || desk.active)return 0;
 double speed=liveRate();
 desk.tempo=0;desk.follow=false;desk.parkedID=nullptr;
 faders[side].speed=faders[side].rate=1;
 returning.begin(speed,a.bpm,bars);
 return 1;
}
CPDesk deskState(){
 lock_guard<mutex> l(gate);
 return {desk.second,desk.tempo,desk.parked,desk.active,desk.running,desk.follow,desk.manualSwap};
}
int latchTempo(int on){
 lock_guard<mutex> l(gate);
 if(cursor || swapped || preview.frame>=0)return 0;
 if(on){
    if(!intro || !intro->sync || !a.bpm || !b.bpm)return 0;
    desk.tempo=a.bpm*liveRate();returning={};
    if(desk.active && playing && desk.running)desk.align(a,b,pos);
 }else{
    desk.tempo=0;desk.follow=false;desk.parkedID=nullptr;
 }
 return 1;
}
int manualMode(int on){
 lock_guard<mutex> l(gate);
 if(!intro || cursor || swapped || preview.frame>=0)return 0;
 if(on && !desk.active){
    desk.active=true;desk.fader=desk.goal=side;
    desk.running=desk.follow && playing;
    if(!desk.follow)desk.second=intro->cue;
    desk.follow=false;held=true;
 }else if(!on && desk.active){
    bool take=side ? desk.goal<.5:desk.goal>.5;
    if(take){
        bool running=desk.running;
        desk.park(a,pos,playing);
        trim=nextTrim();returning={};resetHeads();
        pos=desk.second;playing=running;
        a=b;b={};intro=nullptr;side=1-side;swapped=true;desk.manualSwap=true;
    }else{
        desk.active=false;desk.follow=desk.running && desk.tempo>0;
        desk.running=false;schedule(false);
    }
 }
 return 1;
}
// Position of the incoming record while its prepared overlap is playing.
double arriving(){
 const double elapsed=max(0.,cursor/double(clockHz));
 if(intro->printed && intro->pickup>0)return intro->cue+max(0.,elapsed-intro->pickup);
 return intro->cue+(intro->end-intro->cue)*min(1.,elapsed/length());
}
// Hand a running mix to the crossfader. Both records keep their place.
int takeOverMix(){
 lock_guard<mutex> l(gate);
 if(!intro || !cursor || leaving || swapped || !playing || preview.frame>=0 || desk.active)return 0;
 const double progress=min(1.,cursor/double(intro->pcm.size()));
 desk.second=arriving();
 if(intro->sync || intro->printed){desk.tempo=a.bpm*liveRate();returning={};}
 desk.align(a,b,pos);
 desk.active=desk.running=true;desk.follow=false;
 desk.fader=desk.goal=side ? 1-progress:progress;
 cursor=0;held=true;bassA=bassB={};jumped=true;resetHeads();
 return 1;
}
// Return to the outgoing record and keep the incoming one loaded on hold.
int leaveMix(){
 lock_guard<mutex> l(gate);
 if(!intro || !cursor || leaving || swapped || !playing || preview.frame>=0 || desk.active)return 0;
 if(pos+.5>=duration())return 0;
 leaving=leaveFrames;
 return 1;
}
void moveFader(double position){
 lock_guard<mutex> l(gate);
 if(desk.active){
    desk.goal=clamp(position,0.,1.);
    if(!playing && !desk.running)desk.fader=desk.goal;
 }
}
void playManual(int live,int play){
 lock_guard<mutex> l(gate);
 if(!desk.active)return;
 jumped=true;
 if(live){
    if(play && pos>=duration())pos=0;
    if(play && desk.running) {
        swap(pos,desk.second);desk.align(b,a,pos);swap(pos,desk.second);
    }
    playing=play;
 }else{
    if(play && desk.second>=b.frames/b.hz)desk.second=intro->cue;
    if(play && playing)desk.align(a,b,pos);
    desk.running=play;
 }
}
void scrubDeck(int live,double seconds){
 lock_guard<mutex> l(gate);
 if(cursor || swapped || preview.frame>=0)return;
 jumped=true;
 if(live){
    pos=clamp(seconds,0.,max(0.,duration()-.01));
    if(desk.active && desk.running){
        swap(pos,desk.second);desk.align(b,a,pos);swap(pos,desk.second);
    }
    if(desk.follow)desk.align(a,b,pos);
    if(!desk.active)schedule(false);
 }else if(desk.active){
    desk.second=clamp(seconds,0.,max(0.,b.frames/b.hz-.01));
    if(playing)desk.align(a,b,pos);
 }
}
int startPreview(){return audition(false);}
int startRehearsal(){return audition(true);}
int loopRehearsal(){return audition(true,true);}
int flipDeckSides(){
 lock_guard<mutex> l(gate);
 if(!a.hz || !b.hz || !intro || swapped || cursor || preview.frame>=0 || desk.active)return 0;
 // Keep each track with its gain ramp and time-stretch history.
 swap(faders[0],faders[1]);swap(heads[0],heads[1]);side=1-side;
 return 1;
}
void selectLiveSide(int value){
 lock_guard<mutex> l(gate);
 side=value?1:0;
}
void setDeckControls(int which,float level,double rate){
 lock_guard<mutex> l(gate);
 auto& f=faders[which?1:0];
 f.target=clamp(level,0.f,1.f);
 if(which==side && rate!=f.speed)returning={};
 f.speed=clamp(rate,.92,1.08);
 if(!playing && !desk.running && preview.frame<0)f.settle();
}
// An explicit deck Play is a direct take from IN, never a scheduled mix.
// Copy a short tail before the old Swift audio owner can be released.
int takeQueuedDeck(double at){
 lock_guard<mutex> l(gate);
 if(desk.active || !intro || cursor || swapped || preview.frame>=0 || !b.hz)return 0;
 switchLeft=playing?switchFrames:0;
 for(int i=0;i<switchLeft;i++)switchTail[i]=sample(a,pos+i*faders[side].rate/clockHz)*(a.gain*faders[side].gain);
 const double entry=at>=0 ? clamp(at,0.,max(0.,b.frames/b.hz-.01)):(desk.follow ? desk.second:intro->cue);
 trim=nextTrim();returning={};resetHeads();
 desk.park(a,pos,playing);pos=entry;a=b;b={};intro=nullptr;side=1-side;
 planned=-1;held=false;playing=true;start=0;
 return 1;
}
void stopPreview(){lock_guard<mutex> l(gate);preview.frame=-1;}
void loadA(CPClip c){
 lock_guard<mutex> l(gate);
 preview.frame=-1;
 jumped=true;trim=1;returning={};resetHeads();desk={};a=c;b={};pos=start=0;planned=-1;held=false;switchLeft=0;
 for(auto& f:faders)f.settle();
 playing=swapped=false;intro=nullptr;cursor=0;
}
void queueDeck(CPClip c,void* p,double at,int hold){
 lock_guard<mutex> l(gate);preview.frame=-1;b=c;intro=(Intro*)p;planned=at;held=hold;
 if(!intro->sync)desk.tempo=0;
 desk.queued(a,b,pos,intro->cue);schedule(false);
}
void loadB(CPClip c,void* p){queueDeck(c,p,-1,0);}
int removeB(){lock_guard<mutex> l(gate);if(desk.active || swapped || cursor)return 0;desk.follow=false;preview.frame=-1;b={};intro=nullptr;return 1;}
void setPlaying(int v){
 lock_guard<mutex> l(gate);
 preview.frame=-1;
 if(v && !cursor && pos>=duration()){jumped=true;pos=0;schedule(false);}
 playing=v && a.hz;
}
void seekTo(double t){
 lock_guard<mutex> l(gate);if(desk.active || swapped)return;
 preview.frame=-1;jumped=true;pos=clamp(t,0.,max(0.,duration()-.01));
 if(desk.follow)desk.align(a,b,pos);
 schedule(false);
}
void setBlendStart(double t){lock_guard<mutex> l(gate);if(intro && !cursor){planned=t;schedule(false);}}
int armMix(int enabled){
 lock_guard<mutex> l(gate);
 if(desk.active || !intro || cursor || swapped || preview.frame>=0 || (enabled && planned<pos))return 0;
 held=!enabled;schedule(false);return 1;
}
void mixSoon(){lock_guard<mutex> l(gate);if(!cursor){held=false;schedule(true);}}
CPState readState(){
 lock_guard<mutex> l(gate);
 bool listen=preview.frame>=0 && intro;
 double index=listen ? preview.frame-preview.lead:cursor;
 double elapsed=max(0.,index/double(clockHz));
 double display=listen?planned+index/double(clockHz):pos;
 double when=listen?planned:start;
 double incoming=0,progress=0;
 if(intro){
   progress=min(1.,elapsed/length());
   incoming=intro->cue+(intro->end-intro->cue)*progress+max(0.,elapsed-length());
   if(intro->printed && intro->pickup>0){
     incoming=intro->cue+max(0.,elapsed-intro->pickup);
     display=min(display,when+intro->dry);
   }
 }
 // The queued audio has already been stretched to A. Once the preview
 // reaches the landing, report the actual recovery speed of B instead.
 double mixBPM=0;
 if(intro && intro->sync && !desk.active && (listen || cursor>0)){
    mixBPM=listen ? a.bpm*desk.rate(a,faders[side]):a.bpm*liveRate();
    if(listen && preview.tailStarted)mixBPM=b.bpm*preview.tailRate;
 }
 CPState s={min(display,duration()),incoming,progress,intro?max(0.,when-display):0,
            playing,swapped,intro!=nullptr,listen,when,held,mixBPM};
 swapped=false;return s;
}
// A pause, seek or late buffer leaves a step in the waveform, heard as a click.
// Carry the size of that step and ease it out. New audio keeps its attack.
// Only the render thread touches these fields. Exports call frame() directly.
static constexpr int easeFrames=288;
int easeLeft=0,source=0;
Stereo last{},gap{};
void ease(Stereo from,Stereo to){
 gap={from.l-to.l,from.r-to.r};
 easeLeft=easeFrames;
}
Stereo eased(Stereo v){
 if(easeLeft>0){
    float w=ramp(easeLeft--,0,easeFrames);
    v={clamp(v.l+gap.l*w,-.99f,.99f),clamp(v.r+gap.r*w,-.99f,.99f)};
 }
 return last=v;
}
void render(float* left,float* right,int frames){
 unique_lock<mutex> l(gate,try_to_lock);
 if(!l){
    if(source>=0){source=-1;ease(last,{});}
    for(int i=0;i<frames;i++){auto v=eased({});left[i]=v.l;right[i]=v.r;}
    return;
 }
 for(int i=0;i<frames;i++){
  const int now=desk.active?((playing || desk.running)?1:0):preview.frame>=0?2:playing?1:0;
  Stereo v{};
  if(now){
    faders[0].step();faders[1].step();
    v=desk.active?byHand():preview.frame>=0?previewFrame():frame();
  }
  if(jumped || now!=source){ease(last,v);jumped=false;source=now;}
  v=eased(v);
  left[i]=v.l;right[i]=v.r;
 }
}

int startComparison(){
 lock_guard<mutex> l(gate);
 if(desk.active || !intro || playing || cursor || swapped || planned<0 || intro->review.empty())return 0;
 preview={};preview.frame=0;preview.lead=intro->reviewLead;preview.comparing=true;
 return 1;
}

};
Transport master;
}
void setClassic(void* raw){((Intro*)raw)->classic=true;}
void setLocalTrim(void* raw,double gain){((Intro*)raw)->trim=gain;}
void setAssist(int key,int gain,int bars){return master.setAssist(key,gain,bars);}
CPDrive driveState(){return master.driveState();}
int resetOverlap(){return master.resetOverlap();}
int returnTempo(int bars){return master.returnTempo(bars);}
CPDesk deskState(){return master.deskState();}
int latchTempo(int on){return master.latchTempo(on);}
int manualMode(int on){return master.manualMode(on);}
void moveFader(double position){return master.moveFader(position);}
int takeOverMix(){return master.takeOverMix();}
int leaveMix(){return master.leaveMix();}
void playManual(int live,int play){return master.playManual(live,play);}
void scrubDeck(int live,double seconds){return master.scrubDeck(live,seconds);}
int startPreview(){return master.startPreview();}
int startRehearsal(){return master.startRehearsal();}
int loopRehearsal(){return master.loopRehearsal();}
int flipDeckSides(){return master.flipDeckSides();}
void selectLiveSide(int value){return master.selectLiveSide(value);}
void setDeckControls(int which,float level,double rate){return master.setDeckControls(which,level,rate);}
int takeQueuedDeck(){return master.takeQueuedDeck(-1);}
int takeQueuedDeckAt(double at){return master.takeQueuedDeck(at);}
void stopPreview(){return master.stopPreview();}
void loadA(CPClip c){return master.loadA(c);}
void queueDeck(CPClip c,void* p,double at,int hold){return master.queueDeck(c,p,at,hold);}
void loadB(CPClip c,void* p){return master.loadB(c,p);}
int removeB(){return master.removeB();}
void setPlaying(int v){return master.setPlaying(v);}
void seekTo(double t){return master.seekTo(t);}
void setBlendStart(double t){return master.setBlendStart(t);}
int armMix(int enabled){return master.armMix(enabled);}
void mixSoon(){return master.mixSoon();}
CPState readState(){return master.readState();}
void render(float* left,float* right,int frames){return master.render(left,right,frames);}
int startComparison(){return master.startComparison();}

CPMixSettings mixSettings(){
    lock_guard<mutex> l(master.gate);
    auto& x=master.faders[master.side];
    auto& y=master.faders[1-master.side];
    return {master.liveRate(),y.speed,x.target,y.target,master.trim,master.desk.tempo,
            master.keyLock,master.autoGain,master.recovery};
}

// Render the selected pair at the current settings without starting or
// seeking the sound device. A long overlap gets its middle 20 seconds.
int mixExcerpt(CPClip a,CPClip b,void* raw,double start,CPMixSettings settings,int review,float* dst,int capacity){
    if(!a.hz || !b.hz || !raw || !dst || capacity<1 || settings.speed<=0)return 0;
    Transport job;
    job.loadA(a);
    job.setAssist(settings.key,settings.gain,settings.bars);
    job.setDeckControls(0,settings.from,settings.speed);
    // A held or recovering clock can exceed the manual slider range.
    job.faders[0].rate=job.faders[0].speed=settings.speed;
    job.setDeckControls(1,settings.to,settings.next);
    job.desk.tempo=settings.tempo;
    job.trim=settings.trim;
    job.queueDeck(b,raw,start,0);
    const double speed=job.liveRate(),mix=job.length()/speed;
    const double lead=min(start/speed,review ? max(0.,(20-mix)/2):32.);
    const double skip=review ? max(0.,(mix-20)/2):0;
    job.seekTo(max(0.,start-lead*speed));
    job.setPlaying(1);
    const int frames=min(capacity,int(round((review ? 20.:lead+mix+46)*clockHz)));
    int count=0;
    for(int k=-int(round(skip*clockHz));k<frames && job.playing;k++){
        auto v=job.frame();
        if(k<0)continue;
        float fade=ramp(k,0,review ? 6000:16000);
        dst[2*k]=v.l*fade;dst[2*k+1]=v.r*fade;
        count++;
    }
    const int end=min(count,review ? 13200:144000);
    for(int i=0;i<end;i++){
        float fade=ramp(i,0,end);
        dst[2*(count-1-i)]*=fade;
        dst[2*(count-1-i)+1]*=fade;
    }
    return count;
}

// Offline only. Mutates a fresh intro owned by the export job, never the live decks.
double flattenBlend(CPClip from,CPClip to,double startAt,void* raw){
 auto& data=*(Intro*)raw;
 if(!data.styled.empty())return data.end;
 Stereo low1={},low2={};
 for(int i=0;i<data.pcm.size();i++){
    auto x=sample(from,startAt+i/double(clockHz))*from.gain;
    data.pcm[i]=Transport::cross(x,data.pcm[i],to.gain,data,i,low1,low2);
 }
 return data.end;
}

// Called on the preparation queue, before this intro reaches the device.
// Use a fixed 20 s window, with the overlap centred where sources permit.
// A long mix gets a centred extract instead of a time-compressed rendition.
void prepareComparison(void *raw,CPClip from,CPClip to,double startAt){
 auto& data=*(Intro*)raw;
 const int n=int(data.pcm.size()),len=20*clockHz;
 const int pre=int(startAt*clockHz),post=max(0,int((to.frames/to.hz-data.end)*clockHz));
 int count=min(len,pre+n+post);
 int lead=clamp((count-n)/2,count-n-post,pre);
 data.reviewLead=lead;
 data.review.resize(count);
 Stereo l={},r={};
 double energy=0;
 for(int k=0;k<count;k++){
    int i=k-lead;
    Stereo x=sample(from,startAt+i/double(clockHz))*from.gain;
    Stereo v;
    if(i<0)v=x;
    else if(i>=n)v=sample(to,data.end+(i-n)/double(clockHz))*to.gain;
    else if(data.printed)v=data.pcm[i];
    else if(!data.styled.empty())v=data.styled[i];
    else v=Transport::cross(x,data.pcm[i],to.gain,data,i,l,r);
    data.review[k]=v*(ramp(k,0,6000)*ramp(count-k,0,13200));
    energy+=double(v.l)*v.l+double(v.r)*v.r;
 }
 float gain=clamp(.112*sqrt(2.*count/(energy+1e-10)),.35,2.0);
 for(auto& v:data.review)v=v*gain;
}
int comparisonLead(void *raw){return ((Intro*)raw)->reviewLead;}
int comparisonFrames(void *raw){return ((Intro*)raw)->review.size();}
void comparisonStereo(void *raw,float *dest) {
 for(auto s:((Intro*)raw)->review){*dest++=s.l;*dest++=s.r;}
}
