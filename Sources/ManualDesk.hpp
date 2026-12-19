#pragma once
#include "DeckFaders.hpp"

// All positions are in original recording seconds. The fader always points
// to the same physical deck, even when the roles of source and target swap.
struct ManualDesk {
    bool active=false,running=false,follow=false,manualSwap=false;
    double second=0,tempo=0,parked=0;
    double fader=0,goal=0;
    const float* parkedID=nullptr;
    double pendingTime=0,pendingSpeed=0;
    // Keep counting during asynchronous preparation of the return mix.
    void advancePending(){
        if(parkedID)pendingTime+=pendingSpeed/clockHz;
    }
    double rate(CPClip c,const DeckFader& f)const{
        return tempo>0 && c.bpm>0 ? tempo/c.bpm:f.rate;
    }
    void align(CPClip a,CPClip b,double at) {
        if(!tempo || !a.bpm || !b.bpm)return;
        double phase=(at-a.anchor)*a.bpm/60-(second-b.anchor)*b.bpm/60;
        second+=std::remainder(phase,4.)*60/b.bpm;
        if(second<0)second+=240/b.bpm;
        if(second>=b.frames/b.hz)second-=240/b.bpm;
    }
    void park(CPClip a,double at,bool keep) {
        parked=pendingTime=at;
        pendingSpeed=a.bpm>0 ? tempo/a.bpm:0;
        parkedID=keep && tempo>0 ? a.left:nullptr;
        active=running=follow=false;
    }
    void queued(CPClip a,CPClip b,double pos,double cue){
        follow=tempo>0 && parkedID && parkedID==b.left && pendingTime<b.frames/b.hz;
        second=follow?pendingTime:cue;
        if(follow)align(a,b,pos);
        parkedID=nullptr;
    }
    void advance(CPClip b,double rate) {
        second+=rate/clockHz;
        if(second>=b.frames/b.hz){second=b.frames/b.hz;running=follow=false;}
    }
    Stereo blend(Stereo x,Stereo y,int side) {
        fader+=std::clamp(goal-fader,-.002,.002);
        double u=side ? 1-fader:fader;
        if(u<=0)return x;
        if(u>=1)return y;
        return x*std::cos(u*1.57079632679)+y*std::sin(u*1.57079632679);
    }
};
