#include "PhraseClock.hpp"
#include <algorithm>
#include <cmath>
using namespace std;
namespace {
// Find a waveform match near the target without accumulating timing errors.
double match(const vector<Stereo>& a,int at,CPClip b,int source,int n){
 double xy=0,xx=1e-8,yy=1e-8;
 for(int j=0;j<n;j+=10){
  auto x=a[at+j],y=sample(b,(source+j)/double(clockHz));
  float v=x.l+x.r,w=y.l+y.r;
  xy+=v*w;xx+=v*v;yy+=w*w;
 }
 return xy/sqrt(xx*yy);
}
int align(const vector<Stereo>& a,int at,CPClip b,int center,int n){
 int pos=center;double best=-2;
 auto check=[&](int i){
  double s=match(a,at,b,i,n)-abs(i-center)*.00014;
  if(s>best){best=s;pos=i;}
 };
 for(int i=-480;i<=480;i+=12)check(center+i);
 int coarse=pos;
 for(int i=-11;i<=11;i++)check(coarse+i);
 return pos;
}
}
void stretchLayers(Intro& out,CPClip b,double ratio,Components stems,vector<Stereo>* rhythm,int layers){
 constexpr int hop=1440,overlap=720;
 const int frames=out.pcm.size(),base=round(out.cue*clockHz);

 for(int at=0;at<frames;at+=hop){
  int center=base+int(round(at*ratio));
  int from=at && abs(ratio-1)>.0001 ? align(out.pcm,at,b,center,min(overlap,frames-at)) : center;
  for(int j=0;j<min(hop+overlap,frames-at);j++){
   auto v=sample(b,(from+j)/double(clockHz));
   double t=(from+j)/double(clockHz);
   auto& old=out.pcm[at+j];
   float w=at && j<overlap ? .5f-.5f*cosf(float(M_PI)*j/overlap) : 1.f;
   if(rhythm){auto& r=(*rhythm)[at+j]; r=r*(1-w)+((layers&4 ? stems.read(t,0):Stereo{})+(layers&8 ? stems.read(t,1):Stereo{}))*w;}
   old={old.l*(1-w)+v.l*w,old.r*(1-w)+v.r*w};
  }

  if(frames-at<=hop+overlap)break;
 }
 // The final grain may have wandered by up to 10 ms. Rejoin the
 // exact FULL sample without pulling the pitch of the last beat.
 out.end=out.cue+frames*ratio/clockHz;
 int tail=min(frames,overlap);
 for(int j=0;j<tail;j++){
    int i=frames-tail+j;
    double t=out.end-(tail-j)/double(clockHz);
    float w=.5f-.5f*cosf(float(M_PI)*(j+1)/tail);
    out.pcm[i]=out.pcm[i]*(1-w)+sample(b,t)*w;
    if(rhythm){
       auto& r=(*rhythm)[i];
       r=r*(1-w)+((layers&4 ? stems.read(t,0):Stereo{})+(layers&8 ? stems.read(t,1):Stereo{}))*w;
    }
 }
}
void stretch(Intro& out,CPClip b,double ratio){stretchLayers(out,b,ratio,{},nullptr,0);}
void* prepareIntro(CPClip b,double bpm,int bars,int sync){
 Intro* out=new Intro;
 out->sync=sync;
 out->cue=b.anchor;
 double ratio=sync?bpm/b.bpm:1;
 // A manual bar window sets the duration independently of time stretching.
 double length=min(bars>0 && bpm>0?bars*240./bpm:3.,(b.frames/b.hz-out->cue)*.7/ratio);
 out->pcm.resize(max(1,int(round(clockHz*length))));
 stretch(*out,b,ratio);
 return out;
}
void freeIntro(void* p){delete (Intro*)p;}
double cueEnd(void *p){return ((Intro*)p)->end;}
