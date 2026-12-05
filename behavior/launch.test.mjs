// Launch journeys: from a cold start to the first screen, headless and with zero network.
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

test('a first-time guest sees the explainer, continues, and is asked for consent on the tabs', async (t) => {
  const s = session(t, 'device.guest', 'catalog.discovery', 'music.undecided');
  await s.precondition('MusicExplainer');

  await s.do({ action: 'Continue', expectation: ({ name }) => assert.equal(name, 'AnalyticsConsent') });
  await s.do({ action: 'AllowAnalytics', expectation: ({ name }) => assert.equal(name, 'Home') });
});

test('refused music access still enters the app', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery', 'music.refused');
  await s.precondition('MusicExplainer');

  // Home and Search explain the missing access; Account still works (App Review 5.1.1(v)).
  await s.do({ action: 'Continue', expectation: ({ name }) => assert.equal(name, 'MusicAccessUnavailable') });
  await s.do({ action: 'selectTab', payload: { tab: 'account' }, expectation: ({ name }) => assert.equal(name, 'LoginPrompt') });
});

test('a revoked Apple ID logs out completely and enters as a guest', async (t) => {
  const s = session(t, 'device.signedIn', 'apple.revoked', 'catalog.discovery');

  // A guest again: the account tab shows the guest screen. No sign-in prompt, as after any
  // logout — the forced one goes through the same logout().
  await s.precondition('Home');
  await s.do({ action: 'selectTab', payload: { tab: 'account' }, expectation: ({ name }) => assert.equal(name, 'AccountGuest') });
});

test('three failed fetches still enter the app', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'db.sectionsFail', 'timing.slowRetry');

  await s.precondition('Splash', ({ state }) =>
    assert.deepEqual(state.retry, { attempt: 1, of: 3, reason: 'connectionError' }));
  await s.precondition('Home');
});

test('a lost login row is rebuilt from the keychain and the firebase session', async (t) => {
  const s = session(t, 'device.signedIn', 'login.rowLost', 'catalog.discovery', 'account.u1');

  // Signed in again: the account tab shows the account, not the guest screen.
  await s.precondition('Home');
  await s.do({ action: 'selectTab', payload: { tab: 'account' }, expectation: ({ name }) => assert.equal(name, 'Account') });
});

test('a signed-in user without a player is sent to the picker', async (t) => {
  const s = session(t, 'device.signedIn', 'player.none', 'catalog.discovery');

  await s.precondition('PlayerPicker', ({ state }) => assert.equal(state.mode, 'onboarding'));
});

test('a returning guest who answered before is not asked again', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');

  // Asked again, the focus would be AnalyticsConsent.
  await s.precondition('Home');
});

test('an album without a music fixture ends the cli with code 3', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery', 'music.noAlbums');

  await assert.rejects(s.precondition('Home'), /exited with code 3: network violation: missing music fixture: album 1440935467/);
});

test('a guest who refuses analytics enters the app with it off', async (t) => {
  const s = session(t, 'device.guest', 'catalog.discovery');
  await s.precondition('AnalyticsConsent');

  await s.do({ action: 'DenyAnalytics', expectation: ({ name }) => assert.equal(name, 'Home') });
  await s.do({ action: 'selectTab', payload: { tab: 'account' }, expectation: ({ name }) => assert.equal(name, 'LoginPrompt') });
  await s.do({ action: 'dismiss', expectation: ({ name }) => assert.equal(name, 'AccountGuest') });
  await s.do({ action: 'OpenSettings', expectation: ({ name, state }) => {
    assert.equal(name, 'Settings');
    assert.equal(state.analyticsEnabled, false);
  } });
  assert.deepEqual(await s.events(), []);
});
