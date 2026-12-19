#include "PhraseClock.hpp"
#include <numeric>
using namespace std;

CPGrade evaluate(const Composition& c,const vector<Stereo>& pcm,double vocal){
    double power=0,lo=0,peak=0,off=0,hits=0,levelError=0,drift=0;
    double z=0,prev=0;
    for(int k=0;k<64;k++){
        double energy=0,transient=0,late=0;
        int a=c.clock.edge[k],b=c.clock.edge[k+1];
        for(int i=a;i<b;i++){
            auto s=pcm[i];
            peak=max({peak,fabs(double(s.l)),fabs(double(s.r))});
            double mid=(s.l+s.r)*.5;
            z+=.0156*(mid-z);
            lo+=z*z;
            energy+=(s.l*s.l+s.r*s.r)*.5;
            if(i-a<4800)transient+=z*z;
            if(i-a>=9600 && i-a<14400)late+=z*z;
        }
        hits+=transient;off+=late;
        power+=energy;
        double rms=sqrt(energy/(b-a)+1e-10);
        if(k>0 && k<60)drift+=abs(rms-prev);
        prev=rms;
        if(k<60)levelError+=abs(log((rms+.008)/.135));
    }
    double pulse=hits/(hits+off+1e-9), bass=sqrt(lo/(power+1e-10));
    double grade=100-28*levelError/60-14*abs(bass-.70)-18*(1-pulse)
                 -15*max(0.,peak-.88)-3*drift-16*vocal;
    return {clamp(grade,0.,100.),sqrt(power/pcm.size()),pulse,bass,peak,vocal};
}
