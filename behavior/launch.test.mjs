// Launch journeys: from a cold start to the first screen, headless and with zero network.
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

// The first launch itself is in onboarding.test.mjs.
test('an onboarded guest whose music access is undecided sees the explainer, then consent on the tabs', async (t) => {
  const s = session(t, 'device.guest', 'onboarding.done', 'catalog.discovery', 'music.undecided');
  await s.see('MusicExplainer');

  await s.do('Continue');
  await s.see('AnalyticsConsent');
  await s.do('AllowAnalytics');
  await s.see('Home');
});

test('refused music access still enters the app', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery', 'music.refused');
  await s.see('MusicExplainer');

  // Home and Search explain the missing access; Account still works (App Review 5.1.1(v)).
  await s.do('Continue');
  await s.see('MusicAccessUnavailable');
  await s.do('selectTab', { tab: 'account' });
  await s.see('LoginPrompt');
});

test('a revoked Apple ID logs out completely and enters as a guest', async (t) => {
  const s = session(t, 'device.signedIn', 'apple.revoked', 'catalog.discovery');

  // A guest again: the account tab shows the guest screen. No sign-in prompt, as after any
  // logout — the forced one goes through the same logout().
  await s.see('Home');
  await s.do('selectTab', { tab: 'account' });
  await s.see('AccountGuest');
});

test('three failed fetches still enter the app', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'db.sectionsFail', 'timing.slowRetry');

  await s.see('Splash', { retry: { attempt: 1, of: 3, reason: 'connectionError' } });
  await s.see('Home');
});

test('a lost login row is rebuilt from the keychain and the firebase session', async (t) => {
  const s = session(t, 'device.signedIn', 'login.rowLost', 'catalog.discovery', 'account.u1');

  // Signed in again: the account tab shows the account, not the guest screen.
  await s.see('Home');
  await s.do('selectTab', { tab: 'account' });
  await s.see('Account');
});

test('a signed-in user without a player is sent to the picker', async (t) => {
  const s = session(t, 'device.signedIn', 'player.none', 'catalog.discovery');

  await s.see('PlayerPicker', { mode: 'onboarding' });
});

test('a returning guest who answered before is not asked again', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');

  // Asked again, the focus would be AnalyticsConsent.
  await s.see('Home');
});

test('an album without a music fixture ends the cli with code 3', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery', 'music.noAlbums');

  await assert.rejects(s.see('Home'), /exited with code 3: network violation: missing music fixture: album 1440935467/);
});

test('a guest who refuses analytics enters the app with it off', async (t) => {
  const s = session(t, 'device.guest', 'onboarding.done', 'catalog.discovery');
  await s.see('AnalyticsConsent');

  await s.do('DenyAnalytics');
  await s.see('Home');
  await s.do('selectTab', { tab: 'account' });
  await s.see('LoginPrompt');
  await s.do('dismiss');
  await s.see('AccountGuest');
  await s.do('OpenSettings');
  await s.see('Settings', { analyticsEnabled: false });
  assert.deepEqual(await s.events(), []);
});
