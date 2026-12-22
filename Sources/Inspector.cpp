#include "Bridge.h"
#include <algorithm>
#include <cmath>
#include <mutex>
#include <array>
using namespace std;

namespace {
struct Player {
    mutex gate;
    const int16_t *main,*music;
    int frames,at=0,lo=0,hi,mask;
    bool running=false,repeat=false;
    array<float,6> gain{};
    Player(const int16_t *a,const int16_t *b,int n):main(a),music(b),frames(n),hi(n),mask(b?63:7){}
    const int16_t* channel(int row) const {return (row<3?main:music)+2*(row%3);}
};
}
void *inspectorNew(const int16_t *a,const int16_t *b,int n){
    if(!a || n<=0)return nullptr;
    return new Player(a,b,n);
}
void inspectorFree(void *p){delete static_cast<Player*>(p);}
void inspectorPeaks(void *p,float *out,int bins){
    auto &s=*static_cast<Player*>(p);
    for(int row=0;row<(s.music?6:3);row++){
        auto input=s.channel(row);
        for(int i=0;i<bins;i++){
            int peak=0,end=int(int64_t(i+1)*s.frames/bins);
            for(int j=int(int64_t(i)*s.frames/bins);j<end;j++)
                peak=max({peak,abs(int(input[j*6])),abs(int(input[j*6+1]))});
            out[row*bins+i]=peak/32768.f;
        }
    }
}
void inspectorSet(void *p,int mask,int lo,int hi,int pos,int play,int repeat){
    auto &s=*static_cast<Player*>(p);
    lock_guard<mutex> lock(s.gate);
    s.mask=mask;s.lo=clamp(lo,0,s.frames-1);s.hi=clamp(hi,s.lo+1,s.frames);
    if(pos>=0)s.at=clamp(pos,s.lo,s.hi-1);
    s.repeat=repeat;
    if(play>=0)s.running=play;
    if(s.running && (s.at<s.lo || s.at>=s.hi))s.at=s.lo;
}
int inspectorPosition(void *p,int *playing){
    auto &s=*static_cast<Player*>(p);
    lock_guard<mutex> lock(s.gate);
    *playing=s.running;return s.at;
}
void inspectorRender(void *p,float *left,float *right,int n){
    auto &s=*static_cast<Player*>(p);
    unique_lock<mutex> lock(s.gate,try_to_lock);
    fill_n(left,n,0);fill_n(right,n,0);
    if(!lock)return;
    for(int i=0;i<n && s.running;i++){
        float l=0,r=0;
        for(int row=0;row<(s.music?6:3);row++){
            float target=(s.mask>>row)&1;
            s.gain[row]+=clamp(target-s.gain[row],-.005f,.005f);
            auto v=s.channel(row)+6*s.at;
            l+=s.gain[row]*v[0];r+=s.gain[row]*v[1];
        }
        float edge=min({1.f,(s.at-s.lo)/220.f,(s.hi-1-s.at)/220.f});
        left[i]=clamp(l*edge/32768.f,-.98f,.98f);
        right[i]=clamp(r*edge/32768.f,-.98f,.98f);
        if(++s.at>=s.hi){if(s.repeat)s.at=s.lo;else s.running=false;}
    }
}
