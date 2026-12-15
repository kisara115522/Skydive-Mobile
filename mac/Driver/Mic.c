// Skydive Mobile Mic. Fixed-rate, in-memory loopback for the macOS HAL.
// The plug-in never opens a microphone, file, socket or physical output.
#include <CoreAudio/AudioServerPlugIn.h>
#include <CoreFoundation/CFPlugInCOM.h>
#include <mach/mach_time.h>
#include <math.h>
#include <pthread.h>
#include <stdatomic.h>
#include <string.h>

typedef AudioServerPlugInDriverRef Driver;
typedef AudioObjectID ID;
typedef const AudioObjectPropertyAddress *Address;
typedef const AudioServerPlugInIOCycleInfo *Cycle;
enum { Plugin=kAudioObjectPlugInObject, Device=2, Input=3, Output=4,
       Rate=48000, Period=512, Capacity=32768 };
#define UID CFSTR("io.github.kisara115522.SkydiveMobile.Mic")
#define NAME CFSTR("Skydive Mobile Mic")
#define Bad kAudioHardwareIllegalOperationError
#define Short kAudioHardwareBadPropertySizeError
#define Unknown kAudioHardwareUnknownPropertyError
#define Invalid kAudioHardwareBadObjectError

static AudioServerPlugInDriverInterface methods;
static AudioServerPlugInDriverInterface *table = &methods;
static AudioServerPlugInHostRef service;
static atomic_uint refs = 1, clients;
static atomic_bool inputEnabled=true, outputEnabled=true;
static atomic_ullong anchor, generation;
static double ticksPerFrame;
static pthread_mutex_t lifecycle = PTHREAD_MUTEX_INITIALIZER;

// The frame number and mono sample occupy one indivisible word. Each side
// reads/writes on the HAL's sample timeline. Missing frames are silent.
_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2, "Requires lock-free 64-bit atomics");
static atomic_ullong samples[Capacity];
static const AudioStreamBasicDescription format = {
    .mSampleRate=Rate, .mFormatID=kAudioFormatLinearPCM,
    .mFormatFlags=kAudioFormatFlagsNativeFloatPacked, .mFramesPerPacket=1,
    .mChannelsPerFrame=2, .mBitsPerChannel=32, .mBytesPerFrame=8, .mBytesPerPacket=8
};

static ULONG retain(void *d) { return atomic_fetch_add(&refs,1)+1; }
static ULONG release(void *d) {
    unsigned n=atomic_load(&refs);
    while (n>1 && !atomic_compare_exchange_weak(&refs,&n,n-1)) {}
    return n>1 ? n-1 : 1;
}

static HRESULT query(void *d, REFIID type, LPVOID *out) {
    if (!out || d != &table) return E_NOINTERFACE;
    *out=NULL;
    CFUUIDRef id=CFUUIDCreateFromUUIDBytes(NULL,type);
    bool ok=CFEqual(id,IUnknownUUID) || CFEqual(id,kAudioServerPlugInDriverInterfaceUUID);
    CFRelease(id);
    if (!ok) return E_NOINTERFACE;
    retain(d);
    *out=d;
    return S_OK;
}

__attribute__((visibility("default")))
void *SkydiveMicFactory(CFAllocatorRef allocator, CFUUIDRef type) {
    if (!type || !CFEqual(type,kAudioServerPlugInTypeUUID)) return NULL;
    retain(&table);
    return &table;
}

static OSStatus initialize(Driver d, AudioServerPlugInHostRef host) {
    if (d != &table) return Invalid;
    service=host;
    mach_timebase_info_data_t scale;
    mach_timebase_info(&scale);
    ticksPerFrame = 1e9 * scale.denom / (scale.numer * (double)Rate);
    atomic_store(&anchor,mach_absolute_time());
    return noErr;
}
static OSStatus createDevice(Driver d, CFDictionaryRef dict, const AudioServerPlugInClientInfo *c, ID *obj) {
    return kAudioHardwareUnsupportedOperationError;
}
static OSStatus destroyDevice(Driver d, ID obj) { return kAudioHardwareUnsupportedOperationError; }
static OSStatus client(Driver d, ID obj, const AudioServerPlugInClientInfo *c) {
    return obj==Device ? noErr : Invalid;
}
static OSStatus change(Driver d, ID obj, UInt64 action, void *data) {
    return kAudioHardwareUnsupportedOperationError;
}

