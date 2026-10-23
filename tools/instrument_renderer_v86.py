"""Add read-only Java lifecycle traces; preserve native declarations and call order."""
import argparse, hashlib
from pathlib import Path

def patch(root):
 path=root/'smali/org/cocos2dx/lib/Cocos2dxRenderer.smali'
 assert hashlib.sha256(path.read_bytes()).hexdigest()=='00a3756136c62b6c1334c28c06b79ed0ff89a49b8199aedb8383499e414faa49'
 text=path.read_text(encoding='utf-8')
 def replace(a,b):
  nonlocal text
  assert text.count(a)==1,a
  text=text.replace(a,b,1)
 helper='''
.method public static traceLifecycle(Ljava/lang/String;)V
    .locals 2
    const-string v0, "SAOMD_RENDER_JAVA"
    new-instance v1, Ljava/lang/Throwable;
    invoke-direct {v1, p0}, Ljava/lang/Throwable;-><init>(Ljava/lang/String;)V
    invoke-static {v0, p0, v1}, Landroid/util/Log;->i(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I
    return-void
.end method
'''
 replace('# instance fields','# instance fields\n.field private mTraceThread:J')
 replace('    invoke-direct {p0}, Ljava/lang/Object;-><init>()V','    invoke-direct {p0}, Ljava/lang/Object;-><init>()V\n    const-string v0, "renderer-created"\n    invoke-static {v0}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V')
 replace('# virtual methods',helper+'\n# virtual methods')
 # A trace on the first draw of EACH actual rendering thread, not every frame.
 replace('.method public onDrawFrame(Ljavax/microedition/khronos/opengles/GL10;)V\n    .locals 4\n\n    sget-wide v0, Lorg/cocos2dx/lib/Cocos2dxRenderer;->sAnimationInterval:J','''.method public onDrawFrame(Ljavax/microedition/khronos/opengles/GL10;)V
    .locals 4
    invoke-static {}, Ljava/lang/Thread;->currentThread()Ljava/lang/Thread;
    move-result-object v0
    invoke-virtual {v0}, Ljava/lang/Thread;->getId()J
    move-result-wide v0
    iget-wide v2, p0, Lorg/cocos2dx/lib/Cocos2dxRenderer;->mTraceThread:J
    cmp-long v2, v0, v2
    if-eqz v2, :trace_draw_done
    iput-wide v0, p0, Lorg/cocos2dx/lib/Cocos2dxRenderer;->mTraceThread:J
    const-string v0, "first-draw-on-thread"
    invoke-static {v0}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V
    :trace_draw_done
    sget-wide v0, Lorg/cocos2dx/lib/Cocos2dxRenderer;->sAnimationInterval:J''')
 replace('    invoke-static {p1, p2}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->nativeInit(II)V','''    const-string p1, "surface-created-before-init"
    invoke-static {p1}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V
    iget p1, p0, Lorg/cocos2dx/lib/Cocos2dxRenderer;->mScreenWidth:I
    invoke-static {p1, p2}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->nativeInit(II)V
    const-string p1, "surface-created-after-init"
    invoke-static {p1}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V''')
 replace('.method public handleOnResume()V\n    .locals 0','.method public handleOnResume()V\n    .locals 1\n    const-string v0, "renderer-resume"\n    invoke-static {v0}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V')
 replace('.method public handleOnPause()V\n    .locals 1','.method public handleOnPause()V\n    .locals 1\n    const-string v0, "renderer-pause"\n    invoke-static {v0}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V')
 path.write_text(text,encoding='utf-8',newline='\n')
 path=root/'smali/org/cocos2dx/lib/Cocos2dxGLSurfaceView.smali'
 assert hashlib.sha256(path.read_bytes()).hexdigest()=='f494783673e0bb7e39f518060c974963f5c2dc9afb791c19ffe6ec131bf12933'
 text=path.read_text(encoding='utf-8')
 for event in ['Attached','Detached']:
  assert f'.method protected on{event}ToWindow' not in text
 # Preserve each superclass lifecycle call exactly once.
 text+='''
.method protected onAttachedToWindow()V
    .locals 1
    const-string v0, "surface-view-attached"
    invoke-static {v0}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V
    invoke-super {p0}, Landroid/opengl/GLSurfaceView;->onAttachedToWindow()V
    return-void
.end method

.method protected onDetachedFromWindow()V
    .locals 1
    const-string v0, "surface-view-detached"
    invoke-static {v0}, Lorg/cocos2dx/lib/Cocos2dxRenderer;->traceLifecycle(Ljava/lang/String;)V
    invoke-super {p0}, Landroid/opengl/GLSurfaceView;->onDetachedFromWindow()V
    return-void
.end method
'''
 path.write_text(text,encoding='utf-8',newline='\n')

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('decoded',type=Path);patch(p.parse_args().decoded)
