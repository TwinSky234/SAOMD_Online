/* New-profile-only tutorial-clear candidate. Not included in installed builds.
 * The caller must provide an account-bound, persisted pre-engine observation.
 * Never infer first login from a timeout, missing metadata, or created=false.
 * This module neither fabricates server success nor resets native models.
 */
export const ENGINE_SHA256 = '16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6';
export const TUTORIAL_CALLSITE = 0xfc553c;
export const ORIGINAL_INSTRUCTION = '887aef97';
export const CANDIDATE_INSTRUCTION = '00008052';

export function mayStartOriginalFirstLogin(observation, registration) {
  if (!observation || !registration) return false;
  return observation.version === 1 && observation.observedBeforeNativeBoot === true &&
    observation.existingCredential === false && observation.existingPublicIdentity === false &&
    observation.nativeSavePresent === false && observation.selectedPartyPresent === false &&
    typeof observation.enrollmentId === 'string' && /^[a-f0-9]{32}$/.test(observation.enrollmentId) &&
    observation.enrollmentId === registration.enrollmentId &&
    registration.authenticated === true && registration.created === true &&
    // This is the authenticated account UUID, not the separate Photon/game ID.
    typeof registration.playerId === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(registration.playerId);
}

/** memory.readHex/replaceChecked must run on the engine's serialized thread.
 * replaceChecked must compare the expected bytes again atomically with write.
 * No automatic activation; the live pre-engine ledger producer is not wired.
 */
export function armOriginalTutorialCheck({observation, registration, engineSha256, memory}) {
  if (!mayStartOriginalFirstLogin(observation, registration)) throw Error('existing or unproven new profile');
  if (engineSha256 !== ENGINE_SHA256) throw Error('unverified engine');
  if (memory.readHex(TUTORIAL_CALLSITE, 4) !== ORIGINAL_INSTRUCTION) throw Error('tutorial instruction mismatch');
  memory.replaceChecked(TUTORIAL_CALLSITE, ORIGINAL_INSTRUCTION, CANDIDATE_INSTRUCTION);
  let active = true;
  return Object.freeze({
    playerId: registration.playerId,
    finish() {
      if (!active) return;
      memory.replaceChecked(TUTORIAL_CALLSITE, CANDIDATE_INSTRUCTION, ORIGINAL_INSTRUCTION);
      active = false;
    },
    abort() { this.finish(); }
  });
}
