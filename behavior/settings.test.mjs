// Settings is a view model over the account: the consent toggle for everyone, and for a signed-in
// user logout (confirmed in Core's alert) and account deletion (a fresh Apple sign-in first).
// Signing out either way shows the guest account without the sign-in prompt (parity 11).
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

const signedIn = ['device.signedIn', 'consent.given', 'catalog.discovery', 'account.u1'];

async function openSettings(s) {
  await s.see('Home', { phase: 'ready' });
  await s.do('selectTab', { tab: 'account' });
  await s.see('Account');
  await s.do('OpenSettings');
  await s.see('Settings', { isLoggedIn: true });
}

test('logging out asks first, then shows the guest account without the sign-in prompt', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do('Logout');
  await s.see('LogoutConfirm');
  await s.do('Confirm');
  await s.see('AccountGuest');
});

test('a deleted account signs out to the guest account', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do('DeleteAccount');
  await s.see('DeleteAccount');
  await s.do('Reauthenticated');
  await s.see('AccountGuest');
});

test('analytics consent is withdrawn from settings', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do('SetAnalytics', { enabled: false });
  await s.see('Settings', { analyticsEnabled: false });
});

test('a cancelled apple sheet keeps the account and shows no error', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do('DeleteAccount');
  await s.see('DeleteAccount');
  await s.do('ReauthFailed', { failure: 'canceled' });
  await s.see('DeleteAccount', { failure: undefined });
  await s.do('Cancel');
  await s.see('Settings', { isLoggedIn: true });
});

test('changing the player opens the picker over settings and closes once one is chosen', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);

  await s.do('ChangePlayer');
  await s.see('PlayerPicker', { mode: 'change', current: 'appleMusic' });
  await s.do('Choose', { player: 'appleMusic' });
  await s.see('Settings', { player: 'appleMusic' });
});

test('opening the apple sheet to delete the account is logged', async (t) => {
  const s = session(t, ...signedIn);
  await openSettings(s);
  await s.do('DeleteAccount');
  await s.see('DeleteAccount');

  await s.do('AppleSheetOpened');

  assert.equal(await s.eventCount('delete_account_confirm'), 1);
});