// Use one property definition for discovery, byte counts and retrieval.
static OSStatus property(ID obj, Address a, UInt32 qsize, const void *q,
                         UInt32 cap, UInt32 *count, void *dest) {
    if (!a || !count || obj<Plugin || obj>Output) return Invalid;
    *count=0;
    const bool isInput=a->mScope==kAudioObjectPropertyScopeInput;
    const bool isOutput=a->mScope==kAudioObjectPropertyScopeOutput;
    if (a->mElement!=kAudioObjectPropertyElementMain) return Unknown;
    #define VALUE(x) do { __typeof__(x) val=(x); if (dest && cap<sizeof(val)) return Short; \
        if(dest) memcpy(dest,&val,sizeof(val)); *count=sizeof(val); return noErr; } while(0)
    #define NUMBER(x) VALUE((UInt32)(x))
    #define STRING(x) do { CFStringRef str=(x); if (dest && cap<sizeof(str)) return Short; \
        if(dest) { CFRetain(str); memcpy(dest,&str,sizeof(str)); } *count=sizeof(str); return noErr; } while(0)
    #define IDS(arr,n) do { UInt32 len=(UInt32)(n)*sizeof(ID); if (dest) { \
        len=cap<len ? cap-cap%sizeof(ID):len; if (len) memcpy(dest,(arr),len); } *count=len; return noErr; } while(0)
    ID dev=Device, streams[]={Input,Output};
    switch(a->mSelector) {
        case kAudioObjectPropertyBaseClass: NUMBER(kAudioObjectClassID);
        case kAudioObjectPropertyClass: NUMBER(obj==Plugin ? kAudioPlugInClassID :
                                                obj==Device ? kAudioDeviceClassID : kAudioStreamClassID);
        case kAudioObjectPropertyOwner: NUMBER(obj==Plugin?kAudioObjectUnknown:obj==Device?Plugin:Device);
        case kAudioObjectPropertyName: STRING(obj==Input?CFSTR("Phone voice"):
                                              obj==Output?CFSTR("Phone send"):NAME);
        case kAudioObjectPropertyManufacturer: STRING(CFSTR("Skydive Mobile"));
        case kAudioObjectPropertyOwnedObjects:
            if (obj==Plugin) IDS(&dev,1);
            if (obj==Device) IDS(streams+(isOutput?1:0),(isInput||isOutput)?1:2);
            return noErr;
        case kAudioObjectPropertyCustomPropertyInfoList: return noErr;
    }
    if (obj==Plugin) {
        switch(a->mSelector) {
            case kAudioPlugInPropertyBundleID: STRING(CFSTR("io.github.kisara115522.SkydiveMobile.MicDriver"));
            case kAudioPlugInPropertyDeviceList: IDS(&dev,1);
            case kAudioPlugInPropertyResourceBundle: STRING(CFSTR(""));
            case kAudioPlugInPropertyBoxList:
            case kAudioPlugInPropertyClockDeviceList: return noErr;
            case kAudioPlugInPropertyTranslateUIDToDevice:
                if (dest && (qsize!=sizeof(CFStringRef) || !q)) return Short;
                NUMBER(dest && *(CFStringRef const *)q && CFEqual(*(CFStringRef const *)q,UID) ?
                        Device : kAudioObjectUnknown);
        }
    }
    if (obj==Device) {
        switch (a->mSelector) {
            case kAudioDevicePropertyDeviceUID: STRING(UID);
            case kAudioDevicePropertyModelUID: STRING(CFSTR("SkydiveMic48k"));
            case kAudioDevicePropertyTransportType: NUMBER(kAudioDeviceTransportTypeVirtual);
            case kAudioDevicePropertyRelatedDevices: IDS(&dev,1);
            case kAudioDevicePropertyClockDomain:
            case kAudioDevicePropertyIsHidden:
            case kAudioDevicePropertyDeviceCanBeDefaultSystemDevice:
            case kAudioDevicePropertySafetyOffset:
            case kAudioDevicePropertyLatency: NUMBER(0);
            case kAudioDevicePropertyDeviceIsAlive: NUMBER(1);
            case kAudioDevicePropertyDeviceIsRunning: NUMBER(atomic_load(&clients)>0);
            case kAudioDevicePropertyDeviceCanBeDefaultDevice: NUMBER(isInput);
            case kAudioDevicePropertyStreams: IDS(streams+(isOutput?1:0),(isInput||isOutput)?1:2);
            case kAudioObjectPropertyControlList: return noErr;
            case kAudioDevicePropertyNominalSampleRate: VALUE((Float64)Rate);
            case kAudioDevicePropertyAvailableNominalSampleRates: {
                AudioValueRange rates={Rate,Rate}; VALUE(rates);
            }
            case kAudioDevicePropertyPreferredChannelsForStereo: {
                UInt32 channels[]={1,2}; IDS(channels,2);
            }
            case kAudioDevicePropertyPreferredChannelLayout: {
                AudioChannelLayout layout={ .mChannelLayoutTag=kAudioChannelLayoutTag_Stereo };
                *count=offsetof(AudioChannelLayout,mChannelDescriptions);
                if (dest && cap<*count) return Short;
                if (dest) memcpy(dest,&layout,*count);
                return noErr;
            }
            case kAudioDevicePropertyZeroTimeStampPeriod: NUMBER(Period);
        }
    }
    if (obj==Input || obj==Output) {
        switch(a->mSelector) {
            case kAudioStreamPropertyDirection: NUMBER(obj==Input);
            case kAudioStreamPropertyIsActive:
                NUMBER(atomic_load(obj==Input?&inputEnabled:&outputEnabled));
            case kAudioStreamPropertyStartingChannel: NUMBER(1);
            case kAudioStreamPropertyTerminalType:
                NUMBER(obj==Input ? kAudioStreamTerminalTypeMicrophone : kAudioStreamTerminalTypeLine);
            case kAudioStreamPropertyLatency: NUMBER(0);
            case kAudioStreamPropertyPhysicalFormat:
            case kAudioStreamPropertyVirtualFormat: VALUE(format);
            case kAudioStreamPropertyAvailablePhysicalFormats:
            case kAudioStreamPropertyAvailableVirtualFormats: {
                AudioStreamRangedDescription desc={format,{Rate,Rate}}; VALUE(desc);
            }
        }
    }
    return Unknown;
}

