#include "Intro.hpp"
#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdio>
#include <vector>

// Every way of stopping, starting or moving a deck must leave the output
// without a step. A 100 Hz tone at this level moves under .008 per sample.
using namespace std;
static float previous=0,worst=0;
static vector<float> play(int frames){
    vector<float> l(frames),r(frames);
    for(int i=0;i<frames;i+=480)render(&l[i],&r[i],min(480,frames-i));
    for(auto x:l){worst=max(worst,abs(x-previous));previous=x;}
    return l;
}
static void check(const char *name,float limit=.03){
    printf("%-14s largest step %.4f\n",name,worst);
    assert(worst<limit);
    worst=0;
}
int main(){
    vector<float> x(clockHz*30),y(clockHz*30);
    for(int i=0;i<x.size();i++){
        x[i]=.5*sin(2*M_PI*100*i/clockHz);
        y[i]=.5*sin(2*M_PI*83*i/clockHz+1);
    }
    CPClip a{x.data(),x.data(),int(x.size()),clockHz,120,.1,1,1};
    CPClip b{y.data(),y.data(),int(y.size()),clockHz,120,.1,1,1};
    auto intro=prepareIntro(b,a.bpm,2,1);
    loadA(a);selectLiveSide(0);queueDeck(b,intro,20.1,1);
    seekTo(1.0025);setPlaying(1);play(clockHz/2);check("start");
    // The loudest point of the wave is the worst place to stop.
    for(int i=0;i<8;i++){setPlaying(0);play(4800);setPlaying(1);play(4800+61*i);}
    check("pause, play");
    double before=readState().time;
    setPlaying(0);
    auto quiet=play(4800);
    assert(readState().time==before);
    for(int i=288;i<quiet.size();i++)assert(quiet[i]==0);
    setPlaying(1);play(4800);
    for(int i=0;i<8;i++){seekTo(3+i*.7031);play(4800);}
    check("seek");
    for(int i=0;i<8;i++){scrubDeck(1,3+i*.7031);play(4800);}
    check("scrub");
    setPlaying(0);play(4800);
    assert(startPreview());play(4800);stopPreview();play(4800);
    check("preview");
    setPlaying(1);assert(manualMode(1));play(4800);
    moveFader(.5);playManual(0,1);play(9600);playManual(0,0);play(4800);
    scrubDeck(0,7.7);playManual(0,1);play(4800);playManual(1,0);play(4800);
    check("manual");
    moveFader(0);play(48000);assert(manualMode(0));playManual(1,1);
    setPlaying(1);seekTo(29.9025);play(9600);
    assert(!readState().playing);
    check("end of track");
    loadA(a);seekTo(2);setPlaying(1);play(4800);loadA(b);play(4800);
    check("load");
    loadA({});freeIntro(intro);
    puts("PASS no clicks on start, pause, seek, scrub, preview, manual play, track end and load");
}
