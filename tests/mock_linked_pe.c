/* Development-only test for BitJS's own known PE outputs on Linux/x86-64.
 * Maps the generated sections, supplies redirected-I/O/heap Win64 ABI mocks
 * and executes the actual entry. Not a general Windows loader or Windows test.
 */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/mman.h>
#include <errno.h>
#define MS __attribute__((ms_abi))
static void fail(const char *msg) { fprintf(stderr,"PE fixture: %s\n",msg); exit(111); }
static uint32_t u32(const unsigned char *p) { uint32_t v; memcpy(&v,p,4); return v; }
static uint16_t u16(const unsigned char *p) { uint16_t v; memcpy(&v,p,2); return v; }
static uint64_t u64(const unsigned char *p) { uint64_t v; memcpy(&v,p,8); return v; }
static unsigned page(unsigned n) { return (n+4095u)&~4095u; }
static unsigned last_error;
static void MS __attribute__((noreturn)) f_exit(unsigned code) { _exit(code); }
static intptr_t MS f_handle(int id) { return id==-10?10:id==-11?11:id==-12?12:-1; }
static unsigned MS f_console(intptr_t h,unsigned *mode) { (void)h;(void)mode;return 0; }
static unsigned MS f_error(void) { return last_error; }
static unsigned MS f_read(intptr_t h,void *buf,unsigned n,unsigned *done,void *overlap) {
    if(h!=10 || overlap) fail("ReadFile ABI");
    ssize_t r; do r=read(0,buf,n);while(r<0 && errno==EINTR);
    if(r<0){last_error=1;*done=0;return 0;} *done=(unsigned)r;return 1;
}
static unsigned MS f_write(intptr_t h,const void *buf,unsigned n,unsigned *done,void *overlap) {
    if((h!=11 && h!=12)||overlap)fail("WriteFile ABI");
    ssize_t r;do r=write((int)h-10,buf,n);while(r<0 && errno==EINTR);
    if(r<0){last_error=1;*done=0;return 0;}*done=(unsigned)r;return 1;
}
struct allocation {void *p;size_t n;};
static struct allocation heap[65536];
static void *MS f_alloc(void *base,size_t n,unsigned type,unsigned prot) {
    if(base || type!=0x3000 || prot!=4 || !n)fail("VirtualAlloc ABI");
    void *p=mmap(NULL,n,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);
    if(p==MAP_FAILED)return NULL;
    for(unsigned i=0;i<65536;i++)if(!heap[i].p){heap[i]=(struct allocation){p,n};return p;}
    fail("fixture heap exhausted");return NULL;
}
static unsigned MS f_free(void *p,size_t n,unsigned type) {
    if(n || type!=0x8000)fail("VirtualFree ABI");
    for(unsigned i=0;i<65536;i++)if(heap[i].p==p){if(munmap(p,heap[i].n))fail("munmap");heap[i].p=NULL;return 1;}
    fail("unknown allocation");return 0;
}
static unsigned MS f_unexpected_console(void) { fail("unexpected console path in redirected fixture");return 0; }
static uintptr_t resolve(const char *name) {
#define BIND(s,f) if(!strcmp(name,s))return (uintptr_t)(f)
    BIND("ExitProcess",f_exit); BIND("GetStdHandle",f_handle);
    BIND("GetConsoleMode",f_console); BIND("GetLastError",f_error);
    BIND("ReadFile",f_read); BIND("WriteFile",f_write);
    BIND("VirtualAlloc",f_alloc); BIND("VirtualFree",f_free);
    BIND("ReadConsoleW",f_unexpected_console); BIND("WriteConsoleW",f_unexpected_console);
    BIND("WideCharToMultiByte",f_unexpected_console); BIND("MultiByteToWideChar",f_unexpected_console);
#undef BIND
    fail("unexpected import");return 0;
}
int main(int argc,char **argv) {
    if(argc!=2)fail("one compiler-produced fixture path expected");
    FILE *f=fopen(argv[1],"rb");if(!f)fail("open");
    if(fseek(f,0,SEEK_END))fail("seek");
    long length=ftell(f);if(length<1024 || length>64*1024*1024)fail("size");
    rewind(f);unsigned char *raw=malloc((size_t)length);
    if(!raw||fread(raw,1,(size_t)length,f)!=(size_t)length)fail("read");
    fclose(f);
    unsigned pe=u32(raw+60);if(pe>(unsigned)length-264||memcmp(raw+pe,"PE\0\0",4))fail("header");
    unsigned char *opt=raw+pe+24;
    unsigned n=u16(raw+pe+6),opts=u16(raw+pe+20),size=u32(opt+56),entry=u32(opt+16);
    unsigned hdr=u32(opt+60);
    if(n>16||opts!=240||u16(opt)!=0x20b||size>64*1024*1024||entry>=size||hdr>(unsigned)length||hdr>size)fail("format");
    unsigned char *s=opt+opts;
    if(s+40*n>raw+length)fail("section headers");
    unsigned char *image=mmap(NULL,size,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);
    if(image==MAP_FAILED)fail("map");
    memcpy(image,raw,hdr);
    for(unsigned i=0;i<n;i++){
        unsigned char *h=s+i*40;unsigned vs=u32(h+8),va=u32(h+12),rs=u32(h+16),off=u32(h+20),len=vs>rs?vs:rs;
        if(va>size||len>size-va||off>(unsigned)length||rs>(unsigned)length-off)fail("range");
        if(rs)memcpy(image+va,raw+off,rs);
    }
    unsigned imp=u32(opt+120);if(imp>size-40)fail("import descriptor");
    unsigned ilt=u32(image+imp),dll=u32(image+imp+12),iat=u32(image+imp+16);
    if(dll>size-13||strcasecmp((char*)image+dll,"KERNEL32.dll")||ilt>size-8||iat>size-8)fail("DLL");
    for(unsigned i=0;i<32;i++){
        if(ilt+8*i>size-8||iat+8*i>size-8)fail("thunk range");
        uint64_t thunk=u64(image+ilt+8*i);if(!thunk)break;
        if(thunk>size-3||!memchr(image+thunk+2,0,size-thunk-2))fail("name");
        uintptr_t ptr=resolve((char*)image+thunk+2);memcpy(image+iat+8*i,&ptr,8);
        if(i==31)fail("unterminated thunk array");
    }
    if(mprotect(image,page(hdr),PROT_READ))fail("header protect");
    for(unsigned i=0;i<n;i++){
        unsigned char *h=s+i*40;unsigned vs=u32(h+8),va=u32(h+12),rs=u32(h+16),flags=u32(h+36),len=vs>rs?vs:rs;
        int prot=(flags&0x40000000?PROT_READ:0)|(flags&0x80000000?PROT_WRITE:0)|(flags&0x20000000?PROT_EXEC:0);
        if((prot&PROT_WRITE)&&(prot&PROT_EXEC))fail("W+X");
        if(va%4096||page(len)>size-va||mprotect(image+va,page(len),prot))fail("protect");
    }
    ((void(*)(void))(image+entry))();fail("entry returned");
}
