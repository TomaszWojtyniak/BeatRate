// The signed-in account is a view model: profile, favorites, ratings and recently listened
// load on the first visit, a rating changed on an album shows when the user comes back, and the
// sheets (favorites, edit profile, share card) are view models that hand back to it (parity 13).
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

async function openManager(s) {
  await openAccount(s);
  await s.do({ action: 'ManageFavorites', expectation: ({ name }) => assert.equal(name, 'FavoritesManager') });
  await s.do({
    action: 'Query',
    payload: { text: 'daft' },
    expectation: ({ state }) => assert.deepEqual(state.results.map((album) => album.id), ['1440935467', '1']),
  });
  await s.do({ action: 'Add', payload: { id: '1' }, expectation: ({ state }) => assert.deepEqual(ids(state.working), ['1440935467', '1']) });
}

test('a favorite found in the manager is saved to the account', async (t) => {
  const s = session(t, ...signedIn);
  await openManager(s);

  await s.do({
    action: 'Save',
    expectation: ({ name, state }) => {
      assert.equal(name, 'Account');
      assert.deepEqual(ids(state.favorites), ['1440935467', '1']);
    },
  });
});

test('a favorites save that fails puts back what the server has', async (t) => {
  const s = session(t, ...signedIn, 'db.favoritesFail');
  await openManager(s);

  await s.do({
    action: 'Save',
    expectation: ({ name, state }) => {
      assert.equal(name, 'Account');
      assert.deepEqual(ids(state.favorites), ['1440935467']);
    },
  });
});

test('the profile is edited by name and the favorites from over it', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.do({ action: 'EditProfile', expectation: ({ name, state }) => {
    assert.equal(name, 'EditProfile');
    assert.equal(state.firstName, 'Ada');
  } });
  await s.do({ action: 'EditFavorites', expectation: ({ name }) => assert.equal(name, 'FavoritesManager') });
  await s.do({ action: 'Cancel', expectation: ({ name }) => assert.equal(name, 'EditProfile') });
  await s.do({
    action: 'Save',
    payload: { firstName: 'Grace', lastName: 'Hopper' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'Account');
      assert.equal(state.profile.firstName, 'Grace');
    },
  });
});

test('four favorites make a share card with the full name', async (t) => {
  const s = session(t, ...signedIn, 'account.fourFavorites');
  await openAccount(s);

  await s.do({
    action: 'ShareFavorites',
    expectation: ({ name, state }) => {
      assert.equal(name, 'FavoritesShare');
      assert.equal(state.name, 'Ada Lovelace');
      assert.deepEqual(ids(state.albums), ['1440935467', '1', '2', '3']);
    },
  });
  await s.do({ action: 'Close', expectation: ({ name }) => assert.equal(name, 'Account') });
});

test('pull to refresh reloads the account', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);
  const before = await s.eventCount('pull_to_refresh');

  await s.do({ action: 'Refresh', expectation: ({ state }) => {
    assert.equal(state.isRefreshing, false);
    assert.deepEqual(ids(state.favorites), ['1440935467']);
  } });

  assert.equal(await s.eventCount('pull_to_refresh'), before + 1);
});

test('favorites are removed and reordered before they are saved', async (t) => {
  const s = session(t, ...signedIn, 'account.fourFavorites');
  await openAccount(s);
  await s.do({
    action: 'ManageFavorites',
    expectation: ({ name, state }) => {
      assert.equal(name, 'FavoritesManager');
      assert.deepEqual(ids(state.working), ['1440935467', '1', '2', '3']);
    },
  });

  await s.do({ action: 'Remove', payload: { index: 0 }, expectation: ({ state }) => assert.deepEqual(ids(state.working), ['1', '2', '3']) });
  // SwiftUI's offsets: the album at 2 goes before the one at 0.
  await s.do({ action: 'Move', payload: { from: 2, to: 0 }, expectation: ({ state }) => assert.deepEqual(ids(state.working), ['3', '1', '2']) });
  await s.do({
    action: 'Save',
    expectation: ({ name, state }) => {
      assert.equal(name, 'Account');
      assert.deepEqual(ids(state.favorites), ['3', '1', '2']);
    },
  });
});

test('sharing the favorites card is logged', async (t) => {
  const s = session(t, ...signedIn, 'account.fourFavorites');
  await openAccount(s);
  await s.do({ action: 'ShareFavorites', expectation: ({ name }) => assert.equal(name, 'FavoritesShare') });

  await s.do({ action: 'ShareImage' });

  assert.equal(await s.eventCount('favorites_share_image_tap'), 1);
});
