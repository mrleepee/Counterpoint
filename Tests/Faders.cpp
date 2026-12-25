#include "DeckFaders.hpp"
#include <cassert>
#include <cstdio>
using namespace std;

// Start before the mix, so the ease-in from silence has passed at its first sample.
static constexpr double entry=.25;
static vector<float> exercise(CPClip a,CPClip b,Intro* mix,float levelA,float levelB,double speed) {
    loadA(a);selectLiveSide(0);
    setDeckControls(0,levelA,speed);setDeckControls(1,levelB,.96);
    queueDeck(b,mix,entry,0);
    setPlaying(1);
    vector<float> lead(int(round(entry*clockHz/speed))),other(lead.size());
    render(lead.data(),other.data(),lead.size());
    int frames=int(ceil(mix->pcm.size()/speed));
    vector<float> left(frames),right(frames);
    render(left.data(),right.data(),frames);
    auto state=readState();
    assert(state.swapped && fabs(state.time-mix->end)<.00003);
    render(left.data(),right.data(),0);
    auto back=prepareIntro(a,b.bpm,2,1);
    queueDeck(a,back,7,1);
    assert(flipDeckSides());
    float x[4800],y[4800];
    render(x,y,4800);
    assert(fabs(readState().time-state.time-.096)<.000001);
    for(float sample:x)assert(abs(sample-.16*levelB)<.00001);
    assert(flipDeckSides());
    loadA({});freeIntro(back);
    // The device keeps running, so the end of this pass eases out before the next.
    render(x,y,4800);
    return left;
}

int main(){
    vector<float> left(9*clockHz,.08f),right(9*clockHz,.16f);
    CPClip a{left.data(),left.data(),int(left.size()),clockHz,120,0,1,1};
    CPClip b{right.data(),right.data(),int(right.size()),clockHz,124,0,1,1};
    for(int style=0;style<8;style++){
        Intro *item;
        if(style==7){
            int selected,hook;float wave[8]{};
            CPRecipe recipe{};recipe.start=entry;recipe.edgeBars=2;recipe.layers=15;
            item=(Intro*)compose(a,b,{},{},recipe,nullptr,0,&selected,&hook,wave,8);
        }else{
            item=(Intro*)prepareIntro(b,a.bpm,2,1);
            if(style)styleBlend(item,a,b,{},entry,style,-1,.75f);
        }
        auto both=exercise(a,b,item,1,1,1.08);
        auto onlyA=exercise(a,b,item,1,0,1.08);
        auto onlyB=exercise(a,b,item,0,1,1.08);
        for(int i=0;i<both.size();i++)assert(abs(both[i]-onlyA[i]-onlyB[i])<.00001);
        assert(abs(onlyA.front()-.08)<.0001 && abs(onlyB.front())<.00001);
        assert(abs(onlyA.back())<.0002 && abs(onlyB.back()-.16)<.0002);
        auto silent=exercise(a,b,item,0,0,.92);
        for(auto s:silent)assert(s==0);
        loadA({});freeIntro(item);
    }
    puts("PASS independent faders, eight render paths, pitch extremes and automatic deck swap");
}
