#include "PhraseClock.hpp"
#include <algorithm>
#include <cmath>
#include <mutex>
using namespace std;
namespace {
mutex gate;
CPClip a={},b={};
Intro *intro=nullptr;
double pos=0,start=0,planned=-1;
int cursor=0;
bool held=false,playing=false,swapped=false;
Stereo bassA={},bassB={};
struct Audition {
 int frame=-1,lead=0,tail=0;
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
Stereo frame(){
 Stereo x=sample(a,pos);
 x.l*=a.gain;x.r*=a.gain;
 pos+=1./clockHz;
 if(intro && !held && pos-1./clockHz>=start-.5/clockHz){
  auto y=intro->pcm[cursor];
  if(intro->printed){
   // Live override can begin on a different phrase. Blend from the live deck
   // over the first bar, then continue with the chosen print.
   float wet=abs(start-intro->start)<.001 ? 1.f:ramp(float(cursor/48000.),0.f,float(240./a.bpm));
   x=x*(1-wet)+y*wet;
  } else {
   if(!intro->styled.empty() && abs(start-intro->start)<.0001)x=intro->styled[cursor];
   else x=cross(x,y,b.gain,*intro,cursor,bassA,bassB);
  }
  if(++cursor==intro->pcm.size()){
   pos=intro->end;a=b;b={};intro=nullptr;cursor=0;swapped=true;
  }
 }
 if(pos>=duration() && (!intro || held))playing=false;
 return {limit(x.l),limit(x.r)};
}
// A separate transport reads the same clip buffers. Never advance a live
// cursor, transfer deck ownership or send a swap notification during preview.
Stereo previewFrame(){
 if(preview.comparing){
    auto v=intro->review[preview.frame++];
    if(preview.frame>=intro->review.size())preview.frame=-1;
    return {limit(v.l),limit(v.r)};
 }
 const int i=preview.frame-preview.lead;
 const int n=int(intro->pcm.size());
 const double t=planned+i/double(clockHz);
 Stereo x={};
 if(i<0)x=sample(a,t)*a.gain;
 else if(i>=n)x=sample(b,intro->end+(i-n)/double(clockHz))*b.gain;
 else if(intro->printed)x=intro->pcm[i];
 else if(!intro->styled.empty())x=intro->styled[i];
 else x=cross(sample(a,t)*a.gain,intro->pcm[i],b.gain,*intro,i,preview.lowA,preview.lowB);
 float fade=clamp(min(preview.frame/960.f,(n+preview.tail-i)/4800.f),0.f,1.f);
 if(++preview.frame>=preview.lead+n+preview.tail)preview.frame=-1;
 return {limit(x.l*fade),limit(x.r*fade)};
}
}
int startPreview(){
 lock_guard<mutex> l(gate);
 if(!intro || playing || cursor || swapped || planned<0 || !b.hz)return 0;
 preview={};
 preview.frame=0;
 preview.lead=intro->printed ? 0:int(min(4.,planned)*clockHz);
 preview.tail=intro->printed ? 0:int(clamp(b.frames/b.hz-intro->end,0.,6.)*clockHz);
 return 1;
}
void stopPreview(){lock_guard<mutex> l(gate);preview.frame=-1;}
void loadA(CPClip c){
 lock_guard<mutex> l(gate);
 preview.frame=-1;
 a=c;b={};pos=0;playing=swapped=false;intro=nullptr;cursor=0;
}
void queueDeck(CPClip c,void* p,double at,int hold){
 lock_guard<mutex> l(gate);preview.frame=-1;b=c;intro=(Intro*)p;planned=at;held=hold;schedule(false);
}
void loadB(CPClip c,void* p){queueDeck(c,p,-1,0);}
int removeB(){lock_guard<mutex> l(gate);if(swapped || cursor)return 0;preview.frame=-1;b={};intro=nullptr;return 1;}
void setPlaying(int v){
 lock_guard<mutex> l(gate);
 preview.frame=-1;
 if(v && !cursor && pos>=duration()){pos=0;schedule(false);}
 playing=v && a.hz;
}
void seekTo(double t){
 lock_guard<mutex> l(gate);preview.frame=-1;pos=clamp(t,0.,max(0.,duration()-.01));schedule(false);
}
void setBlendStart(double t){lock_guard<mutex> l(gate);if(intro && !cursor){planned=t;schedule(false);}}
int armMix(int enabled){
 lock_guard<mutex> l(gate);
 if(!intro || cursor || swapped || preview.frame>=0 || (enabled && planned<pos))return 0;
 held=!enabled;schedule(false);return 1;
}
void mixSoon(){lock_guard<mutex> l(gate);if(!cursor){held=false;schedule(true);}}
CPState readState(){
 lock_guard<mutex> l(gate);
 bool listen=preview.frame>=0 && intro;
 int index=listen ? preview.frame-preview.lead:cursor;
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
 if(!l || (!playing && preview.frame<0)){fill_n(left,frames,0);fill_n(right,frames,0);return;}
 for(int i=0;i<frames;i++){
  Stereo v=preview.frame>=0?previewFrame():(playing?frame():Stereo{});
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
 if(!intro || playing || cursor || swapped || planned<0 || intro->review.empty())return 0;
 preview={};preview.frame=0;preview.lead=intro->reviewLead;preview.comparing=true;
 return 1;
}
int comparisonFrames(void *raw){return ((Intro*)raw)->review.size();}
void comparisonStereo(void *raw,float *dest) {
 for(auto s:((Intro*)raw)->review){*dest++=s.l;*dest++=s.r;}
}
