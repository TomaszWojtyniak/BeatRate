// The signed-in account is a view model: profile, favorites, ratings and recently listened
// load on the first visit, a rating changed on an album shows when the user comes back, and the
// sheets (favorites, edit profile, share card) are view models that hand back to it (parity 13).
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

const signedIn = ['device.signedIn', 'consent.given', 'catalog.discovery', 'account.u1'];

const ids = (albums) => albums.map((album) => album.id);

async function openAccount(s) {
  await s.see('Home', { phase: 'ready' });
  await s.do('selectTab', { tab: 'account' });
  await s.see('Account', { phase: 'ready' });
}

test('the account shows the profile and its three sections', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.see('Account', (state) => {
    assert.equal(state.profile.firstName, 'Ada');
    assert.deepEqual(ids(state.favorites), ['1440935467']);
    assert.deepEqual(ids(state.rated), ['1440935467', '1']);
    assert.deepEqual(ids(state.recentlyListened), ['1']);
  });
});

test('a rating changed on an album from the account shows on the way back', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.do('OpenAlbum', { id: '1', section: 'ratings' });
  await s.see('AlbumDetails', { savedRating: 7 });
  await s.do('Rate', { rating: 10 });
  await s.see('AlbumDetails', { savedRating: 10 });
  await s.do('goBack');
  await s.see('Account', (state) => assert.equal(state.rated.find((album) => album.id === '1')?.userRating, 10));
});

test("see all opens the section's grid from the account", async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.do('SeeAll', { section: 'recentlyListened' });
  await s.see('SectionGrid', (state) => {
    assert.equal(state.analyticsName, 'Recently Listened');
    assert.equal(state.source, 'account');
    assert.deepEqual(ids(state.albums), ['1']);
  });
});

async function openManager(s) {
  await openAccount(s);
  await s.do('ManageFavorites');
  await s.see('FavoritesManager');
  await s.do('Query', { text: 'daft' });
  await s.see('FavoritesManager', (state) => assert.deepEqual(ids(state.results), ['1440935467', '1']));
  await s.do('Add', { id: '1' });
  await s.see('FavoritesManager', (state) => assert.deepEqual(ids(state.working), ['1440935467', '1']));
}

test('a favorite found in the manager is saved to the account', async (t) => {
  const s = session(t, ...signedIn);
  await openManager(s);

  await s.do('Save');
  await s.see('Account', (state) => assert.deepEqual(ids(state.favorites), ['1440935467', '1']));
});

test('a favorites save that fails puts back what the server has', async (t) => {
  const s = session(t, ...signedIn, 'db.favoritesFail');
  await openManager(s);

  await s.do('Save');
  await s.see('Account', (state) => assert.deepEqual(ids(state.favorites), ['1440935467']));
});

test('the profile is edited by name and the favorites from over it', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);

  await s.do('EditProfile');
  await s.see('EditProfile', { firstName: 'Ada' });
  await s.do('EditFavorites');
  await s.see('FavoritesManager');
  await s.do('Cancel');
  await s.see('EditProfile');
  await s.do('Save', { firstName: 'Grace', lastName: 'Hopper' });
  await s.see('Account', (state) => assert.equal(state.profile.firstName, 'Grace'));
});

test('four favorites make a share card with the full name', async (t) => {
  const s = session(t, ...signedIn, 'account.fourFavorites');
  await openAccount(s);

  await s.do('ShareFavorites');
  await s.see('FavoritesShare', (state) => {
    assert.equal(state.name, 'Ada Lovelace');
    assert.deepEqual(ids(state.albums), ['1440935467', '1', '2', '3']);
  });
  await s.do('Close');
  await s.see('Account');
});

test('pull to refresh reloads the account', async (t) => {
  const s = session(t, ...signedIn);
  await openAccount(s);
  const before = await s.eventCount('pull_to_refresh');

  await s.do('Refresh');
  await s.see('Account', (state) => {
    assert.equal(state.isRefreshing, false);
    assert.deepEqual(ids(state.favorites), ['1440935467']);
  });

  assert.equal(await s.eventCount('pull_to_refresh'), before + 1);
});

test('favorites are removed and reordered before they are saved', async (t) => {
  const s = session(t, ...signedIn, 'account.fourFavorites');
  await openAccount(s);
  await s.do('ManageFavorites');
  await s.see('FavoritesManager', (state) => assert.deepEqual(ids(state.working), ['1440935467', '1', '2', '3']));

  await s.do('Remove', { index: 0 });
  await s.see('FavoritesManager', (state) => assert.deepEqual(ids(state.working), ['1', '2', '3']));
  // SwiftUI's offsets: the album at 2 goes before the one at 0.
  await s.do('Move', { from: 2, to: 0 });
  await s.see('FavoritesManager', (state) => assert.deepEqual(ids(state.working), ['3', '1', '2']));
  await s.do('Save');
  await s.see('Account', (state) => assert.deepEqual(ids(state.favorites), ['3', '1', '2']));
});

test('sharing the favorites card is logged', async (t) => {
  const s = session(t, ...signedIn, 'account.fourFavorites');
  await openAccount(s);
  await s.do('ShareFavorites');
  await s.see('FavoritesShare');

  await s.do('ShareImage');

  assert.equal(await s.eventCount('favorites_share_image_tap'), 1);
});
