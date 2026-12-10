/* P64-Spur als GCR-Bitstrom (Leselogik wie VICE) oder Pulspositionen ausgeben.
   Bauen: gcc -O2 -I. -I<vice>/src/lib/p64 -o p64spur p64spur.c <vice>/src/lib/p64/p64.c
   Aufruf: p64spur bild.p64 <halbspur> <zone> [p|r]  (Halbspur = Spur*2, Zone 3 = Spur 1-17,
           p = Pulspositionen, r = um eine halbe Umdrehung gedreht dekodieren) */
#include <stdio.h>
#include <stdlib.h>
#include "p64.h"
int main(int c,char**v){FILE*f=fopen(v[1],"rb");fseek(f,0,2);long n=ftell(f);rewind(f);
unsigned char*b=malloc(n);fread(b,1,n,f);fclose(f);
TP64MemoryStream s;P64MemoryStreamCreate(&s);P64MemoryStreamWrite(&s,b,n);P64MemoryStreamSeek(&s,0);
static TP64Image im;P64ImageCreate(&im);if(!P64ImageReadFromStream(&im,&s)){puts("read fail");return 1;}
int ht=atoi(v[2]),z=atoi(v[3]);
if(c>4&&v[4][0]=='r'){ /* um eine halbe Umdrehung drehen - keine blinde Stelle am Spurende */
  PP64PulseStream o=&im.PulseStreams[0][ht];static TP64PulseStream n;P64PulseStreamCreate(&n);
  int i=o->UsedFirst;while(i>=0){P64PulseStreamAddPulse(&n,(o->Pulses[i].Position+1600000u)%3200000u,o->Pulses[i].Strength);i=o->Pulses[i].Next;}
  im.PulseStreams[0][ht]=n;c=4;}
if(c>4){PP64PulseStream p=&im.PulseStreams[0][ht];int i=p->UsedFirst;while(i>=0){printf("%u\n",p->Pulses[i].Position);i=p->Pulses[i].Next;}return 0;}
static unsigned char g[65536];unsigned l=P64PulseStreamConvertToGCRWithLogic(&im.PulseStreams[0][ht],g,65536*8,z);
fwrite(g,1,(l+7)/8,stdout);return 0;}
