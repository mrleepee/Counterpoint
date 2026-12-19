#include "PhraseClock.hpp"
#include <random>
using namespace std;
namespace {
constexpr float turn=2*M_PI;
float sine(float phase){return sinf(turn*phase);}
float key(int midi){return 440*exp2f((midi-69)/12.f);}
struct Band {
    float lo=0,band=0;
    float step(float x,float cutoff,float q) {
        lo+=cutoff*band;
        band+=cutoff*(x-lo-q*band);
        return lo;
    }
};
struct Rack {
    const Composition& c;
    int style;
    vector<Stereo>& mix;
    vector<Stereo> send;
    minstd_rand rng;
    float noise(){return float(rng())/1073741824.f-1;}
    template<typename F> void note(double beat,double length,float amp,float pan,float echo,F fn){
        int start=c.clock.index(beat),end=c.clock.index(beat+length);
        float l=amp*sqrt(1-pan),r=amp*sqrt(1+pan);
        for(int i=start;i<end;i++){
            float x=fn((i-start)/float(clockHz))*unit((end-i)/350.f);
            Stereo dry={x*l,x*r};
            mix[i]+=dry;send[i]+=dry*echo;
        }
    }
    void kick(int beat,float amp){
        note(beat,.91,amp,0,0,[&](float t){
            float body=sine(49*t+3.25f*(1-expf(-46*t))+.41f*(1-expf(-290*t)));
            return tanhf(1.32f*body)*expf(-7.4f*t)+noise()*.19f*expf(-450*t);
        });
    }
    void hat(double beat,bool open,float amp,float pan){
        float prev=0;
        note(beat,open?.43:.18,amp,pan,.04,[&](float t){
            float n=noise(),high=n-prev;prev=n;
            return high*expf(-(open?24:79)*t);
        });
    }
    void clap(double beat,float amp){
        float low=0;
        note(beat,.52,amp,-.04,.14,[&](float t){
            float n=noise();low+=.46f*(n-low);
            float repeat=t<.032 && fmodf(t,.010)<.004 ? 2.5f:1;
            return (low+.18f*n)*repeat*expf(-19*t)+.23f*sine(187*t)*expf(-25*t);
        });
    }
    void drums(){
        for(int beat=8;beat<64;beat++){
            float weight=ramp(beat,7,10)*(1-ramp(beat,56,62));
            if(beat<60 && !(beat==47 && style!=1))kick(beat,.39f*weight);
            if(beat%2 && beat<60)clap(beat,.142f*weight);
            if(beat<61){
                hat(beat+.5,true,.074f*weight,.21);
                if(style!=2 || beat%2==0)hat(beat+.277,false,.033f*weight,-.51);
                if(beat%4==3 || style==1)hat(beat+.78,false,.042f*weight,.42);
            }
        }
        for(int j=0;j<22;j++){
            double b=j<8?56+j*.5:60+(j-8)*.25;
            if(b<63.35)clap(b,.028f+j*.0034f);
        }
    }
    void bass(double beat,int midi,float length,float level,float bright){
        float f=key(midi);Band filter;
        note(beat,length,level,0,0,[&](float t){
            float p=f*t;
            float saw=2*(p-floorf(p)) - 1;
            float acid=filter.step(saw,.017f+bright*.14f*expf(-14*t),.46f);
            return tanhf(1.34f*sine(p)+.29f*sine(2*p)+acid*.68f)*unit(t*440)*expf(-3.4f*t);
        });
    }
    void ping(double beat,int midi,float level,float pan){
        float f=key(midi);
        note(beat,1.45,level,pan,.64f,[&](float t){
            float p=t*f+.15f*(1-expf(-45*t));
            return (sine(p+.08f*sine(p*2.01f)*expf(-9*t))+.3f*sine(p*1.005f))*unit(t*220)*expf(-6.5f*t);
        });
    }
    void stab(double beat,int midi,float level,float pan){
        float f=key(midi);
        note(beat,.84,level,pan,.43f,[&](float t){
            float p=t*f;
            return (sine(p)+.49f*sine(2*p)+.33f*sine(3.01f*p)+.43f*sine(.994f*p))*expf(-11*t)*unit(200*t);
        });
    }
    void parts(){
        const int grooves[3][6]={{2,5,7,10,12,14},{2,3,6,9,11,14},{2,6,7,10,13,14}};
        for(int bar=2;bar<14;bar++){
            int root=bar<7?c.recipe.rootA:c.recipe.rootB;
            int pitch=root%12+36;
            if(pitch>43)pitch-=12;
            float strength=ramp(bar,1,3)*(1-ramp(bar,11,14));
            for(int j=0;j<6;j++){
                int at=grooves[style][j];
                if((bar==7 || bar==11) && j>=4)continue;
                if(style==2 && j==2)continue;
                int jump=(j==5 && bar%2)?7:(j==2 || (j==3 && style==1)?12:0);
                if(bar==7)jump=7;
                bass(4*bar+at*.25+(at%2?.024:0),pitch+jump,at%2?.224:.42,.234*strength,.35+style*.2);
            }
            if(bar>=12)continue;
            int chord=pitch+24;
            if(chord>64)chord-=12;
            int third=root>=12?4:3;
            if(bar==7)third=5;
            int shape[4]={0,third,7,10};
            for(int j=0;j<4;j++){
                if(style==0 && bar%2==0)continue;
                stab(bar*4+(bar%2?1.75:.5),chord+shape[j],.038f*strength,(j-1.5f)*.37f);
                if(style==1 && bar%2)stab(bar*4+2.5,chord+shape[j],.023f,(1.5f-j)*.37f);
            }
            if(style==0 && bar%2==1){ping(bar*4+2.75,chord+19,.056f,-.5f);}
            if((bar%2==0 && style!=0) || style==2) {
                ping(bar*4,chord+12,.059f,.18f);
                ping(bar*4+.75,chord+7,.041f,-.27f);
                if(style==2)ping(bar*4+2.5,chord+14,.04f,.38f);
            }
        }
    }
    void space(){
        Band resonator;
        note(42,21.5,.083,0,.18,[&](float t){
            float x=unit(t/10.3f);
            float v=resonator.step(noise(),.035f+.38f*x*x,.34f);
            return v*x*x;
        });
        int delay=c.clock.index(1.5);
        Stereo z={};
        for(int i=delay;i<mix.size();i++){
            Stereo src=send[i-delay];
            z+=(Stereo{src.r,src.l}-z)*.33f;
            send[i]+=z*.52f;
            mix[i]+=z*.54f;
        }
    }
};
}
void instruments(const Composition& c,int style,vector<Stereo>& mix){
    Rack rack{c,style,mix,vector<Stereo>(mix.size()),minstd_rand(unsigned(c.recipe.seed+style+53))};
    rack.drums();rack.parts();rack.space();
}
