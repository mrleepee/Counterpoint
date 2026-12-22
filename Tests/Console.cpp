#include "ManualDesk.hpp"
#include <cassert>
#include <cstdio>

using namespace std;
static bool near(double a,double b){return abs(a-b)<.00001;}
static float run(int frames){
    vector<float> x(frames),y(frames);
    render(x.data(),y.data(),frames);
    return x.back();
}
static void checkGrid(CPClip a,CPClip b){
    auto state=readState();
    double phase=(state.time-a.anchor)*a.bpm-(deskState().other-b.anchor)*b.bpm;
    assert(near(remainder(phase,240.),0));
}
int main(){
    vector<float> x(clockHz*30,.08f),y(clockHz*30,.16f);
    CPClip a{x.data(),x.data(),int(x.size()),clockHz,120,.1,1,1};
    CPClip b{y.data(),y.data(),int(y.size()),clockHz,125,.3,1,1};
    auto ab=prepareIntro(b,a.bpm,2,1),ba=prepareIntro(a,b.bpm,2,1);
    loadA(a);selectLiveSide(0);queueDeck(b,ab,8.1,0);
    vector<float> l(44100),r(44100);
    monitorVolume(.5f);monitorSource(b,1,.96);
    monitorRender(l.data(),r.data(),44100,44100);
    assert(near(l.back(),.08) && near(monitorTime(),1.96) && near(readState().time,0));
    setPlaying(1);assert(near(run(clockHz),.08) && near(monitorTime(),1.96));
    monitorPosition(5);monitorRender(l.data(),r.data(),44100,44100);
    assert(near(readState().time,1) && near(monitorTime(),5.96));
    monitorSource({},0,1);monitorRender(l.data(),r.data(),44100,44100);
    for(auto s:l)assert(s==0);
    assert(flipDeckSides());
    assert(near(readState().time,1) && near(run(clockHz),.08));
    assert(flipDeckSides() && near(readState().time,2));
    assert(manualMode(1) && latchTempo(1) && !takeQueuedDeck());
    assert(!flipDeckSides());
    playManual(0,1);
    assert(near(run(clockHz),.08));
    checkGrid(a,b);
    moveFader(.5);assert(near(run(clockHz),.24/sqrt(2)));
    scrubDeck(0,14.4);checkGrid(a,b);
    scrubDeck(1,9.23);checkGrid(a,b);
    moveFader(1);assert(near(run(clockHz),.16));
    playManual(1,0);double paused=readState().time;
    assert(near(run(clockHz),.16) && near(readState().time,paused));
    playManual(1,1);checkGrid(a,b);
    assert(manualMode(0) && readState().swapped);
    queueDeck(a,ba,18,1);assert(deskState().following);
    checkGrid(b,a);run(clockHz*3);checkGrid(b,a);
    assert(manualMode(1) && deskState().secondPlaying);
    moveFader(0);assert(near(run(clockHz),.08));
    assert(manualMode(0) && readState().swapped);
    loadA(a);selectLiveSide(0);queueDeck(b,ab,2.1,0);
    seekTo(2.1);assert(latchTempo(1));setPlaying(1);
    run(clockHz*4);auto swapped=readState();assert(swapped.swapped);
    run(clockHz*3);queueDeck(a,ba,20,1);
    assert(abs(deskState().other-9.1)<.05);
    assert(near(readState().time-swapped.time,2.88) && deskState().following);
    checkGrid(b,a);run(clockHz*5);checkGrid(b,a);
    assert(latchTempo(0) && !deskState().following);
    double normal=readState().time;run(clockHz);assert(near(readState().time-normal,1));
    loadA({});freeIntro(ab);freeIntro(ba);
    puts("PASS isolated 44.1 kHz cue and 48 kHz master, fader both directions, scrubbing, independent pause, manual and automatic phase lock and release");
}
