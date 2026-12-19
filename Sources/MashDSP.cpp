#include "PhraseClock.hpp"
#include <atomic>
#include <array>
using namespace std;
void stretch(Intro&,CPClip,double);

namespace {
enum Role {Drums, Bass, Tops, Music, Voice, Percussion};
Stereo part(CPClip c,Components p,int role,double t) {
    if(role==Music)return sample(c,t)-p.read(t,0)-p.read(t,1)-p.read(t,2);
    return p.read(t,role==Bass ? 1:role==Voice ? 2:0);
}
struct Bandpass {
    Stereo low{},high{};
    float a,b;
    Bandpass(float lo,float hi):a(1-expf(-6.283185f*lo/48000)),b(1-expf(-6.283185f*hi/48000)){}
    Stereo next(Stereo v){
        low+=(v-low)*a;
        auto y=v-low;
        high+=(y-high)*b;
        return high;
    }
};
float power(Stereo v){return (v.l*v.l+v.r*v.r)*.5f;}
}
// Six activity measures per beat. Tops and mid percussion come from the drum stem.
void cpSurvey(CPClip c,CPParts parts,double start,int beats,float *energy){
    Components p{parts};
    for(int k=0;k<beats;k++){
        double t=start+k*60/c.bpm;
        double e[6]={};
        for(int j=0;j<768;j++){
            double s=t+(j+.5)/768.*60/c.bpm;
            auto d=p.read(s,0),b=p.read(s,1),v=p.read(s,2);
            e[0]+=power(d);e[1]+=power(b);
            e[2]+=power(d-p.read(s-1./44100,0));
            e[3]+=power(sample(c,s)-d-b-v);e[4]+=power(v);
            e[5]+=power(d-p.read(s-6./44100,0));
        }
        for(int r=0;r<6;r++)energy[6*k+r]=sqrt(e[r]/768.);
    }
}

// Read eight bars into a common clock, retaining stereo phase across the channels.
double cpLoop(CPClip c,CPParts parts,int role,double start,int frames,float *out,double *pitch){
    Components p{parts};
    const int source=lround(8*240/c.bpm*clockHz);
    const bool pitched=role==Bass || role==Voice || role==Music;
    const int n=pitched ? source:frames;
    const float hp[]={25,26,5200,190,115,480};
    const float lp[]={6000,620,19500,15500,17000,3800};
    const float level[]={.077,.071,.019,.051,.064,.029};
    Bandpass filter(hp[role],lp[role]),second(hp[role],lp[role]);
    vector<float> left(n),right(n);
    for(int j=0;j<n;j++){
        double t=start+double(j)*source/(n*double(clockHz));
        auto y=second.next(filter.next(part(c,p,role,t)));
        left[j]=y.l;right[j]=y.r;
    }
    CPClip clip{left.data(),right.data(),n,double(clockHz),c.bpm,0,1,1};
    if(pitched)cpPitch(clip,pitch);
    Intro timed;
    timed.cue=0;
    timed.pcm.resize(frames);
    if(pitched && abs(n-frames)>36)stretch(timed,clip,double(n)/frames);
    else for(int i=0;i<frames;i++)timed.pcm[i]={left[min(i,n-1)],right[min(i,n-1)]};
    double e=0,peak=0;
    for(auto y:timed.pcm){e+=power(y);peak=max(peak,double(max(abs(y.l),abs(y.r))));}
    double rms=sqrt(e/frames);
    float gain=min({level[role]/(rms+1e-10),0.65/(peak+1e-10),c.gain*7});
    for(int i=0;i<frames;i++){
        float w=unit(i/144.f)*unit((frames-i)/480.f);
        if(role==Bass || role==Music)w*=.76f+.24f*unit(fmod(i*32./frames,1.)*4);
        auto y=timed.pcm[i]*(w*gain);
        out[2*i]=y.l;out[2*i+1]=y.r;
    }
    return rms*gain;
}
namespace {
struct Song {
    int length;
    array<vector<Stereo>,5> tracks;
    atomic<int> cursor{0},mask{31};
    array<float,5> weights{1,1,1,1,1};
    explicit Song(int n):length(n){
        for(auto& track:tracks)track.resize(n);
    }
    Stereo at(int i,const array<float,5>& gain)const {
        if(i<0 || i>=length)return {};
        Stereo v{};
        for(int k=0;k<5;k++)v+=tracks[k][i]*gain[k];
        float f=1.23f*unit(i/1800.f)*unit((length-i)/22000.f);
        return {tanhf(v.l)*f,tanhf(v.r)*f};
    }
};
}
void* cpSong(int frames){return new Song(frames);}
void cpDestroySong(void* raw){delete (Song*)raw;}
void cpPlace(void* raw,int lane,const float* pcm,int count,int offset,float gain,int tail){
    auto& song=*(Song*)raw;
    auto& dest=song.tracks[lane];
    for(int i=0;i<count && i+offset<song.length;i++){
        Stereo y{pcm[2*i],pcm[2*i+1]};
        float f=gain;
        if(tail==2)f*=.18f+.82f*ramp(i/float(count),0,.88f);
        if(tail==3)f*=1-ramp(i/float(count),.68f,.985f);
        dest[offset+i]+=y*f;
        if(tail==1 && i>count*7/8){
            for(int j=1;j<=6;j++){
                int k=offset+i+lround(j*count*.75/32.);
                if(k>=song.length)break;
                f*=.52f;
                dest[k]+=(j%2 ? Stereo{y.r,y.l*.45f}:Stereo{y.l*.5f,y.r})*(f*ramp(i/float(count),.875f,.90f));
            }
        }
    }
}
void cpListen(void* raw,int mask){((Song*)raw)->mask=mask;}
void cpSeek(void* raw,int frame){auto s=(Song*)raw;s->cursor=clamp(frame,0,s->length);}
int cpPosition(void* raw){return ((Song*)raw)->cursor.load();}
void cpHear(void* raw,float* l,float* r,int count){
    auto& s=*(Song*)raw;
    int mask=s.mask.load(),start=s.cursor.load();
    for(int j=0;j<count;j++){
        for(int k=0;k<5;k++)s.weights[k]+=((mask>>k&1)-s.weights[k])*.009f;
        auto y=s.at(start+j,s.weights);
        l[j]=y.l;r[j]=y.r;
    }
    s.cursor.compare_exchange_strong(start,min(s.length,start+count));
}
void cpBounce(void* raw,int mask,int start,int count,float* out){
    auto& s=*(Song*)raw;
    array<float,5> weights{};
    for(int k=0;k<5;k++)weights[k]=mask>>k&1;
    for(int j=0;j<count;j++){
        auto v=s.at(start+j,weights);
        out[j*2]=v.l;out[j*2+1]=v.r;
    }
}
