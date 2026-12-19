#include "Elastic.hpp"
#include <cassert>
#include <cstdio>
using namespace std;
int main(){
 vector<float> a(22*clockHz),b(a.size());
 for(int i=0;i<a.size();i++){a[i]=.15*sin(2*M_PI*440*i/clockHz);b[i]=.5*a[i];}
 CPClip x{a.data(),a.data(),int(a.size()),clockHz,120,0,1,1};
 CPClip y{b.data(),b.data(),int(b.size()),clockHz,125,0,1,1};
 assert(localTrim(x,y,6,6)>1.58 && localTrim(y,x,6,6)<.64);
 vector<float> l(clockHz*6),r(l.size());
 auto run=[&](int count){render(l.data(),r.data(),count);};
 auto hz=[&](){int count=0;for(int j=1;j<clockHz;j++)count+=l[j-1]<=0 && l[j]>0;return count;};
 loadA(x);selectLiveSide(0);setDeckControls(0,1,1.08);setPlaying(1);run(clockHz);
 assert(hz()>470);setAssist(1,1,2);run(clockHz);
 printf("key lock at +8%%: %d Hz\n",hz());assert(abs(hz()-440)<3);
 assert(returnTempo(2));run(clockHz);assert(driveState().returning && driveState().speed<1.08);
 run(3*clockHz);assert(!driveState().returning && driveState().speed==1);
 void* raw=prepareIntro(y,120,2,1);setLocalTrim(raw,1.4);
 assert(abs(cueEnd(raw)-3.84)<1./clockHz);
 queueDeck(y,raw,8,0);
 auto before=readState();
 auto settings=mixSettings();
 vector<float> excerpt(40*clockHz);
 assert(mixExcerpt(x,y,raw,8,settings,1,excerpt.data(),20*clockHz)==20*clockHz);
 assert(readState().time==before.time && readState().queued);
 assert(abs(*max_element(excerpt.begin()+26*clockHz,excerpt.begin()+28*clockHz)-.105)<.001);
 seekTo(8);run(clockHz);
 setPlaying(0);assert(resetOverlap());assert(readState().time==4);
 seekTo(8);setPlaying(1);run(4*clockHz);
 assert(readState().swapped && driveState().returning);
 assert(abs(driveState().speed-.96)<1.e-5);
 run(clockHz);assert(abs(hz()-440)<3 && driveState().speed>.96);
 run(4*clockHz);assert(!driveState().returning);
 assert(abs(*max_element(l.begin(),l.begin()+clockHz)-.105)<.001);
 loadA({});freeIntro(raw);
 puts("PASS gain, pause reset, lock, manual and automatic recovery");
}
