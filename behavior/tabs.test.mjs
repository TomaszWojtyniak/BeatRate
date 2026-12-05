// Tab and stack journeys: Core holds the tabs and every tab's screens, so the CLI walks them
// without a view. Legacy screens are leaves that lend the pushes Core can make from an id.
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

const named = (expected) => ({ name }) => assert.equal(name, expected);

test('a guest walks the tabs and is asked to sign in on the first visit to account only', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));

  await s.do({ action: 'selectTab', payload: { tab: 'search' }, expectation: named('Search') });
  await s.do({
    action: 'selectTab',
    payload: { tab: 'account' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'LoginPrompt');
      assert.equal(state.reason, 'account');
    },
  });
  await s.do({ action: 'dismiss', expectation: named('AccountGuest') });
  await s.do({ action: 'selectTab', payload: { tab: 'home' }, expectation: named('Home') });
  await s.do({ action: 'selectTab', payload: { tab: 'account' }, expectation: named('AccountGuest') });
});

test('an album opens its artist, goes back, and a second tap on the tab returns to its first screen', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));

  await s.do({
    action: 'OpenAlbum',
    payload: { id: '1440935467' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.albumId, '1440935467');
    },
  });
  await s.do({ action: 'OpenArtist', expectation: named('ArtistDetails') });
  await s.do({ action: 'goBack', expectation: named('AlbumDetails') });
  await s.do({ action: 'OpenArtist', expectation: named('ArtistDetails') });
  await s.do({ action: 'selectTab', payload: { tab: 'home' }, expectation: named('Home') });
});

test('each tab keeps its own stack', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));

  await s.do({ action: 'OpenAlbum', payload: { id: '1440935467' }, expectation: named('AlbumDetails') });
  await s.do({ action: 'selectTab', payload: { tab: 'search' }, expectation: named('Search') });
  await s.do({ action: 'Query', payload: { text: 'daft' }, expectation: ({ state }) => assert.equal(state.albums.length, 2) });
  await s.do({ action: 'OpenAlbum', payload: { id: '1' }, expectation: ({ state }) => assert.equal(state.albumId, '1') });
  await s.do({
    action: 'selectTab',
    payload: { tab: 'home' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.albumId, '1440935467');
    },
  });
});

test('without Apple Music, home and search explain it while account works', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery', 'music.refused');
  await s.precondition('MusicExplainer');

  await s.do({ action: 'Continue', expectation: named('MusicAccessUnavailable') });
  await s.do({ action: 'selectTab', payload: { tab: 'search' }, expectation: named('MusicAccessUnavailable') });
  await s.do({ action: 'selectTab', payload: { tab: 'account' }, expectation: named('LoginPrompt') });
});

test('an unknown tab is refused with the list of tabs', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));

  await assert.rejects(s.do({ action: 'selectTab', payload: { tab: 'library' } }), /tabs: home, search, account/);
});
