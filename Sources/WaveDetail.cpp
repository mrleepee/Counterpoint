#include "Bridge.h"
#include <algorithm>
#include <cmath>
using namespace std;

// Two-millisecond bins for loaded decks only. Keep both peak and RMS so a
// sharp attack can remain visible over an otherwise compressed waveform.
void waveDetail(CPClip audio,float *out,int bins) {
    float bass=0,body=0;
    const float a=1-exp(-6.2831853*180/audio.hz),b=1-exp(-6.2831853*3200/audio.hz);
    for(int k=0;k<bins;k++) {
        int start=int(k*audio.hz/500),end=min(audio.frames,int((k+1)*audio.hz/500));
        float peak=0,power=0,lo=0,hi=0;
        for(int i=start;i<end;i++) {
            float l=audio.left[i],r=audio.right[i],x=(l+r)*.5f;
            bass+=a*(x-bass);body+=b*(x-body);
            power+=(l*l+r*r)*.5f;
            lo+=bass*bass;hi+=(x-body)*(x-body);
            peak=max({peak,abs(l),abs(r)});
        }
        float scale=1.f/max(1,end-start);
        out[4*k]=peak;out[4*k+1]=sqrt(power*scale);
        out[4*k+2]=sqrt(lo*scale);out[4*k+3]=sqrt(hi*scale);
    }
}
