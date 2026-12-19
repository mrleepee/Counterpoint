#include "Bridge.h"
#include <Accelerate/Accelerate.h>
#include <algorithm>
#include <numeric>
#include <vector>
#include <cmath>
using namespace std;
namespace {
constexpr int fps=200;
struct Pulse {double bpm,anchor,confidence;};
double correlate(const vector<float>& x,double lag) {
 int d=int(lag);double f=lag-d,s=0;
 for(int i=0;i+d+1<x.size();++i)s+=x[i]*(x[i+d]*(1-f)+f*x[i+d+1]);
 return s;
}
Pulse tempo(vector<float> &x) {
 double mean=accumulate(x.begin(),x.end(),0.)/x.size();
 for(float &v:x)v=clamp(v-mean,0.,max(1e-9,mean*6));
 double total=correlate(x,0)+1e-12,best=-1,bpm=120;
 for(int i=750;i<=1700;i++){
  double t=120000./i;
  double s=correlate(x,t)+.82*correlate(x,t*2)+.65*correlate(x,t*4)+.45*correlate(x,t*8);
  s*=1-.16*pow(log2(i/1180.),2);
  if(s>best){best=s;bpm=i*.1;}
 }
 double fit=-1,phase=0,chosen=bpm;
 for(int k=-40;k<=40;k++){
  double b=bpm+.01*k,beat=12000/b;
  vector<double> bins(256);
  for(int j=0;j<x.size();j++)bins[int(j*256/beat)%256]+=x[j];
  for(int j=0;j<256;j++){
   double score=0;
   for(int m=-12;m<=12;m++)score+=bins[(j+m+256)%256]*(13-abs(m));
   if(score>fit){fit=score;phase=j*beat/256;chosen=b;}
  }
 }
 double period=12000/chosen;
 double bars[4]={};
 for(int i=0;i<x.size();i++){
  int n=round((i-phase)/period);
  if(n>=0&&abs(i-phase-period*n)<7)bars[n%4]+=x[i];
 }
 int first=max_element(bars,bars+4)-bars;
 double cue=phase+first*period;
 for(double i=cue;i<min(20.*fps,x.size()*.3);i+=4*period){
  int p=max(0,int(i)-8);
  if(*max_element(x.begin()+p,x.begin()+min(int(x.size()),p+18))>1.3*mean){cue=i;break;}
 }
 return {chosen, cue/fps, clamp((best/total-.30)/1.23,0.,1.)};
}
void harmony(CPClip a,double* stats) {
 constexpr int n=8192;
 auto fft=vDSP_create_fftsetup(13,kFFTRadix2);
 vector<float> re(n),im(n),win(n);
 vDSP_hann_window(win.data(),n,vDSP_HANN_DENORM);
 DSPSplitComplex z={re.data(),im.data()};
 double chroma[12]={};
 for(int j=0;j+n<a.frames;j+=max(n,a.frames/320)){
  for(int i=0;i<n;i++){re[i]=win[i]*(a.left[i+j]+a.right[i+j]);im[i]=0;}
  vDSP_fft_zip(fft,&z,1,13,FFT_FORWARD);
  auto mag=[&](int k){return re[k]*re[k]+im[k]*im[k];};
  for(int k=2;k<n/2-1 && k*a.hz/n<1900;k++){
   if(k*a.hz/n<58 || mag(k)<=mag(k-1)||mag(k)<mag(k+1)||mag(k)<.1)continue;
   double offset=.5*(mag(k+1)-mag(k-1))/(2*mag(k)-mag(k-1)-mag(k+1));
   int m=round(69+12*log2((k+offset)*a.hz/n/440));
   chroma[m%12]+=pow(mag(k),.36);
  }
 }
 vDSP_destroy_fftsetup(fft);
 double avg=accumulate(chroma,chroma+12,0.)/12;
 double norm=1e-9;
 for(double v:chroma)norm+=(v-avg)*(v-avg);
 for(int k=0;k<12;k++)stats[6+k]=(chroma[k]-avg)/sqrt(norm);
}
}
void inspectClip(CPClip a,double *s,float *wave,int count,unsigned char *bands) {
 vector<float> onset;
 double prev[3]={},low=0,mid=0,rms=0,treble=0;
 int n=int(a.frames*double(fps)/a.hz);
 for(int i=0;i<n;i++){
  double e[3]={};int start=int(i*a.hz/fps),end=int((i+1)*a.hz/fps);
  for(int j=start;j<end;j++){
   double v=(a.left[j]+a.right[j])*.5;
   low+=.020*(v-low);mid+=.23*(v-mid);
   e[0]+=low*low;e[1]+=(mid-low)*(mid-low);e[2]+=(v-mid)*(v-mid);
   rms+=v*v;
  }
  treble+=e[2];
  int k=int((long long)i*count/n);
  wave[k]=max(wave[k],float(sqrt((e[0]+e[1]+e[2])/(end-start))));
  double flux=0;
  for(int b=0;b<3;b++){
   double v=log1p(500*sqrt(e[b]/(end-start)));
   flux+=max(0.,v-prev[b])*(b==0?1.45:1.);
   prev[b]=.58*v+.42*prev[b];
  }
  onset.push_back(flux);
  auto out=bands+(i/5)*4;
  for(int b=0;b<3;b++)out[b]=max(out[b],(unsigned char)min(255.,360*sqrt(sqrt(e[b]/(end-start)))));
  out[3]=max(out[3],(unsigned char)min(255.,84*flux));
 }
 auto pulse=tempo(onset);
 s[0]=pulse.bpm;s[1]=pulse.anchor;s[2]=pulse.confidence;
 s[3]=sqrt(rms/a.frames);s[4]=sqrt(treble/(rms+1e-9));
 s[5]=accumulate(onset.begin(),onset.end(),0.)/n;
 harmony(a,s);
}
void cpPitch(CPClip audio,double *values){
 double s[18]={};harmony(audio,s);copy(s+6,s+18,values);
}
