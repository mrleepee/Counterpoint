#pragma once
#include "Bridge.h"
#include <vector>
constexpr int clockHz=48000;
struct Stereo { float l,r; };
struct Intro {
 std::vector<Stereo> pcm;
 std::vector<Stereo> styled,review,incoming;
 int reviewLead=0;
 double cue,end;
 bool sync;
 bool printed=false, classic=false;
 double trim=1;
 double start=0, pickup=0, dry=0;
};
inline Stereo sample(CPClip c,double seconds){
 const double f=seconds*c.hz;
 int i=int(f);
 if(i<0 || i+1>=c.frames)return {0,0};
 float a=f-i;
 return {c.left[i]+(c.left[i+1]-c.left[i])*a,c.right[i]+(c.right[i+1]-c.right[i])*a};
}
inline Stereo operator+(Stereo a,Stereo b){return {a.l+b.l,a.r+b.r};}
inline Stereo operator-(Stereo a,Stereo b){return {a.l-b.l,a.r-b.r};}
inline Stereo operator*(Stereo a,float gain){return {a.l*gain,a.r*gain};}
inline Stereo& operator+=(Stereo &a,Stereo b){return a=a+b;}
