import hashlib
import plistlib
import unittest
from build_original_first_login_observer import hooks, CLASS
from prepare_original_startup_ui import closure


class HookTests(unittest.TestCase):
    def fixture(self):
        activity='''.method public onLoadNativeLibraries()V
    .locals 3
    :try_start_0
    invoke-static {v0}, Ljava/lang/System;->loadLibrary(Ljava/lang/String;)V
.end method
'''
        identity='''.method private static credential(Landroid/content/Context;)Ljava/lang/String;
    const-string v7, "v0.4 installation-credential-created"
.end method
.method private static serverRegister(Landroid/content/Context;Ljava/lang/String;)V
    goto/16 :goto_0
    const-string v5, "v0.4 enrollment-confirmed-existing"
    :cond_2
    new-instance v9, Lorg/json/JSONObject;
.end method
'''
        return activity,identity

    def test_hooks_precede_native_load_and_use_only_existing_registration_callbacks(self):
        activity,identity=hooks(*self.fixture())
        self.assertLess(activity.index(CLASS),activity.index('Ljava/lang/System;->loadLibrary'))
        self.assertEqual(identity.count(CLASS+'->registeredFromResponse'),2)
        self.assertEqual(identity.count(CLASS+'->registrationFailed'),1)
        self.assertNotIn('https://',identity)
        with self.assertRaises(ValueError):hooks(activity,identity)

    def test_unknown_loader_or_old_identity_is_rejected(self):
        activity,identity=self.fixture()
        for a,i in [(activity.replace('loadLibrary','other'),identity),
                    (activity,identity.replace('v0.4','v0.3'))]:
            with self.assertRaises(ValueError):hooks(a,i)


class DependencyTests(unittest.TestCase):
    def fixture(self,texture=True):
        values={'ui/test.csb':b'ui/atlas.plist\0ui/frame.png\0',
            'ui/atlas.plist':plistlib.dumps(dict(frames={'ui/frame.png':{}},metadata={'textureFileName':'atlas.png'}))}
        if texture:values['ui/atlas.png']=b'pixels'
        class Resources:
            rows={('project.manifest',k):{} for k in values}
            def get(self,manifest,path):
                if path not in values:raise KeyError(path)
                raw=values[path];return raw,hashlib.sha256(raw).hexdigest()
        return Resources()

    def test_atlas_frame_is_resolved_through_its_real_texture(self):
        records,missing,frames=closure(self.fixture(),['ui/test.csb'])
        self.assertEqual(missing,[])
        self.assertIn('ui/atlas.png',records)
        self.assertNotIn('ui/frame.png',records)
        self.assertEqual(frames[0]['atlases'],['ui/atlas.plist'])

    def test_missing_atlas_texture_prevents_readiness(self):
        _,missing,_=closure(self.fixture(False),['ui/test.csb'])
        self.assertEqual(missing,['ui/atlas.png'])
