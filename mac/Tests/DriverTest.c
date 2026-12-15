// Exercise the exported HAL interface in isolation without changing Core Audio.
#include <CoreAudio/AudioServerPlugIn.h>
#include <CoreFoundation/CFPlugInCOM.h>
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static AudioServerPlugInDriverRef driver;
#define API (*driver)
static UInt32 getU32(UInt32 id, UInt32 sel, UInt32 scope) {
    AudioObjectPropertyAddress address={sel,scope,0};
    UInt32 size=0, val=0;
    assert(API->HasProperty(driver,id,0,&address));
    assert(API->GetPropertyDataSize(driver,id,0,&address,0,NULL,&size)==noErr && size==4);
    assert(API->GetPropertyData(driver,id,0,&address,0,NULL,4,&size,&val)==noErr && size==4);
    return val;
}

int main(int argc, char **argv) {
    assert(argc==2);
    CFURLRef url=CFURLCreateFromFileSystemRepresentation(NULL,(const UInt8*)argv[1],strlen(argv[1]),true);
    CFPlugInRef plugin=CFPlugInCreate(NULL,url);
    assert(plugin);
    CFArrayRef factories=CFPlugInFindFactoriesForPlugInTypeInPlugIn(kAudioServerPlugInTypeUUID,plugin);
    assert(factories && CFArrayGetCount(factories)==1);
    IUnknownVTbl **obj=CFPlugInInstanceCreate(NULL,CFArrayGetValueAtIndex(factories,0),kAudioServerPlugInTypeUUID);
    assert(obj);
    assert((*obj)->QueryInterface(obj,CFUUIDGetUUIDBytes(kAudioServerPlugInDriverInterfaceUUID),(LPVOID*)&driver)==S_OK);
    AudioServerPlugInHostInterface fakeHost={0};
    assert(API->Initialize(driver,&fakeHost)==noErr);
    UInt32 dev=getU32(kAudioObjectPlugInObject,kAudioPlugInPropertyDeviceList,kAudioObjectPropertyScopeGlobal);
    UInt32 in=getU32(dev,kAudioDevicePropertyStreams,kAudioObjectPropertyScopeInput);
    UInt32 out=getU32(dev,kAudioDevicePropertyStreams,kAudioObjectPropertyScopeOutput);
    assert(in!=out);
    assert(getU32(dev,kAudioDevicePropertyDeviceCanBeDefaultDevice,kAudioObjectPropertyScopeInput));
    assert(!getU32(dev,kAudioDevicePropertyDeviceCanBeDefaultDevice,kAudioObjectPropertyScopeOutput));
    assert(getU32(in,kAudioStreamPropertyDirection,kAudioObjectPropertyScopeGlobal)==1);
    assert(getU32(out,kAudioStreamPropertyDirection,kAudioObjectPropertyScopeGlobal)==0);
    assert(API->StartIO(driver,dev,1)==0 && API->StartIO(driver,dev,2)==0);
    UInt64 ticks=0,seed=0; Float64 frames=0;
    assert(API->GetZeroTimeStamp(driver,dev,1,&frames,&ticks,&seed)==noErr && seed>0);
    usleep(24000);
    assert(API->GetZeroTimeStamp(driver,dev,1,&frames,&ticks,&seed)==noErr && frames>=512);
    AudioServerPlugInIOCycleInfo cycle={0};
    float expected[960], result[960];
    for (int i=0;i<480;i++) expected[2*i]=expected[2*i+1]=(i%100-50)/50.f;
    const UInt32 readOp=kAudioServerPlugInIOOperationReadInput, writeOp=kAudioServerPlugInIOOperationWriteMix;
    for(int n=0;n<240;n++) {
        cycle.mInputTime.mSampleTime=cycle.mOutputTime.mSampleTime=n*480;
        memset(result,1,sizeof result);
        assert(API->DoIOOperation(driver,dev,in,1,readOp,480,&cycle,result,NULL)==noErr);
        for(int i=0;i<960;i++) assert(result[i]==0);
        assert(API->DoIOOperation(driver,dev,out,2,writeOp,480,&cycle,expected,NULL)==noErr);
        assert(API->DoIOOperation(driver,dev,in,1,readOp,480,&cycle,result,NULL)==noErr);
        assert(memcmp(expected,result,sizeof result)==0);
    }
    assert(API->StopIO(driver,dev,1)==0 && API->StopIO(driver,dev,2)==0);
    assert(API->StartIO(driver,dev,1)==0);
    assert(API->DoIOOperation(driver,dev,in,1,readOp,480,&cycle,result,NULL)==noErr);
    for(int i=0;i<960;i++) assert(result[i]==0);
    assert(API->StopIO(driver,dev,1)==0);
    printf("PASS HAL factory, timestamp, 2 clients, 115200 frames, gaps, wrap and restart silence\n");
    API->Release(driver);
    (*obj)->Release(obj);
    CFRelease(factories); CFRelease(plugin); CFRelease(url);
    return 0;
}
