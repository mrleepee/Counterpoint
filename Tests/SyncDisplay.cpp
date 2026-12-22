#include "Intro.hpp"
#include <cassert>
#include <cstdio>
#include <vector>
int main(){
    constexpr int n=30*clockHz;
    std::vector<float> audio(n,.1f),left(n),right(n);
    CPClip a{audio.data(),audio.data(),n,clockHz,122.36,0,1,1};
    CPClip b{audio.data(),audio.data(),n,clockHz,120.73,0,1,1};
    for(int sync:{0,1}){
        auto intro=prepareIntro(b,a.bpm,4,sync);
        loadA(a);setAssist(1,1,2);queueDeck(b,intro,5,0);
        assert(readState().mixBPM==0);
        assert(startRehearsal());
        assert(readState().mixBPM==(sync?a.bpm:0));
        render(left.data(),right.data(),6*clockHz);
        assert(readState().mixBPM==(sync?a.bpm:0));
        render(left.data(),right.data(),7*clockHz);
        auto tail=readState();
        assert(tail.preview && tail.progress==1);
        assert(sync ? tail.mixBPM>b.bpm && tail.mixBPM<a.bpm:tail.mixBPM==0);
        render(left.data(),right.data(),4*clockHz);
        assert(readState().mixBPM==(sync?b.bpm:0));
        stopPreview();assert(readState().mixBPM==0);
        setPlaying(1);render(left.data(),right.data(),6*clockHz);
        assert(readState().mixBPM==(sync?a.bpm:0));
        loadA({});freeIntro(intro);
    }
    puts("PASS 122.36 / 120.73 BPM rehearsal, overlap, gradual return, live and unsynced");
}