static Boolean has(Driver d, ID obj, pid_t pid, Address a) {
    UInt32 size;
    return property(obj,a,0,NULL,0,&size,NULL)==noErr;
}
static OSStatus writable(Driver d, ID obj, pid_t pid, Address a, Boolean *value) {
    if (!value || !has(d,obj,pid,a)) return Unknown;
    *value=(a->mSelector==kAudioStreamPropertyIsActive);
    return noErr;
}
static OSStatus sizeOf(Driver d,ID obj,pid_t pid,Address a,UInt32 size,const void *q,UInt32 *count) {
    return property(obj,a,size,q,0,count,NULL);
}
static OSStatus get(Driver d,ID obj,pid_t pid,Address a,UInt32 size,const void *q,
                    UInt32 cap,UInt32 *count,void *dest) {
    if (!dest && cap) return Bad;
    return property(obj,a,size,q,cap,count,dest);
}
static OSStatus set(Driver d,ID obj,pid_t pid,Address a,UInt32 size,const void *q,UInt32 n,const void *v) {
    Boolean can=false;
    if (writable(d,obj,pid,a,&can)!=noErr || !can) return Unknown;
    if (n!=sizeof(UInt32) || !v) return Short;
    const bool enabled=*(const UInt32 *)v!=0;
    if (atomic_exchange(obj==Input ? &inputEnabled : &outputEnabled, enabled)!=enabled && service)
        service->PropertiesChanged(service,obj,1,a);
    return noErr;
}

