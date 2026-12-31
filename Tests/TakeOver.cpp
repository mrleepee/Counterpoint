#include "Intro.hpp"
#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdio>
#include <vector>

// Leave a running mix, or finish it by hand, without a gap, a click or a
// lost beat. The left channel carries A and the right channel carries B.
using namespace std;
static float previous=0,worst=0;
static vector<float> l,r;
static void play(int frames){
    l.assign(frames,0);r.assign(frames,0);
    for(int i=0;i<frames;i+=480)render(&l[i],&r[i],min(480,frames-i));
    for(int i=0;i<frames;i++){worst=max(worst,abs(l[i]+r[i]-previous));previous=l[i]+r[i];}
}
static bool grid(CPClip a,CPClip b){
    double phase=(readState().time-a.anchor)*a.bpm-(deskState().other-b.anchor)*b.bpm;
    return abs(remainder(phase,240.))<.001;
}
int main(){
    const int n=clockHz*40;
    vector<float> x(n),y(n),zero(n);
    for(int i=0;i<n;i++){x[i]=.4*sin(2*M_PI*100*i/clockHz);y[i]=.4*sin(2*M_PI*83*i/clockHz);}
    CPClip a{x.data(),zero.data(),n,clockHz,120,.1,1,1},b{zero.data(),y.data(),n,clockHz,124,.3,1,1};
    for(int side=0;side<2;side++){
        auto intro=prepareIntro(b,a.bpm,4,1);
        loadA(a);selectLiveSide(side);queueDeck(b,intro,4.1,0);
        assert(!leaveMix() && !takeOverMix());
        setPlaying(1);play(clockHz*7);
        auto s=readState();
        assert(s.progress>.3 && s.progress<.4);
        worst=0;
        assert(leaveMix() && !leaveMix() && !takeOverMix());
        play(clockHz/2);
        s=readState();
        assert(s.playing && s.queued && s.onHold && !s.swapped && s.progress==0 && abs(s.time-7.5)<.001);
        assert(*max_element(l.end()-4800,l.end())>.39 && *max_element(r.end()-4800,r.end())==0);
        assert(worst<.03);
        // The mix can be started again.
        mixSoon();play(clockHz*4);
        s=readState();
        assert(s.progress>.1 && !s.swapped);
        const double arriving=s.other;
        worst=0;
        assert(takeOverMix() && !takeOverMix());
        auto d=deskState();
        assert(d.manual && d.secondPlaying && abs(d.other-arriving)<.25 && grid(a,b));
        assert(d.tempo==120);
        play(clockHz);
        assert(worst<.06 && grid(a,b) && !readState().swapped);
        assert(*max_element(l.end()-4800,l.end())>.1 && *max_element(r.end()-4800,r.end())>.01);
        moveFader(side ? 0:1);play(clockHz);
        assert(*max_element(l.end()-4800,l.end())<.0001);
        assert(manualMode(0));
        s=readState();
        assert(s.swapped && s.playing);
        play(4800);
        assert(*max_element(r.begin(),r.end())>.39);
        loadA({});play(4800);freeIntro(intro);
    }
    puts("PASS leave a running mix, restart it and finish it by hand from either deck");
}
