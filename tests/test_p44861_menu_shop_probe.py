from pathlib import Path
s=(Path(__file__).parents[1]/'client/p44861_menu_shop_probe.js').read_text(encoding='utf-8')
required=[
 'SAOMDP44861MenuShopProbe','menu-release-gate-enter','menu-release-gate-result',
 'menu-node-resolved','menu-node-visibility','menu-node-touch-state',
 'diamond_shop_base','0x12397e0','knownShopFeatureId:15','modifiesGameLogic:false'
]
for x in required: assert x in s,x
for bad in ['retval.replace(', 'result.replace(', 'Interceptor.replace(', 'Memory.patchCode(', 'writePointer(', 'writeU32(', 'args[1]=', 'args[1] =']:
    assert bad not in s,bad
print('PASS: P4.48.61 probe is observation-only by static source checks')
