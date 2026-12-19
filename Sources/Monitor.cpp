#include "Elastic.hpp"
#include <algorithm>
#include <mutex>

// A private playback head for the headphone device. It never advances the
// mixer or touches the master callback's mutex. Swift retains the active clip.
namespace {
std::mutex phoneGate;
CPClip cue{};
Elastic elastic;
bool key=false;
double head=0,speed=1;
float level=.35f,gain=0;
}
void monitorSource(CPClip clip,double seconds,double rate){
    std::lock_guard<std::mutex> l(phoneGate);
    elastic.reset();cue=clip;head=std::max(0.,seconds);speed=rate;gain=0;
}
void monitorPosition(double seconds){
    std::lock_guard<std::mutex> l(phoneGate);
    head=std::max(0.,seconds);gain=0;
}
void monitorKey(int enabled){
    std::lock_guard<std::mutex> l(phoneGate);key=enabled;elastic.reset();
}
void monitorVolume(float value){
    std::lock_guard<std::mutex> l(phoneGate);
    level=std::clamp(value,0.f,1.f);
}
double monitorTime(){
    std::lock_guard<std::mutex> l(phoneGate);
    return head;
}
void monitorRender(float *left,float *right,int frames,double sampleRate){
    std::unique_lock<std::mutex> l(phoneGate,std::try_to_lock);
    if(!l || !cue.hz || sampleRate<=0){
        std::fill_n(left,frames,0);std::fill_n(right,frames,0);return;
    }
    for(int i=0;i<frames;i++){
        gain+=std::clamp(level-gain,-.0025f,.0025f);
        auto v=elastic.process(head*sampleRate,speed,key,[&](double i){
            return sample(cue,i/sampleRate);
        })*(gain*cue.gain);
        left[i]=std::clamp(v.l,-.98f,.98f);
        right[i]=std::clamp(v.r,-.98f,.98f);
        if(head<cue.frames/cue.hz)head+=speed/sampleRate;
    }
}
