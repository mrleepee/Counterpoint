#pragma once
#include "PhraseClock.hpp"
#include <cstdint>

// All scheduling and synthesis runs on the preparation queue. Each lane ends
// at FULL, independently of its length and of the order the buttons were tapped.
class Breakdown {
    enum Kind { Spin, Rise, Echo, Tape, Chop, Bloom, Roll, Gap, Count };
    enum Target { Record, Vocal, Drums, Master, Outgoing, Incoming };
    struct Lane {
        int target=0;
        double length=0;
        float depth=0;
        Stereo low{};
        Stereo high(Stereo v,float k) {low+=(v-low)*k;return v-low;}
    };
    std::array<Lane,Count> lanes{};
    CPClip clip;
    Components parts;
    double start,beat,total,hook;
    uint32_t seed=27;
    Stereo air{},snare{};
    float noise() {seed=1664525u*seed+1013904223u;return (seed>>8)/8388608.f-1;}
    Stereo source(const Lane& l,double pos) const {
        double base=l.target==Vocal ? hook:start;
        if(base<0 || base+pos<0)return {};
        if(l.target==Record)return sample(clip,base+pos)*clip.gain;
        return parts.read(base+pos,l.target==Vocal ? 2:0)*clip.gain;
    }
    struct Delay {
        std::vector<Stereo> data;
        size_t index=0;
        Stereo feed(Stereo in,float decay) {
            Stereo tap=data[index];
            data[index]=in+Stereo{tap.r,tap.l}*decay;
            index=(index+1)%data.size();
            return tap;
        }
    };
    Delay echo;
    std::array<Delay,4> hall;
    Stereo room(Stereo input) {
        Stereo sum{};
        for(auto& d:hall)sum+=d.feed(input,.84f);
        return sum*.29f;
    }
    Stereo generated(Kind kind,double pos,float progress) {
        Stereo z{noise(),noise()};
        if(kind==Rise){
            air+=(z-air)*(.024f+.52f*progress*progress);
            return lanes[Rise].high(air,.012f+.19f*progress*progress)*(.23f*progress);
        }
        // Accelerating noise bursts over a short falling drum resonance.
        double interval=progress<.5f?1:progress<.75f?.5:progress<.875f?.25:.125;
        double s=std::fmod(pos,interval)*beat;
        snare+=(z-snare)*.77f;
        float tone=.12f*std::sin(6.2831853*(178*s+2*(1-std::exp(-s*42))));
        return (lanes[Roll].high(snare,.26f)*.48f+Stereo{tone,tone})*
            (ramp(s,0,.001f)*std::exp(-s*24)*(.52f+.48f*progress));
    }
    Stereo sampled(Kind k,Lane& l,double pos,float u) {
        double sec=pos*beat;
        if(k==Spin){
            double anchor=l.target==Vocal ? beat:(total-l.length)*beat;
            return l.high(source(l,anchor-sec*(.45+5*u)),.042f);
        }
        if(k==Tape)return source(l,(l.target==Vocal ? 0:(total-l.length)*beat)+sec*(1-.5*u))*(1-ramp(u,.73f,1));
        if(k==Chop){
            double step=u<.5f ? 1:u<.75f?.5:u<.875f?.25:.125;
            double phase=std::fmod(pos,step)*beat;
            float edge=ramp(phase,0,.003f)*ramp(step*beat-phase,0,.009f);
            float level=(int(pos/step)%2==0?1.f:.60f);
            if(step>=.5)edge*=ramp(step*beat*.93-phase,0,.033f);
            return l.high(source(l,phase),.016f)*(edge*level);
        }
        Stereo phrase=source(l,sec)*(ramp(sec,0,.005f)*ramp(beat-sec,0,.012f));
        if(k==Echo)return l.high(phrase+echo.feed(phrase,.72f)*.73f,.016f);
        return l.high(room(phrase),.009f)*(1.2f+1.5f*u);
    }
public:
    bool active=false;
    Breakdown(CPClip a,Components stems,double out,double fragment,int bars,const CPBreak* fx,int count):
        clip(a),parts(stems),start(out),beat(60/a.bpm),total(4*bars),hook(fragment) {
        for(int i=0;i<count;i++){
            auto p=fx[i];
            if(p.kind<0 || p.kind>=Count || p.beats<=0 || p.amount<=0)continue;
            if(p.target==Vocal && hook<0)continue;
            lanes[p.kind]={p.target,std::min(total,double(p.beats)),unit(p.amount)};
            active=true;
        }
        if(lanes[Echo].depth)echo.data.resize(std::max(1L,std::lround(beat*.75*clockHz)));
        if(lanes[Bloom].depth){
            int delays[]={1429,1879,2281,3061};
            for(int i=0;i<4;i++)hall[i].data.resize(delays[i]);
        }
    }
    Stereo process(double t,Stereo incoming,Stereo outgoing,Stereo& bed){
        double left=total-t/beat;
        Stereo sends{};
        float cutIn=0,cutOut=0;
        for(auto k:{Chop,Echo,Bloom,Roll,Rise,Tape,Spin,Gap}){
            auto& l=lanes[k];
            double pos=l.length-left;
            if(!l.depth || pos<0 || left<=0)continue;
            float u=pos/l.length,wet=l.depth*ramp(pos*beat,0,.006f);
            if(k==Gap){
                if(l.target!=Outgoing)incoming=incoming*(1-wet);
                if(l.target!=Incoming)outgoing=outgoing*(1-wet);
                if(l.target==Master)sends=sends*(1-wet);
                continue;
            }
            float end=ramp(left*beat,0,.025f);
            if(k==Rise || k==Roll){
                sends+=generated(k,pos,u)*(wet*end);
                float duck=wet*(k==Rise?.99f:.55f)*ramp(u,.12f,.85f);
                if(l.target!=Outgoing)cutIn=std::max(cutIn,duck);
                if(l.target!=Incoming)cutOut=std::max(cutOut,duck);
            }else{
                float duck=(k==Spin || k==Tape) ? wet:.12f*wet;
                cutIn=std::max(cutIn,duck);
                cutOut=std::max(cutOut,k==Chop || k==Echo ? wet:duck);
                sends+=sampled(k,l,pos,u)*(wet*end);
            }
        }
        bed=incoming*(1-cutIn);
        Stereo mix=bed+outgoing*(1-cutOut)+sends;
        float peak=std::max(std::abs(mix.l),std::abs(mix.r));
        if(peak>.83f){
            float gain=(.83f+.14f*std::tanh((peak-.83f)/.14f))/peak;
            bed=bed*gain;mix=mix*gain;
        }
        return mix;
    }
};
