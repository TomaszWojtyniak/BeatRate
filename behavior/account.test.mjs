// The signed-in account is a view model: profile, favorites, ratings and recently listened
// load on the first visit, and a rating changed on an album shows when the user comes back.
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

const signedIn = ['device.signedIn', 'consent.given', 'catalog.discovery', 'account.u1'];

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

async function openAccount(s) {
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));
  await s.do({
    action: 'selectTab',
    payload: { tab: 'account' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'Account');
      assert.equal(state.phase, 'ready');
    },
  });
}

const ids = (albums) => albums.map((album) => album.id);

test('the account shows the profile and its three sections', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.precondition('Account', ({ state }) => {
    assert.equal(state.profile.firstName, 'Ada');
    assert.deepEqual(ids(state.favorites), ['1440935467']);
    assert.deepEqual(ids(state.rated), ['1440935467', '1']);
    assert.deepEqual(ids(state.recentlyListened), ['1']);
  });
});

test('a rating changed on an album from the account shows on the way back', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.do({
    action: 'OpenAlbum',
    payload: { id: '1', section: 'ratings' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.savedRating, 7);
    },
  });
  await s.do({ action: 'Rate', payload: { rating: 10 }, expectation: ({ state }) => assert.equal(state.savedRating, 10) });
  await s.do({
    action: 'goBack',
    expectation: ({ name, state }) => {
      assert.equal(name, 'Account');
      assert.equal(state.rated.find((album) => album.id === '1')?.userRating, 10);
    },
  });
});

test("see all opens the section's grid from the account", async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.do({
    action: 'SeeAll',
    payload: { section: 'recentlyListened' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'SectionGrid');
      assert.equal(state.analyticsName, 'Recently Listened');
      assert.equal(state.source, 'account');
      assert.deepEqual(ids(state.albums), ['1']);
    },
  });
});
