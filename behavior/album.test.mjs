// The album is a view model: rating saves optimistically, rolls back on failure, finishes
// after the screen closes, and a guest is asked to sign in (parity 8–10).
import assert from 'node:assert/strict';
import test from 'node:test';
import { setTimeout as sleep } from 'node:timers/promises';
import { session } from './sdk.mjs';

const ALBUM = '1440935467';
const signedIn = ['device.signedIn', 'consent.given', 'catalog.discovery'];
const guest = ['device.guest', 'consent.given', 'catalog.discovery'];

async function openAlbum(s) {
  await s.see('Home', { phase: 'ready' });
  await s.do('OpenAlbum', { id: ALBUM });
  await s.see('AlbumDetails', { hasLoadedRating: true });
}

test('rating an album saves it and shows the new average', async (t) => {
  const s = session(t, ...signedIn);
  await openAlbum(s);

  await s.do('Rate', { rating: 10 });
  await s.see('AlbumDetails', (state) => {
    assert.equal(state.savedRating, 10);
    assert.equal(state.album.firebaseAlbumData.avgRating, 9);
  });
});

test('zero removes my rating', async (t) => {
  const s = session(t, ...signedIn);
  await openAlbum(s);
  await s.do('Rate', { rating: 6 });
  await s.see('AlbumDetails', { savedRating: 6 });

  await s.do('Rate', { rating: 0 });
  await s.see('AlbumDetails', (state) => {
    assert.equal(state.myRating, 0);
    assert.equal(state.savedRating, 0);
    assert.equal(state.album.firebaseAlbumData.avgRating, 8.5);
  });
});

test('a failed save puts the stars back', async (t) => {
  const s = session(t, ...signedIn, 'db.ratingFails');
  await openAlbum(s);

  await s.do('Rate', { rating: 7 });
  await s.see('AlbumDetails', { saves: 1, myRating: 0, savedRating: 0 });
});

test('a rating saved while leaving the album is there when it opens again', async (t) => {
  const s = session(t, ...signedIn, 'db.slowWrites');
  await openAlbum(s);

  await s.do('Rate', { rating: 6 });
  await s.see('AlbumDetails', { myRating: 6 });
  await s.do('goBack');
  await s.see('Home');
  // The write takes 800 ms; the screen that started it is gone. Open the album once it landed.
  await sleep(1200);
  await s.do('OpenAlbum', { id: ALBUM });
  await s.see('AlbumDetails', { hasLoadedRating: true, myRating: 6 });
});

test('a guest rating is asked to sign in', async (t) => {
  const s = session(t, ...guest);
  await openAlbum(s);

  await s.do('Rate', { rating: 8 });
  await s.see('LoginPrompt', { reason: 'rating' });
});

test('an album opens its artist and an album from the artist', async (t) => {
  const s = session(t, ...guest);
  await openAlbum(s);

  await s.do('OpenArtist');
  await s.see('ArtistDetails', (state) => {
    assert.equal(state.phase, 'ready');
    assert.equal(state.artist.name, 'Daft Punk');
    assert.deepEqual(state.sections.map((section) => section.kind), ['latestRelease', 'albums']);
  });
  await s.do('OpenAlbum', { id: '1' });
  await s.see('AlbumDetails', { albumId: '1' });
  await s.do('goBack');
  await s.see('ArtistDetails');
  await s.do('SeeAll', { section: 'albums' });
  await s.see('SectionGrid', { title: { artist: { kind: 'albums' } }, source: 'artist_details' });
});

test('the tracklist and the play button are logged for the album', async (t) => {
  const s = session(t, ...signedIn);
  await openAlbum(s);
  await s.see('AlbumDetails', (state) => {
    assert.equal(state.player, 'appleMusic');
    assert.ok(state.playUrl);
  });

  await s.do('ToggleTracklist', { expanded: true });
  await s.do('Play');

  assert.equal(await s.eventCount('tracklist_toggle'), 1);
  assert.equal(await s.eventCount('open_in_player_tap'), 1);
});
