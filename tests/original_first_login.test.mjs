import test from 'node:test';
import assert from 'node:assert/strict';
import {mayStartOriginalFirstLogin, armOriginalTutorialCheck, ENGINE_SHA256,
  ORIGINAL_INSTRUCTION, CANDIDATE_INSTRUCTION, TUTORIAL_CALLSITE} from '../client/experimental/original_first_login.mjs';

const observation = {version: 1, observedBeforeNativeBoot: true, existingCredential: false,
  existingPublicIdentity: false, nativeSavePresent: false, selectedPartyPresent: false,
  enrollmentId: 'a'.repeat(32)};
const registration = {enrollmentId: observation.enrollmentId, authenticated: true,
  created: true, playerId: '11111111-2222-4333-8444-555555555555'};

test('all existing-account and unknown observations refuse native changes', () => {
  assert.equal(mayStartOriginalFirstLogin(observation, registration), true);
  for (const key of ['existingCredential', 'existingPublicIdentity', 'nativeSavePresent', 'selectedPartyPresent']) {
    assert.equal(mayStartOriginalFirstLogin({...observation, [key]: true}, registration), false);
    const missing = {...observation}; delete missing[key];
    assert.equal(mayStartOriginalFirstLogin(missing, registration), false);
  }
  for (const change of [{created: false}, {authenticated: false}, {enrollmentId: 'b'.repeat(32)}, {playerId: ''}, {playerId: '100000001'}])
    assert.equal(mayStartOriginalFirstLogin(observation, {...registration, ...change}), false);
  assert.equal(mayStartOriginalFirstLogin({...observation, observedBeforeNativeBoot: false}, registration), false);
});

test('candidate changes one verified callsite, preserves other bytes, and restores it', () => {
  const bytes = new Map([[TUTORIAL_CALLSITE, ORIGINAL_INSTRUCTION], [0xba3f5c, '20008052']]);
  const memory = {readHex: rva => bytes.get(rva), replaceChecked(rva, expected, replacement) {
    assert.equal(bytes.get(rva), expected); bytes.set(rva, replacement);
  }};
  const armed = armOriginalTutorialCheck({observation, registration, engineSha256: ENGINE_SHA256, memory});
  assert.equal(bytes.get(TUTORIAL_CALLSITE), CANDIDATE_INSTRUCTION);
  assert.equal(bytes.get(0xba3f5c), '20008052');
  armed.abort(); armed.finish();
  assert.equal(bytes.get(TUTORIAL_CALLSITE), ORIGINAL_INSTRUCTION);
});

test('existing profile, wrong engine and unexpected bytes never write', () => {
  let writes = 0;
  const memory = {readHex: () => 'ffffffff', replaceChecked() { writes++; }};
  const base = {observation, registration, engineSha256: ENGINE_SHA256, memory};
  assert.throws(() => armOriginalTutorialCheck({...base, observation: {...observation, nativeSavePresent: true}}));
  assert.throws(() => armOriginalTutorialCheck({...base, engineSha256: 'wrong'}));
  assert.throws(() => armOriginalTutorialCheck(base));
  assert.equal(writes, 0);
});
