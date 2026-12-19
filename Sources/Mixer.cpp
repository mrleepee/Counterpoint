#include "PhraseClock.hpp"
#include "ManualDesk.hpp"
#include "DeckFaders.hpp"
#include <algorithm>
#include <cmath>
#include <mutex>
using namespace std;
namespace {
mutex gate;
CPClip a={},b={};
Intro *intro=nullptr;
double pos=0,start=0,planned=-1;
double cursor=0;
DeckFader faders[2];
ManualDesk desk;
int side=0;
constexpr int switchFrames=288;
int switchLeft=0;
Stereo switchTail[switchFrames]{};
bool held=false,playing=false,swapped=false;
Stereo bassA={},bassB={};
struct Audition {
 double frame=-1;int lead=0,tail=0;
 bool comparing=false;
 Stereo lowA={},lowB={};
} preview;
double duration(){return a.hz?a.frames/a.hz:0;}
double length(){return intro?intro->pcm.size()/double(clockHz):0;}
void schedule(bool now){
 cursor=0;bassA=bassB={};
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
float split(float x,float &low,float cut){
 low+=.01945f*(x-low);
 return x-low*cut;
}
Stereo cross(Stereo x,Stereo y,float gain,const Intro& data,int cursor,Stereo& leftLow,Stereo& rightLow){
  float t=float(cursor)/data.pcm.size();
  float f=cosf(t*float(M_PI_2)),g=sinf(t*float(M_PI_2))*gain;
  float trade=clamp((t-.39f)*4.55f,0.f,1.f);
  float cut=data.sync?.94f:0;
  x={f*split(x.l,leftLow.l,cut*trade)+g*split(y.l,rightLow.l,cut*(1-trade)),
     f*split(x.r,leftLow.r,cut*trade)+g*split(y.r,rightLow.r,cut*(1-trade))};
  return x;
}
Stereo overlap(Stereo x,double phase,bool aligned,Stereo& lowA,Stereo& lowB){
 const float live=faders[side].gain,idle=faders[1-side].gain;
 if(intro->printed || (aligned && !intro->styled.empty())){
    float wet=aligned?1.f:ramp(phase/clockHz,0.f,240./a.bpm);
    return x*(1-wet)+fadePrint(*intro,phase,live,idle)*wet;
 }
 return cross(x,interpolated(intro->pcm,phase),b.gain*idle,*intro,int(phase),lowA,lowB);
}

Stereo byHand(){
    Stereo x{},y{};
    if(playing){
        x=sample(a,pos)*(a.gain*faders[side].gain);
        pos+=desk.rate(a,faders[side])/clockHz;
        if(pos>=duration())playing=false;
    }
    if(desk.running){
        y=sample(b,desk.second)*(b.gain*faders[1-side].gain);
        desk.advance(b,desk.rate(b,faders[1-side]));
    }
    auto v=desk.blend(x,y,side);
    return {limit(v.l),limit(v.r)};
}
Stereo frame(){
 const double speed=desk.rate(a,faders[side]);
 desk.advancePending();
 if(desk.follow && intro)desk.advance(b,desk.rate(b,faders[1-side]));
 Stereo x=sample(a,pos)*(a.gain*faders[side].gain);
 if(switchLeft>0){
    int i=switchFrames-switchLeft--;
    float w=ramp(i,0,switchFrames-1);
    x=switchTail[i]*(1-w)+x*w;
 }
 const bool mix=intro && !held && pos>=start-.5*speed/clockHz;
 pos+=speed/clockHz;
 if(mix){
  x=overlap(x,cursor,abs(start-intro->start)<.0001,bassA,bassB);
  cursor+=speed;
  if(cursor>=intro->pcm.size()){
   if(!intro->sync)desk.tempo=0;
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
 if(i<0)x=sample(a,t)*(a.gain*faders[side].gain);
 else if(i>=n)x=sample(b,intro->end+(i-n)/clockHz)*(b.gain*faders[1-side].gain);
 else x=overlap(sample(a,t)*(a.gain*faders[side].gain),i,true,preview.lowA,preview.lowB);
 float fade=clamp(min(preview.frame/960.,(n+preview.tail-i)/4800.),0.,1.);
 preview.frame+=i<n?desk.rate(a,faders[side]):desk.rate(b,faders[1-side]);
 if(preview.frame>=preview.lead+n+preview.tail)preview.frame=-1;
 return {limit(x.l*fade),limit(x.r*fade)};
}
int audition(bool context){
 lock_guard<mutex> l(gate);
 if(desk.active || !intro || playing || cursor || swapped || planned<0 || !b.hz)return 0;
 preview={};
 preview.frame=0;
 if(context || !intro->printed){
    preview.lead=int(min(4.,planned)*clockHz);
    preview.tail=int(clamp(b.frames/b.hz-intro->end,0.,6.)*clockHz);
 }
 return 1;
}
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
    desk.tempo=a.bpm*faders[side].speed;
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
        pos=desk.second;playing=running;
        a=b;b={};intro=nullptr;side=1-side;swapped=true;desk.manualSwap=true;
    }else{
        desk.active=false;desk.follow=desk.running && desk.tempo>0;
        desk.running=false;schedule(false);
    }
 }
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
void selectLiveSide(int value){
 lock_guard<mutex> l(gate);
 side=value?1:0;
}
void setDeckControls(int which,float level,double rate){
 lock_guard<mutex> l(gate);
 auto& f=faders[which?1:0];
 f.target=clamp(level,0.f,1.f);
 f.speed=clamp(rate,.92,1.08);
 if(!playing && !desk.running && preview.frame<0)f.settle();
}
// An explicit deck Play is a direct take from IN, never a scheduled mix.
// Copy a short tail before the old Swift audio owner can be released.
int takeQueuedDeck(){
 lock_guard<mutex> l(gate);
 if(desk.active || !intro || cursor || swapped || preview.frame>=0 || !b.hz)return 0;
 switchLeft=playing?switchFrames:0;
 for(int i=0;i<switchLeft;i++)switchTail[i]=sample(a,pos+i*faders[side].rate/clockHz)*(a.gain*faders[side].gain);
 const double entry=desk.follow ? desk.second:intro->cue;
 desk.park(a,pos,playing);pos=entry;a=b;b={};intro=nullptr;side=1-side;
 planned=-1;held=false;playing=true;start=0;
 return 1;
}
void stopPreview(){lock_guard<mutex> l(gate);preview.frame=-1;}
void loadA(CPClip c){
 lock_guard<mutex> l(gate);
 preview.frame=-1;
 desk={};a=c;b={};pos=start=0;planned=-1;held=false;switchLeft=0;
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
 if(v && !cursor && pos>=duration()){pos=0;schedule(false);}
 playing=v && a.hz;
}
void seekTo(double t){
 lock_guard<mutex> l(gate);if(desk.active || swapped)return;
 preview.frame=-1;pos=clamp(t,0.,max(0.,duration()-.01));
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
 CPState s={min(display,duration()),incoming,progress,intro?max(0.,when-display):0,
            playing,swapped,intro!=nullptr,listen,when,held};
 swapped=false;return s;
}
void render(float* left,float* right,int frames){
 unique_lock<mutex> l(gate,try_to_lock);
 if(!l || (!playing && !desk.running && preview.frame<0)){fill_n(left,frames,0);fill_n(right,frames,0);return;}
 for(int i=0;i<frames;i++){
  faders[0].step();faders[1].step();
  Stereo v=desk.active?byHand():preview.frame>=0?previewFrame():(playing?frame():Stereo{});
  left[i]=v.l;right[i]=v.r;
 }
}

// Offline only. Mutates a fresh intro owned by the export job, never the live decks.
double flattenBlend(CPClip from,CPClip to,double startAt,void* raw){
 auto& data=*(Intro*)raw;
 if(!data.styled.empty())return data.end;
 Stereo low1={},low2={};
 for(int i=0;i<data.pcm.size();i++){
    auto x=sample(from,startAt+i/double(clockHz))*from.gain;
    data.pcm[i]=cross(x,data.pcm[i],to.gain,data,i,low1,low2);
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
    else v=cross(x,data.pcm[i],to.gain,data,i,l,r);
    data.review[k]=v*(ramp(k,0,6000)*ramp(count-k,0,13200));
    energy+=double(v.l)*v.l+double(v.r)*v.r;
 }
 float gain=clamp(.112*sqrt(2.*count/(energy+1e-10)),.35,2.0);
 for(auto& v:data.review)v=v*gain;
}
int startComparison(){
 lock_guard<mutex> l(gate);
 if(desk.active || !intro || playing || cursor || swapped || planned<0 || intro->review.empty())return 0;
 preview={};preview.frame=0;preview.lead=intro->reviewLead;preview.comparing=true;
 return 1;
}
int comparisonFrames(void *raw){return ((Intro*)raw)->review.size();}
void comparisonStereo(void *raw,float *dest) {
 for(auto s:((Intro*)raw)->review){*dest++=s.l;*dest++=s.r;}
}
