// The sign-in prompt is a view model. The Apple sheet needs a screen, so `SignIn` uses the
// test credential the CLI's fake auth accepts (phase 5, decision 1).
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

const guestReady = ['device.guest', 'signin.ready', 'consent.given', 'catalog.discovery'];

async function promptFromRating(s) {
  await s.see('Home', { phase: 'ready' });
  await s.do('OpenAlbum', { id: '1440935467' });
  await s.see('AlbumDetails', { hasLoadedRating: true });
  await s.do('Rate', { rating: 8 });
  await s.see('LoginPrompt', (state) => {
    assert.equal(state.reason, 'rating');
    assert.ok(state.hashedNonce);
  });
}

test('a guest rating signs in from the prompt and sees the play button', async (t) => {
  const s = session(t, ...guestReady);
  await promptFromRating(s);

  await s.do('SignIn');
  await s.see('AlbumDetails', (state) => {
    assert.equal(state.isLoggedIn, true);
    assert.ok(state.playUrl);
  });
});

test('a failed apple sheet shows its failure and can be dismissed', async (t) => {
  const s = session(t, ...guestReady);
  await promptFromRating(s);

  await s.do('SheetFailed', { failure: 'appleFailed' });
  await s.see('LoginPrompt', { failure: 'appleFailed' });
  await s.do('DismissFailure');
  await s.see('LoginPrompt', { failure: undefined });
  await s.do('MaybeLater');
  await s.see('AlbumDetails');
});

test('opening the apple sheet from the prompt is logged', async (t) => {
  const s = session(t, ...guestReady);
  await promptFromRating(s);

  await s.do('AppleSheetOpened');

  assert.equal(await s.eventCount('sign_in_apple_tap'), 1);
});
