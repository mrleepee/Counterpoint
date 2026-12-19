#include "PhraseClock.hpp"
#include "Breakdown.hpp"
#include <memory>
using namespace std;
void stretchLayers(Intro&,CPClip,double,Components,vector<Stereo>*,int);

namespace {
struct HighPass {
    Stereo low{};
    Stereo process(Stereo x,float coefficient) {
        low+=(x-low)*coefficient;
        return x-low;
    }
};

// Find a beat-aligned vocal fragment near OUT. Prefer the live phrase,
// then search the preceding two bars. Reject quiet separation residue.
double hookStart(Components parts,double start,double beat,double gain){
    double best=.00018,at=-1;
    for(int back=0;back<=8;back++){
        double t=start-back*beat;
        if(t<0)break;
        double power=0;
        for(int j=0;j<500;j++){
            auto v=parts.read(t+beat*j/500,2)*gain;
            power+=(v.l*v.l+v.r*v.r)/1000;
        }
        power/=1+.32*back;
        if(power>best){best=power;at=t;}
    }
    return at;
}
Stereo loop(Components parts,double t,double beat,double hook) {
    if(hook<0)return {};
    double phase=fmod(t,beat);
    float edge=ramp(phase,0,.009)*ramp(beat-phase,0,.015);
    return parts.read(hook+phase,2)*edge;
}
}

void* compose(CPClip a,CPClip b,CPParts x,CPParts y,CPRecipe recipe,const CPBreak *effects,int count,int *selected,int *hasHook,float *overview,int bins){
    auto out=make_unique<Intro>();
    const int bars=clamp(recipe.edgeBars,2,16);
    const double beat=60/a.bpm,duration=bars*4*beat;
    const int n=lround(duration*clockHz);
    out->printed=true;out->sync=true;out->start=recipe.start;
    out->cue=recipe.entry;out->dry=duration;out->pickup=0;
    out->pcm.resize(n);
    out->incoming.resize(n);
    Components from{x},to{y};
    vector<Stereo> rhythm(n);
    stretchLayers(*out,b,a.bpm/b.bpm,to,&rhythm,recipe.layers);
    const double hook=hookStart(from,recipe.start,beat,a.gain);
    *hasHook=hook>=0;
    int style=recipe.mode<0 ? (hook>=0?0:1):recipe.mode;
    if(style==0 && hook<0)style=1;
    if(!x.data || !y.data)style=3;
    *selected=style;
    HighPass hats,voice,bassCut;
    Breakdown rack(a,from,recipe.start,hook,bars,effects,count);
    for(int i=0;i<n;i++){
        double t=i/double(clockHz),at=recipe.start+t;
        float u=float(i)/(n-1),beats=t/beat;
        Stereo dry=sample(a,at)*a.gain,in=out->pcm[i]*b.gain;
        Stereo mix,bed;
        if(style==3){
            bed=in*sinf(u*1.5707963f);
            mix=bassCut.process(dry,.021f)*cosf(u*1.5707963f)+bed;
        }else{
            // Same time-stretch alignment for B's full signal and foundation.
            // The complementary fade restores the untouched record at FULL.
            Stereo base=rhythm[i]*b.gain;
            // End the old vocal before revealing the new record.
            float reveal=ramp(u,style==1?.23f:.66f,.99f);
            Stereo top=hats.process(from.read(at,0),.41f)*a.gain;
            float release=1-ramp(u,.42f,.94f);
            bed=base+(in-base)*reveal;
            mix=bed+top*((recipe.layers&2 ? (style==1?.87f:.58f):0.f)*release);
            Stereo v{};
            if(style==0 && (recipe.layers&1)){
                // Let the first note breathe. Shorter replies leave room for the kicks.
                if(beats<1)v=loop(from,t,beat,hook);
                else if(beats<5){
                    float phase=beats-floorf(beats);
                    float end=beats<2?.72f:.48f;
                    float gate=ramp(phase,end,end-.16f);
                    v=loop(from,t,beat,hook)*(gate*powf(.77f,floorf(beats)));
                }
            }else if(style==2 && (recipe.layers&1))v=from.read(at,2);
            mix+=voice.process(v,.017f)*(a.gain*.94f*(1-ramp(u,.55f,.77f)));
            if(rack.active){
                mix=rack.process(t,bed,mix-bed,bed);
            }
        }
        float enter=ramp(i,0,240),leave=ramp(n-1-i,0,480);
        auto v=dry*(1-enter)+(mix*leave+in*(1-leave))*enter;
        out->pcm[i]=v;
        out->incoming[i]=(bed*leave+in*(1-leave))*enter;
        auto& peak=overview[(long long)i*bins/n];
        peak=max(peak,max(abs(v.l),abs(v.r)));
    }
    return out.release();
}
int printFrames(void *p){return ((Intro*)p)->pcm.size();}
void printStereo(void* p,int offset,int count,float* out){
    auto& intro=*(Intro*)p;
    auto& data=intro.styled.empty()?intro.pcm:intro.styled;
    for(int i=0;i<count;i++){
        auto s=data[offset+i];out[2*i]=s.l;out[2*i+1]=s.r;
    }
}
