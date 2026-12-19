#include "PhraseClock.hpp"
using namespace std;

namespace {
struct Filter {
    Stereo z{};
    Stereo low(Stereo x,float hz) {
        z+=(x-z)*(1-expf(-6.2831853f*hz/clockHz));
        return z;
    }
    Stereo high(Stereo x,float hz) {return x-low(x,hz);}
};

// Damped, mutually coupled delays. The input is already high-passed.
struct Room {
    struct Line {
        vector<float> data;
        int pos=0;
        float z=0;
        Line(int n):data(n){}
        float tap() {return z+=.36f*(data[pos]-z);}
        void write(float x) {data[pos]=x;if(++pos==data.size())pos=0;}
    };
    Line lines[8]={1493,1601,1747,1867,1999,2131,2281,2417};
    Stereo process(Stereo send) {
        float v[8],sum=0;
        for(int i=0;i<8;i++){v[i]=lines[i].tap(); sum+=v[i];}
        for(int i=0;i<8;i++){
            float input=(i&1?send.r:send.l)*(i&2?-.32f:.32f);
            lines[i].write(input+.825f*(v[i]-.25f*sum));
        }
        return {(v[0]-v[3]+v[4]-v[7])*.54f,(v[1]-v[2]+v[5]-v[6])*.54f};
    }
};

// Locate the end of the last substantial phrase with enough time left
// for repeats. A word boundary is estimated from energy, never from text.
int catchPoint(const vector<Stereo>& src,int beat) {
    constexpr int block=960;
    vector<float> power;
    for(int i=0;i+block<=int(src.size())-beat;i+=block){
        float e=0;
        for(int j=i;j<i+block;j++){auto s=src[j];e+=s.l*s.l+s.r*s.r;}
        power.push_back(e);
    }
    if(power.empty())return 0;
    float threshold=*max_element(power.begin(),power.end())*.105f;
    for(int k=int(power.size())-1;k>=0;k--)if(power[k]>threshold)return (k+1)*block;
    return beat;
}

Stereo echo(const vector<Stereo>& src,int i,int edge,int step,float amount){
    Stereo wet{};
    float gain=.26f+.58f*amount;
    for(int j=1;j<=6;j++,gain*=.38f+.34f*amount){
        int at=i-j*step;
        if(at<0)break;
        float w=ramp(at,edge-step,edge-step+800)*(1-ramp(at,edge-950,edge));
        Stereo tap=src[at];
        if(j%2)swap(tap.l,tap.r);
        wet+=tap*(w*gain);
    }
    return wet;
}
Stereo roll(const vector<Stereo>& src,int i,int n,int beat){
    int at=i-(n-2*beat);
    if(at<0)return {};
    int step=at<beat?beat/2:beat/4;
    int j=at%step;
    return src[n-2*beat+j]*(ramp(j,0,120)*(1-ramp(j,step-450,step)));
}
}

void styleBlend(void *raw,CPClip a,CPClip b,CPParts parts,double start,int style,int layer,float amount){
    auto& out=*(Intro*)raw;
    const int n=int(out.pcm.size()),beat=int(round(clockHz*60./a.bpm));
    if(n<beat*2 || !out.sync || !style)return;
    out.start=start;
    out.styled.resize(n);
    out.incoming.resize(n);
    Components stems{parts};
    vector<Stereo> send(n);
    Filter rumble,air;
    for(int i=0;i<n;i++){
        double t=start+i/double(clockHz);
        Stereo src=sample(a,t);
        if(layer==3) {
            for(int k=0;k<3;k++)src=src-stems.read(t,k);
        } else if(layer>=0 && layer<3)src=stems.read(t,layer);
        src=src*a.gain;
        send[i]=air.low(rumble.high(src,layer==2?175:280),8300);
    }
    int edge=catchPoint(send,beat);
    Room room;
    Filter removeBass,openB,thinA;
    for(int i=0;i<n;i++){
        float u=float(i)/n, beats=float(i)/beat, remain=float(n-i)/beat;
        Stereo x=sample(a,start+i/double(clockHz))*a.gain;
        Stereo y=out.pcm[i]*b.gain;
        float enter=ramp(i,0,340);
        float release=ramp(remain,0,.62f);
        Stereo top=removeBass.high(x,175);
        Stereo v{},bed{};
        switch(style) {
            case 1: { // Throw the phrase into half-beat repeats.
                float cut=ramp(i,edge-beat*.27f,edge+beat*.09f);
                bed=y*(.72f+.28f*cut);
                v=top*((1-cut)*(1-.24f*amount))+bed
                  +echo(send,i,edge,beat/2,amount);
                break;
            }
            case 2: { // Reverb return is independent of the dry channel fader.
                float rise=ramp(u,0,.38f);
                Stereo wash=room.process(send[i]*(.45f+.55f*rise));
                bed=y*(.55f+.45f*ramp(u,0,.65f));
                v=top*(1-ramp(u,.04f,.59f))+wash*(.4f+1.12f*amount)
                  +bed;
                break;
            }
            case 3: {
                float move=ramp(u,0,.92f);
                Stereo sweep=thinA.high(x,45*powf(12+145*amount,move));
                Stereo incoming=openB.low(y,17000*powf(.04f-.037f*amount,1-move));
                bed=incoming*sinf(u*1.5707963f);
                v=sweep*cosf(u*1.5707963f)+bed;
                break;
            }
            case 4: { // Put B's rhythm under A's singing on beat one.
                float isolate=ramp(beats,0,.42f);
                float carry=(.54f+.44f*amount)*ramp(remain,0,1.3f);
                bed=y*(.84f+.16f*ramp(u,.15f,.88f));
                v=top*(1-isolate)+send[i]*(isolate*carry)+bed;
                break;
            }
            case 5: {
                float landing=ramp(remain,4.035f,4.002f);
                float gap=ramp(remain,5,4.03f);
                bed=y*landing;
                v=(x*(1-gap)+top*(gap*(1-amount)))*(1-landing)+bed;
                break;
            }
            default: {
                float stutter=ramp(remain,2.1f,1.95f);
                bed=y*(.55f+.45f*ramp(u,0,.78f));
                v=top*(1-stutter)+roll(send,i,n,beat)*((.5f+.68f*amount)*stutter)
                  +bed;
            }
        }
        // Both joins are sample-continuous. Leave B completely dry at handoff.
        out.styled[i]=x*(1-enter)+(v*release+y*(1-release))*enter;
        out.incoming[i]=(bed*release+y*(1-release))*enter;
    }
}
