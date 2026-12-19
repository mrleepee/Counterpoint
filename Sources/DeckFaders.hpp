#pragma once
#include "Intro.hpp"
#include <algorithm>
#include <cmath>

struct DeckFader {
    float gain=1,target=1;
    double rate=1,speed=1;
    void settle(){gain=target;rate=speed;}
    void step(){
        gain+=std::clamp(target-gain,-.0025f,.0025f);
        rate+=std::clamp(speed-rate,-.00004,.00004);
    }
};

// Read precomputed stem and FX buffers on the same variable-speed clock.
// The second bus lets the two physical faders stay independent during FX.
inline Stereo interpolated(const std::vector<Stereo>& data,double phase){
    auto i=static_cast<size_t>(phase);
    auto x=data[i];
    if(phase==i || i+1==data.size())return x;
    return x+(data[i+1]-x)*float(phase-i);
}
inline Stereo fadePrint(const Intro& song,double phase,float a,float b) {
    auto mix=interpolated(song.styled.empty()?song.pcm:song.styled,phase);
    if(a==b || song.incoming.empty())return mix*a;
    return mix*a+interpolated(song.incoming,phase)*(b-a);
}
