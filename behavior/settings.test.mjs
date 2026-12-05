// Settings is a view model over the account: the consent toggle for everyone, and for a signed-in
// user logout (confirmed in Core's alert) and account deletion (a fresh Apple sign-in first).
// Signing out either way shows the guest account without the sign-in prompt (parity 11).
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

const signedIn = ['device.signedIn', 'consent.given', 'catalog.discovery', 'account.u1'];

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

async function openSettings(s) {
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));
  await s.do({ action: 'selectTab', payload: { tab: 'account' }, expectation: ({ name }) => assert.equal(name, 'Account') });
  await s.do({
    action: 'OpenSettings',
    expectation: ({ name, state }) => {
      assert.equal(name, 'Settings');
      assert.equal(state.isLoggedIn, true);
    },
  });
}

test('logging out asks first, then shows the guest account without the sign-in prompt', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do({ action: 'Logout', expectation: ({ name }) => assert.equal(name, 'LogoutConfirm') });
  await s.do({ action: 'Confirm', expectation: ({ name }) => assert.equal(name, 'AccountGuest') });
});

test('a deleted account signs out to the guest account', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do({ action: 'DeleteAccount', expectation: ({ name }) => assert.equal(name, 'DeleteAccount') });
  await s.do({ action: 'Reauthenticated', expectation: ({ name }) => assert.equal(name, 'AccountGuest') });
});

test('analytics consent is withdrawn from settings', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do({
    action: 'SetAnalytics',
    payload: { enabled: false },
    expectation: ({ state }) => assert.equal(state.analyticsEnabled, false),
  });
});

test('a cancelled apple sheet keeps the account and shows no error', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do({ action: 'DeleteAccount', expectation: ({ name }) => assert.equal(name, 'DeleteAccount') });
  await s.do({
    action: 'ReauthFailed',
    payload: { failure: 'canceled' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'DeleteAccount');
      assert.equal(state.failure, undefined);
    },
  });
  await s.do({ action: 'Cancel', expectation: ({ name, state }) => {
    assert.equal(name, 'Settings');
    assert.equal(state.isLoggedIn, true);
  } });
});

test('changing the player opens the picker over settings and closes once one is chosen', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do({
    action: 'ChangePlayer',
    expectation: ({ name, state }) => {
      assert.equal(name, 'PlayerPicker');
      assert.equal(state.mode, 'change');
      assert.equal(state.current, 'appleMusic');
    },
  });
  await s.do({
    action: 'Choose',
    payload: { player: 'appleMusic' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'Settings');
      assert.equal(state.player, 'appleMusic');
    },
  });
});

test('opening the apple sheet to delete the account is logged', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);
  await s.do({ action: 'DeleteAccount', expectation: ({ name }) => assert.equal(name, 'DeleteAccount') });

  await s.do({ action: 'AppleSheetOpened' });

  assert.equal(await s.eventCount('delete_account_confirm'), 1);
});