static OSStatus start(Driver d, ID obj, UInt32 id) {
    if (obj!=Device) return Invalid;
    pthread_mutex_lock(&lifecycle);
    if (!atomic_load(&clients)) {
        for (int i=0;i<Capacity;++i) atomic_store_explicit(&samples[i],0,memory_order_relaxed);
        atomic_store(&anchor,mach_absolute_time());
        atomic_fetch_add(&generation,1);
    }
    atomic_fetch_add(&clients,1);
    pthread_mutex_unlock(&lifecycle);
    return noErr;
}
static OSStatus stop(Driver d, ID obj, UInt32 id) {
    if (obj!=Device) return Invalid;
    pthread_mutex_lock(&lifecycle);
    bool running=atomic_load(&clients)>0;
    if(running) atomic_fetch_sub(&clients,1);
    pthread_mutex_unlock(&lifecycle);
    return running?noErr:Bad;
}
static OSStatus stamp(Driver d, ID obj, UInt32 id, Float64 *frame, UInt64 *host, UInt64 *seed) {
    if (obj!=Device || !frame || !host || !seed || !ticksPerFrame) return Bad;
    UInt64 zero=atomic_load(&anchor);
    double tick=(double)(mach_absolute_time()-zero);
    *frame=floor(tick/(ticksPerFrame*Period))*Period;
    *host=zero+(UInt64)(*frame*ticksPerFrame);
    *seed=atomic_load(&generation);
    return noErr;
}
static OSStatus will(Driver d, ID obj, UInt32 id, UInt32 op, Boolean *yes, Boolean *inPlace) {
    if (obj!=Device || !yes || !inPlace) return Bad;
    *yes=op==kAudioServerPlugInIOOperationReadInput || op==kAudioServerPlugInIOOperationWriteMix;
    *inPlace=true;
    return noErr;
}
static OSStatus boundary(Driver d, ID obj,UInt32 id,UInt32 op,UInt32 count,Cycle cycle) {
    return obj==Device ? noErr : Invalid;
}
static OSStatus io(Driver d,ID obj,ID stream,UInt32 id,UInt32 op,UInt32 count,
                   Cycle cycle,void *main,void *other) {
    if(obj!=Device || !main || !cycle || count>Capacity) return Bad;
    float *audio=main;
    bool read=op==kAudioServerPlugInIOOperationReadInput;
    if ((read && stream!=Input) || (!read && (stream!=Output ||
            op!=kAudioServerPlugInIOOperationWriteMix))) return Bad;
    const double t=read?cycle->mInputTime.mSampleTime:cycle->mOutputTime.mSampleTime;
    if(!isfinite(t) || fabs(t)>9e15) return Bad;
    const bool live=atomic_load(&inputEnabled) && atomic_load(&outputEnabled) && atomic_load(&clients);
    const int64_t base=(int64_t)t;
    for(UInt32 i=0;i<count;i++) {
        int64_t pos=base+i;
        UInt32 index=(UInt32)pos & (Capacity-1);
        // Match the frame stamp so gaps and stale ring slots read as silence.
        UInt64 tag=((UInt64)(UInt32)pos)<<32;
        if(read) {
            UInt64 word=atomic_load_explicit(&samples[index],memory_order_acquire);
            UInt32 bits=live && pos>=0 && (word>>32)==(tag>>32) ? (UInt32)word : 0;
            float sample; memcpy(&sample,&bits,4);
            audio[2*i]=audio[2*i+1]=sample;
        } else if(pos>=0) {
            float sample=live ? 0.5f*(audio[2*i]+audio[2*i+1]) : 0;
            if(!isfinite(sample)) sample=0;
            UInt32 bits; memcpy(&bits,&sample,4);
            atomic_store_explicit(&samples[index],tag|bits,memory_order_release);
        }
    }
    return noErr;
}
static AudioServerPlugInDriverInterface methods = {
    NULL, query, retain, release, initialize, createDevice, destroyDevice,
    client, client, change, change, has, writable, sizeOf, get, set,
    start, stop, stamp, will, boundary, io, boundary
};
