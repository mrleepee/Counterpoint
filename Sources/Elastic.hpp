#pragma once
#include "Intro.hpp"
#include <algorithm>
#include <cmath>

// Stereo WSOLA. Keep the transport on the exact grid. Read at unity speed
// inside each grain and find the next splice using both channels together.
// No buffers, locks, heap allocations or lookahead queues on the render path.
struct Elastic {
    static constexpr int hop=1440, cross=576;
    int age=0;
    double head=0,previous=0,expected=-1;
    bool joining=false;
    void reset(){expected=-1;}
    template<class Read> double match(Read read,double grid) {
        double best=-3,at=grid;
        auto test=[&](double candidate){
            if(candidate<0)return;
            double dot=0,power=1e-10;
            for(int j=0;j<cross;j+=16){
                auto x=read(previous+j),y=read(candidate+j);
                dot+=x.l*y.l+x.r*y.r;
                power+=x.l*x.l+x.r*x.r+y.l*y.l+y.r*y.r;
            }
            double score=2*dot/power-.00018*std::abs(candidate-grid);
            if(score>best){best=score;at=candidate;}
        };
        if(std::abs(previous-grid)<420)test(previous);
        for(int i=-480;i<=480;i+=12)test(grid+i);
        const double coarse=at;
        for(int i=-11;i<=11;i++)test(coarse+i);
        return at;
    }
    template<class Read> Stereo process(double grid,double speed,bool enabled,Read read){
        if(!enabled || (std::abs(speed-1)<1e-9 && expected<0)){
            reset();return read(grid);
        }
        if(expected<0 || std::abs(grid-expected)>1.1){
            head=grid;age=0;joining=false;
        }else if(age==hop){
            previous=head;
            head=std::abs(speed-1)<1e-9 ? grid:match(read,grid);
            age=0;joining=true;
        }
        auto v=read(head++);
        if(joining && age<cross){
            float p=float(age)/cross;
            float w=p*p*(3-2*p);
            v=read(previous++)*(1-w)+v*w;
        }
        expected=grid+speed;
        if(++age>=cross && std::abs(speed-1)<1e-9 && std::abs(head-expected)<.00001)reset();
        return v;
    }
    Stereo track(CPClip c,double pos,double speed,bool enabled){
        return process(pos*clockHz,speed,enabled,[c](double i){return sample(c,i/clockHz);});
    }
};

struct TempoReturn {
    double start=1,span=0,elapsed=0;
    bool active()const{return elapsed<span;}
    void begin(double speed,double bpm,int bars){
        start=speed;elapsed=span=0;
        if(bars<0 || bpm<=0 || std::abs(speed-1)<.000001)return;
        double gap=std::abs(speed-1);
        int n=bars ? bars:gap<=.01 ? 2:gap<=.03 ? 4:gap<=.05 ? 8:16;
        span=n*240/bpm;
    }
    double rate()const{
        if(!active())return 1;
        double u=elapsed/span;
        return start+(1-start)*u*u*(3-2*u);
    }
    double step(){
        double r=rate();elapsed+=r/clockHz;return r;
    }
};
