// Search is a view model: the query lives in Core, results come after the debounce, an
// opened album goes to the top of the recents, and clearing them asks to confirm (parity 18).
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

async function openSearch(s) {
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));
  await s.do({ action: 'selectTab', payload: { tab: 'search' }, expectation: ({ name }) => assert.equal(name, 'Search') });
}

test('a search finds albums and artists, and an opened album tops the recents', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await openSearch(s);

  await s.do({
    action: 'Query',
    payload: { text: 'daft' },
    expectation: ({ state }) => {
      assert.equal(state.isSearching, false);
      assert.deepEqual(state.albums.map((album) => album.id), ['1440935467', '1']);
      assert.deepEqual(state.artists.map((artist) => artist.name), ['Daft Punk']);
    },
  });
  await s.do({ action: 'OpenAlbum', payload: { id: '1' }, expectation: ({ name }) => assert.equal(name, 'AlbumDetails') });
  await s.do({ action: 'goBack', expectation: ({ name }) => assert.equal(name, 'Search') });
  await s.do({
    action: 'Query',
    payload: { text: '' },
    expectation: ({ state }) => assert.equal(state.recents[0]?.id, '1'),
  });
});

test('clearing the recents asks to confirm first', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await openSearch(s);
  await s.do({ action: 'Query', payload: { text: 'daft' }, expectation: ({ state }) => assert.equal(state.albums.length, 2) });
  await s.do({ action: 'OpenAlbum', payload: { id: '1440935467' }, expectation: ({ name }) => assert.equal(name, 'AlbumDetails') });
  await s.do({ action: 'goBack', expectation: ({ name }) => assert.equal(name, 'Search') });
  await s.do({ action: 'Query', payload: { text: '' }, expectation: ({ state }) => assert.equal(state.recents.length, 1) });

  await s.do({ action: 'ClearRecents', expectation: ({ name }) => assert.equal(name, 'ClearRecents') });
  await s.do({ action: 'Cancel', expectation: ({ name, state }) => {
    assert.equal(name, 'Search');
    assert.equal(state.recents.length, 1);
  } });
  await s.do({ action: 'ClearRecents', expectation: ({ name }) => assert.equal(name, 'ClearRecents') });
  await s.do({ action: 'Confirm', expectation: ({ name, state }) => {
    assert.equal(name, 'Search');
    assert.equal(state.recents.length, 0);
  } });
});

test('an artist found by search opens', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await openSearch(s);
  await s.do({ action: 'Query', payload: { text: 'daft' }, expectation: ({ state }) => assert.equal(state.artists.length, 1) });

  await s.do({
    action: 'OpenArtist',
    payload: { id: '5468295' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'ArtistDetails');
      assert.equal(state.phase, 'ready');
    },
  });
});

test('the scope switches between albums and artists', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await s.precondition('Home');
  await s.do({ action: 'selectTab', payload: { tab: 'search' }, expectation: ({ name, state }) => {
    assert.equal(name, 'Search');
    assert.equal(state.scope, 'albums');
  } });

  await s.do({ action: 'Scope', payload: { scope: 'artists' }, expectation: ({ state }) => assert.equal(state.scope, 'artists') });
  await s.do({ action: 'Scope', payload: { scope: 'albums' }, expectation: ({ state }) => assert.equal(state.scope, 'albums') });
});
