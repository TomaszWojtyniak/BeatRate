// Tab and stack journeys: Core holds the tabs and every tab's screens, so the CLI walks them
// without a view. Legacy screens are leaves that lend the pushes Core can make from an id.
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

const guest = ['device.guest', 'consent.given', 'catalog.discovery'];

test('a guest walks the tabs and is asked to sign in on the first visit to account only', async (t) => {
  const s = session(t, ...guest);
  await s.see('Home', { phase: 'ready' });

  await s.do('selectTab', { tab: 'search' });
  await s.see('Search');
  await s.do('selectTab', { tab: 'account' });
  await s.see('LoginPrompt', { reason: 'account' });
  await s.do('dismiss');
  await s.see('AccountGuest');
  await s.do('selectTab', { tab: 'home' });
  await s.see('Home');
  await s.do('selectTab', { tab: 'account' });
  await s.see('AccountGuest');
});

test('an album opens its artist, goes back, and a second tap on the tab returns to its first screen', async (t) => {
  const s = session(t, ...guest);
  await s.see('Home', { phase: 'ready' });

  await s.do('OpenAlbum', { id: '1440935467' });
  await s.see('AlbumDetails', { albumId: '1440935467' });
  await s.do('OpenArtist');
  await s.see('ArtistDetails');
  await s.do('goBack');
  await s.see('AlbumDetails');
  await s.do('OpenArtist');
  await s.see('ArtistDetails');
  await s.do('selectTab', { tab: 'home' });
  await s.see('Home');
});

test('each tab keeps its own stack', async (t) => {
  const s = session(t, ...guest);
  await s.see('Home', { phase: 'ready' });

  await s.do('OpenAlbum', { id: '1440935467' });
  await s.see('AlbumDetails');
  await s.do('selectTab', { tab: 'search' });
  await s.see('Search');
  await s.do('Query', { text: 'daft' });
  await s.see('Search', (state) => assert.equal(state.albums.length, 2));
  await s.do('OpenAlbum', { id: '1' });
  await s.see('AlbumDetails', { albumId: '1' });
  await s.do('selectTab', { tab: 'home' });
  await s.see('AlbumDetails', { albumId: '1440935467' });
});

test('without Apple Music, home and search explain it while account works', async (t) => {
  const s = session(t, ...guest, 'music.refused');
  await s.see('MusicExplainer');

  await s.do('Continue');
  await s.see('MusicAccessUnavailable');
  await s.do('selectTab', { tab: 'search' });
  await s.see('MusicAccessUnavailable');
  await s.do('selectTab', { tab: 'account' });
  await s.see('LoginPrompt');
});

test('an unknown tab is refused with the list of tabs', async (t) => {
  const s = session(t, ...guest);
  await s.see('Home', { phase: 'ready' });

  await assert.rejects(s.do('selectTab', { tab: 'library' }), /tabs: home, search, account/);
});
