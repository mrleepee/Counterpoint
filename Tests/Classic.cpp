#include "Intro.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>

int main(){
    constexpr int n=4*clockHz;
    std::vector<float> wave(n*3), zeros(n*3), left(n),right(n);
    for(int i=0;i<n*3;i++)wave[i]=(i%2 ? -.1f:.1f);
    CPClip a{wave.data(),zeros.data(),int(wave.size()),clockHz,120,0,1,1};
    CPClip b{zeros.data(),wave.data(),int(wave.size()),clockHz,120,0,1,1};
    for(bool classic:{false,true}){
        auto intro=prepareIntro(b,120,2,1);
        if(classic)setClassic(intro);
        loadA(a);selectLiveSide(0);queueDeck(b,intro,0,0);setPlaying(1);
        render(left.data(),right.data(),n);
        for(int i:{480,n/4,n/2,3*n/4,n-2}){
            float t=float(i)/n;
            float f=classic?1-t:std::cos(t*M_PI_2);
            float g=classic?std::max(t,.5f):std::sin(t*M_PI_2);
            // The 24 kHz test signal isolates the faders from the bass swap.
            assert(std::abs(left[i]*10-f)<.011f && std::abs(right[i]*10-g)<.011f);
        }
        assert(readState().swapped);
        loadA({});freeIntro(intro);
    }
    puts("PASS Clean and Classic 50/50 channel levels at entry, quarters and landing");
}
