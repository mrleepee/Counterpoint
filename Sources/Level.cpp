#include "Intro.hpp"
#include <algorithm>
#include <cmath>
#include <vector>

// Robust local energy after the library trim. Ignore quiet gaps and
// suppress sub-bass so a breakdown doesn't send the next drop into clipping.
static double measured(CPClip c,double from,double to){
    if(c.hz<=0)return 0;
    int begin=std::max(0,int(from*c.hz)),end=std::min(c.frames,int(to*c.hz));
    const int window=int(.4*c.hz);
    std::vector<double> levels;
    const double hp=1-std::exp(-6.2831853*65/c.hz);
    const double shelf=1-std::exp(-6.2831853*1600/c.hz);
    double bass[2]={},mid[2]={},sum=0;
    for(int i=begin;i<end;i++){
        for(int k=0;k<2;k++){
            double x=(k?c.right:c.left)[i]*c.gain;
            bass[k]+=hp*(x-bass[k]);mid[k]+=shelf*(x-mid[k]);
            double v=x-bass[k]+.55*(x-mid[k]);
            sum+=v*v;
        }
        if((i-begin+1)%window==0){
            if(sum/(2*window)>1e-5)levels.push_back(sum/(2*window));
            sum=0;
        }
    }
    if(levels.size()<3)return 0;
    std::sort(levels.begin(),levels.end());
    return levels[levels.size()*3/5];
}
double localTrim(CPClip a,CPClip b,double out,double full){
    double left=measured(a,out-6,out),right=measured(b,full,full+6);
    if(!left || !right)return 1;
    return std::clamp(std::sqrt(left/right),.631,1.585);
}
