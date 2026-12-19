#pragma once
#include "Intro.hpp"
#include <cmath>
#include <algorithm>
#include <array>

// Each beat is an integer number of samples. A and B run at native speed at the ends.
struct PhraseClock {
    std::array<int,65> edge{};
    double from,to;
    PhraseClock(double a,double b):from(60/a),to(60/b) {
        double sum=0;
        for(int i=0;i<64;i++){
            double t=std::clamp((i-15.5)/32.,0.,1.);
            sum+=clockHz*(from+(to-from)*t*t*(3-2*t));
            edge[i+1]=std::lround(sum);
        }
    }
    int index(double beat)const {
        if(beat>=64)return edge[64];
        if(beat<=0)return 0;
        int b=int(beat);
        return edge[b]+std::lround((beat-b)*(edge[b+1]-edge[b]));
    }
};
inline float unit(float x){return std::clamp(x,0.f,1.f);}
inline float ramp(float x,float begin,float end){
    auto u=unit((x-begin)/(end-begin));
    return u*u*(3-2*u);
}
struct Components {
    CPParts parts;
    Stereo read(double t,int group)const{
        if(!parts.data || t<0)return {};
        double sample=t*44100;
        int j=int(sample);
        if(j+1>=parts.frames)return {};
        auto p=parts.data+6*j+group*2;
        float k=sample-j;
        return {(p[0]+(p[6]-p[0])*k)/32768.f,(p[1]+(p[7]-p[1])*k)/32768.f};
    }
};
struct Composition {
    CPClip a,b;
    Components x,y;
    CPRecipe recipe;
    PhraseClock clock;
};
void instruments(const Composition&,int,std::vector<Stereo>&);
CPGrade evaluate(const Composition&,const std::vector<Stereo>&,double);
