#pragma once
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <vector>
#if defined(__ANDROID__) || defined(EXON_LINUX)
#include <EGL/egl.h>
#include <GLES3/gl3.h>
#endif

namespace hwvideo {
// Keep the libretro context separate from the Flutter compositor.
using Proc = void (*)();
struct Callbacks {
  unsigned type;
  void (*reset)();
  uintptr_t (*framebuffer)();
  Proc (*resolve)(const char*);
  bool depth, stencil, bottomLeft;
  unsigned major, minor;
  bool cache;
  void (*destroy)();
  bool debug;
};
static Callbacks cb{};
static unsigned fbo = 0, width = 0, height = 0;
static bool initialized = false;
#if defined(_WIN32)
static HWND window = nullptr;
static HDC dc = nullptr;
static HGLRC gl = nullptr;
struct Restore {
  HDC prev = wglGetCurrentDC();
  HGLRC ctx = wglGetCurrentContext();
  ~Restore() { if (ctx != wglGetCurrentContext()) wglMakeCurrent(prev,ctx); }
};
static Proc resolve(const char* name) {
  auto p = wglGetProcAddress(name);
  if (reinterpret_cast<uintptr_t>(p) <= 3 || reinterpret_cast<uintptr_t>(p)==UINTPTR_MAX)
    p = GetProcAddress(GetModuleHandleW(L"opengl32.dll"),name);
  return reinterpret_cast<Proc>(p);
}
static bool bind() {return gl && wglMakeCurrent(dc,gl);}
static void release() {
  if (gl) {
    if(wglGetCurrentContext()==gl) wglMakeCurrent(nullptr,nullptr);
    wglDeleteContext(gl);
    gl=nullptr;
  }
  if(dc) { ReleaseDC(window,dc); dc=nullptr; }
  if(window){ DestroyWindow(window); window=nullptr; }
}
static bool create(const Callbacks& req) {
  if(req.type!=1 && req.type!=3) return false;
  window=CreateWindowExW(0,L"STATIC",L"",WS_POPUP,0,0,1,1,nullptr,nullptr,GetModuleHandleW(nullptr),nullptr);
  if(!window) return false;
  dc=GetDC(window);
  PIXELFORMATDESCRIPTOR pf{};
  pf.nSize=sizeof(pf);pf.nVersion=1;
  pf.dwFlags=PFD_DRAW_TO_WINDOW|PFD_SUPPORT_OPENGL|PFD_DOUBLEBUFFER;
  pf.iPixelType=PFD_TYPE_RGBA;pf.cColorBits=32;pf.cDepthBits=24;pf.cStencilBits=8;
  const int fmt=ChoosePixelFormat(dc,&pf);
  if(!fmt || !SetPixelFormat(dc,fmt,&pf))return false;
  gl=wglCreateContext(dc);
  if(!bind())return false;
  if(req.type==3) {
    auto make=reinterpret_cast<HGLRC (WINAPI*)(HDC,HGLRC,const int*)>(resolve("wglCreateContextAttribsARB"));
    if(!make)return false;
    const int attrs[]={0x2091,req.major?int(req.major):3,0x2092,req.major?int(req.minor):3,0x9126,1,0};
    auto core=make(dc,nullptr,attrs);
    if(!core)return false;
    wglMakeCurrent(nullptr,nullptr);wglDeleteContext(gl);gl=core;
    if(!bind())return false;
  }
  return resolve("glGenFramebuffers")!=nullptr;
}
#elif defined(__ANDROID__) || defined(EXON_LINUX)
static EGLenum api=EGL_OPENGL_ES_API;
static EGLDisplay display=EGL_NO_DISPLAY;
static EGLContext gl=EGL_NO_CONTEXT;
static EGLSurface surface=EGL_NO_SURFACE;
struct Restore {
  EGLenum saved=eglQueryAPI();
  EGLDisplay d=eglGetCurrentDisplay();
  EGLContext c=eglGetCurrentContext();
  EGLSurface draw=eglGetCurrentSurface(EGL_DRAW),read=eglGetCurrentSurface(EGL_READ);
  ~Restore(){
    eglBindAPI(saved);
    if(c!=eglGetCurrentContext())eglMakeCurrent(d==EGL_NO_DISPLAY?display:d,draw,read,c);
  }
};
static Proc resolve(const char* name){
#ifdef EXON_LINUX
  static auto desktop=dlopen("libGL.so.1",RTLD_LOCAL|RTLD_NOW);
  static auto es=dlopen("libGLESv2.so.2",RTLD_LOCAL|RTLD_NOW);
  auto lib=api==EGL_OPENGL_API?desktop:es;
#else
  static auto lib=dlopen("libGLESv3.so",RTLD_LOCAL|RTLD_NOW);
#endif
  auto ptr=lib?dlsym(lib,name):nullptr;
  return ptr?reinterpret_cast<Proc>(ptr):reinterpret_cast<Proc>(eglGetProcAddress(name));
}
static bool bind(){return gl!=EGL_NO_CONTEXT && eglBindAPI(api) && eglMakeCurrent(display,surface,surface,gl);}
static void release(){
  if(gl!=EGL_NO_CONTEXT){
    if(eglGetCurrentContext()==gl)eglMakeCurrent(display,EGL_NO_SURFACE,EGL_NO_SURFACE,EGL_NO_CONTEXT);
    eglDestroyContext(display,gl);gl=EGL_NO_CONTEXT;
  }
  if(surface!=EGL_NO_SURFACE){eglDestroySurface(display,surface);surface=EGL_NO_SURFACE;}
}
static bool create(const Callbacks& req){
#ifdef EXON_LINUX
  const bool desktop=req.type==1 || req.type==3;
#else
  const bool desktop=false;
#endif
  if(!desktop && req.type!=2 && req.type!=4 && req.type!=5)return false;
  api=desktop?EGL_OPENGL_API:EGL_OPENGL_ES_API;
  if(!eglBindAPI(api))return false;
  display=eglGetDisplay(EGL_DEFAULT_DISPLAY);
  if(display==EGL_NO_DISPLAY || !eglInitialize(display,nullptr,nullptr))return false;
  const EGLint attrs[]={EGL_SURFACE_TYPE,EGL_PBUFFER_BIT,EGL_RENDERABLE_TYPE,desktop?EGL_OPENGL_BIT:0x0040,EGL_RED_SIZE,8,EGL_GREEN_SIZE,8,EGL_BLUE_SIZE,8,EGL_NONE};
  EGLConfig cfg;EGLint n=0;
  if(!eglChooseConfig(display,attrs,&cfg,1,&n)||!n)return false;
  const EGLint pbuf[]={EGL_WIDTH,1,EGL_HEIGHT,1,EGL_NONE};
  surface=eglCreatePbufferSurface(display,cfg,pbuf);
  if(surface==EGL_NO_SURFACE)return false;
  const EGLint ctx[]={EGL_CONTEXT_CLIENT_VERSION,3,EGL_NONE};
  const EGLint core[]={0x3098,req.major?int(req.major):3,0x30fb,req.major?int(req.minor):3,0x30fd,1,EGL_NONE};
  gl=eglCreateContext(display,cfg,EGL_NO_CONTEXT,desktop?(req.type==3?core:nullptr):ctx);
  return bind();
}
#else
struct Restore {};
static Proc resolve(const char*){return nullptr;}
static bool create(const Callbacks&){return false;}
static void release(){}
static bool bind(){return false;}
#endif
static void close(){
  if(initialized && cb.destroy && bind())cb.destroy();
  initialized=false;
  release();
  cb={};fbo=width=height=0;
}
static bool request(Callbacks* c){
  if(!c || !c->reset || initialized)return false;
  close();
  if(!create(*c)){release();return false;}
  c->resolve=resolve;c->framebuffer=[]()->uintptr_t{return fbo;};
  cb=*c;
  return true;
}
// Only x64 Windows and arm64 Android are packaged; both have a single calling convention.
static bool start(unsigned w,unsigned h){
  if(!cb.reset)return true;
  if(!bind() || !w || !h || w>8192 || h>8192 || uint64_t(w)*h>16777216)return false;
  width=w;height=h;
#define GL_FN(name,ret,...) auto name=reinterpret_cast<ret(*)(__VA_ARGS__)>(resolve(#name)); if(!name)return false
  GL_FN(glGenFramebuffers,void,int,unsigned*);
  GL_FN(glBindFramebuffer,void,unsigned,unsigned);
  GL_FN(glGenTextures,void,int,unsigned*);
  GL_FN(glBindTexture,void,unsigned,unsigned);
  GL_FN(glTexParameteri,void,unsigned,unsigned,int);
  GL_FN(glTexImage2D,void,unsigned,int,int,int,int,int,unsigned,unsigned,const void*);
  GL_FN(glFramebufferTexture2D,void,unsigned,unsigned,unsigned,unsigned,int);
  GL_FN(glCheckFramebufferStatus,unsigned,unsigned);
  glGenFramebuffers(1,&fbo);glBindFramebuffer(0x8D40,fbo);
  unsigned color=0;
  glGenTextures(1,&color);glBindTexture(0x0DE1,color);
  glTexParameteri(0x0DE1,0x2801,0x2600);
  glTexImage2D(0x0DE1,0,0x8058,w,h,0,0x1908,0x1401,nullptr);
  glFramebufferTexture2D(0x8D40,0x8CE0,0x0DE1,color,0);
  glBindTexture(0x0DE1,0);
  if(cb.depth||cb.stencil){
    GL_FN(glGenRenderbuffers,void,int,unsigned*);
    GL_FN(glBindRenderbuffer,void,unsigned,unsigned);
    GL_FN(glRenderbufferStorage,void,unsigned,unsigned,int,int);
    GL_FN(glFramebufferRenderbuffer,void,unsigned,unsigned,unsigned,unsigned);
    unsigned depth=0;glGenRenderbuffers(1,&depth);
    glBindRenderbuffer(0x8D41,depth);
    glRenderbufferStorage(0x8D41,cb.stencil?0x88F0:0x81A6,w,h);
    glFramebufferRenderbuffer(0x8D40,cb.stencil?0x821A:0x8D00,0x8D41,depth);
    glBindRenderbuffer(0x8D41,0);
  }
  if(!fbo||glCheckFramebufferStatus(0x8D40)!=0x8CD5)return false;
  glBindFramebuffer(0x8D40,0);
  initialized=true;cb.reset();return true;
}
static bool read(unsigned w,unsigned h,std::vector<uint8_t>& pixels){
  if(!initialized||w>width||h>height)return false;
  GL_FN(glBindFramebuffer,void,unsigned,unsigned);
  GL_FN(glGetIntegerv,void,unsigned,int*);
  GL_FN(glBindBuffer,void,unsigned,unsigned);
  GL_FN(glPixelStorei,void,unsigned,int);
  GL_FN(glReadPixels,void,int,int,int,int,unsigned,unsigned,void*);
  int old=0,buffer=0;glGetIntegerv(0x8CAA,&old);glGetIntegerv(0x88ED,&buffer);
  glBindFramebuffer(0x8CA8,fbo);glBindBuffer(0x88EB,0);
  const unsigned keys[]={0x0D05,0x0D02,0x0D03,0x0D04};
  int pack[4]={};
  for(int i=0;i<4;i++){glGetIntegerv(keys[i],&pack[i]);glPixelStorei(keys[i],i?0:1);}
  pixels.resize(size_t(w)*h*4);
  glReadPixels(0,0,w,h,0x1908,0x1401,pixels.data());
  for(int i=0;i<4;i++)glPixelStorei(keys[i],pack[i]);
  glBindBuffer(0x88EB,buffer);glBindFramebuffer(0x8CA8,old);
  if(cb.bottomLeft){
    for(unsigned y=0;y<h/2;++y){
      auto row=pixels.begin()+size_t(y)*w*4;
      std::swap_ranges(row,row+size_t(w)*4,pixels.begin()+size_t(h-1-y)*w*4);
    }
  }
  for(size_t i=3;i<pixels.size();i+=4)pixels[i]=255;
  return true;
}
#undef GL_FN
} // namespace hwvideo
