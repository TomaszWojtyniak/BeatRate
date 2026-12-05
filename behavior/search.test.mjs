// Search is a view model: the query lives in Core, results come after the debounce, an
// opened album goes to the top of the recents, and clearing them asks to confirm (parity 18).
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

const guest = ['device.guest', 'consent.given', 'catalog.discovery'];

async function openSearch(s) {
  await s.see('Home', { phase: 'ready' });
  await s.do('selectTab', { tab: 'search' });
  await s.see('Search');
}

test('a search finds albums and artists, and an opened album tops the recents', async (t) => {
  const s = session(t, ...guest);
  await openSearch(s);

  await s.do('Query', { text: 'daft' });
  await s.see('Search', (state) => {
    assert.equal(state.isSearching, false);
    assert.deepEqual(state.albums.map((album) => album.id), ['1440935467', '1']);
    assert.deepEqual(state.artists.map((artist) => artist.name), ['Daft Punk']);
  });
  await s.do('OpenAlbum', { id: '1' });
  await s.see('AlbumDetails');
  await s.do('goBack');
  await s.see('Search');
  await s.do('Query', { text: '' });
  await s.see('Search', (state) => assert.equal(state.recents[0]?.id, '1'));
});

test('clearing the recents asks to confirm first', async (t) => {
  const s = session(t, ...guest);
  await openSearch(s);
  await s.do('Query', { text: 'daft' });
  await s.see('Search', (state) => assert.equal(state.albums.length, 2));
  await s.do('OpenAlbum', { id: '1440935467' });
  await s.see('AlbumDetails');
  await s.do('goBack');
  await s.see('Search');
  await s.do('Query', { text: '' });
  await s.see('Search', (state) => assert.equal(state.recents.length, 1));

  await s.do('ClearRecents');
  await s.see('ClearRecents');
  await s.do('Cancel');
  await s.see('Search', (state) => assert.equal(state.recents.length, 1));
  await s.do('ClearRecents');
  await s.see('ClearRecents');
  await s.do('Confirm');
  await s.see('Search', { recents: [] });
});

test('an artist found by search opens', async (t) => {
  const s = session(t, ...guest);
  await openSearch(s);
  await s.do('Query', { text: 'daft' });
  await s.see('Search', (state) => assert.equal(state.artists.length, 1));

  await s.do('OpenArtist', { id: '5468295' });
  await s.see('ArtistDetails', { phase: 'ready' });
});

test('the scope switches between albums and artists', async (t) => {
  const s = session(t, ...guest);
  await s.see('Home');
  await s.do('selectTab', { tab: 'search' });
  await s.see('Search', { scope: 'albums' });

  await s.do('Scope', { scope: 'artists' });
  await s.see('Search', { scope: 'artists' });
  await s.do('Scope', { scope: 'albums' });
  await s.see('Search', { scope: 'albums' });
});
