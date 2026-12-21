#include "Intro.hpp"
#include <cassert>
#include <cstdio>
#include <vector>

int main(){
    constexpr int n=20*clockHz;
    std::vector<float> audio(n,.12f),zero(n);
    CPClip a{audio.data(),zero.data(),n,clockHz,120,0,1,1};
    CPClip b{zero.data(),audio.data(),n,clockHz,120,0,1,1};
    auto intro=prepareIntro(b,120,2,1);
    loadA(a);
    seekTo(1.25);
    queueDeck(b,intro,5,1);
    constexpr int pass=14*clockHz;
    std::vector<float> left(pass),right(pass),l2(pass),r2(pass);
    assert(loopRehearsal());
    render(left.data(),right.data(),pass);
    auto state=readState();
    assert(state.preview && !state.playing && !state.swapped && state.time==1);
    assert(left[clockHz]>.05 && right[10*clockHz]>.05);
    render(l2.data(),r2.data(),pass);
    assert(left==l2 && right==r2);
    stopPreview();
    state=readState();
    assert(!state.preview && !state.playing && state.time==1.25 && state.onHold);
    assert(startRehearsal());
    render(l2.data(),r2.data(),pass);
    assert(!readState().preview && left==l2 && right==r2);
    setPlaying(1);
    assert(!loopRehearsal());
    setPlaying(0);
    loadA({});freeIntro(intro);
    puts("PASS two identical rehearsal passes, hold, position, one-shot and live guard");
}
