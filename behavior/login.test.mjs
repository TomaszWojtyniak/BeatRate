// The sign-in prompt is a view model. The Apple sheet needs a screen, so `SignIn` uses the
// test credential the CLI's fake auth accepts (phase 5, decision 1).
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

const guestReady = ['device.guest', 'signin.ready', 'consent.given', 'catalog.discovery'];

async function promptFromRating(s) {
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));
  await s.do({
    action: 'OpenAlbum',
    payload: { id: '1440935467' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.hasLoadedRating, true);
    },
  });
  await s.do({
    action: 'Rate',
    payload: { rating: 8 },
    expectation: ({ name, state }) => {
      assert.equal(name, 'LoginPrompt');
      assert.equal(state.reason, 'rating');
      assert.ok(state.hashedNonce);
    },
  });
}

test('a guest rating signs in from the prompt and sees the play button', async (t) => {
  const s = session(t, ...guestReady);
  await promptFromRating(s);

  await s.do({
    action: 'SignIn',
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.isLoggedIn, true);
      assert.ok(state.playUrl);
    },
  });
});

test('a failed apple sheet shows its failure and can be dismissed', async (t) => {
  const s = session(t, ...guestReady);
  await promptFromRating(s);

  await s.do({ action: 'SheetFailed', payload: { failure: 'appleFailed' }, expectation: ({ state }) => assert.equal(state.failure, 'appleFailed') });
  await s.do({ action: 'DismissFailure', expectation: ({ state }) => assert.equal(state.failure, undefined) });
  await s.do({ action: 'MaybeLater', expectation: ({ name }) => assert.equal(name, 'AlbumDetails') });
});

test('opening the apple sheet from the prompt is logged', async (t) => {
  const s = session(t, ...guestReady);
  await promptFromRating(s);

  await s.do({ action: 'AppleSheetOpened' });

  assert.equal(await s.eventCount('sign_in_apple_tap'), 1);
});
