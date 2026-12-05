// The album is a view model: rating saves optimistically, rolls back on failure, finishes
// after the screen closes, and a guest is asked to sign in (parity 8–10).
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

const ALBUM = '1440935467';

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

async function openAlbum(s) {
  await s.precondition('Home', ({ state }) => assert.equal(state.phase, 'ready'));
  await s.do({
    action: 'OpenAlbum',
    payload: { id: ALBUM },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.hasLoadedRating, true);
    },
  });
}

const signedIn = ['device.signedIn', 'consent.given', 'catalog.discovery'];

test('rating an album saves it and shows the new average', async (t) => {
  const s = session(t, ...signedIn);
  await openAlbum(s);

  await s.do({
    action: 'Rate',
    payload: { rating: 10 },
    expectation: ({ state }) => {
      assert.equal(state.savedRating, 10);
      assert.equal(state.album.firebaseAlbumData.avgRating, 9);
    },
  });
});

test('zero removes my rating', async (t) => {
  const s = session(t, ...signedIn);
  await openAlbum(s);
  await s.do({ action: 'Rate', payload: { rating: 6 }, expectation: ({ state }) => assert.equal(state.savedRating, 6) });

  await s.do({
    action: 'Rate',
    payload: { rating: 0 },
    expectation: ({ state }) => {
      assert.equal(state.myRating, 0);
      assert.equal(state.savedRating, 0);
      assert.equal(state.album.firebaseAlbumData.avgRating, 8.5);
    },
  });
});

test('a failed save puts the stars back', async (t) => {
  const s = session(t, ...signedIn, 'db.ratingFails');
  await openAlbum(s);

  await s.do({
    action: 'Rate',
    payload: { rating: 7 },
    expectation: ({ state }) => {
      assert.equal(state.saves, 1);
      assert.equal(state.myRating, 0);
      assert.equal(state.savedRating, 0);
    },
  });
});

test('a rating saved while leaving the album is there when it opens again', async (t) => {
  const s = session(t, ...signedIn, 'db.slowWrites');
  await openAlbum(s);

  await s.do({ action: 'Rate', payload: { rating: 6 }, expectation: ({ state }) => assert.equal(state.myRating, 6) });
  await s.do({ action: 'goBack', expectation: ({ name }) => assert.equal(name, 'Home') });
  // The write takes 800 ms; the screen that started it is gone. Open the album once it landed.
  await new Promise((resolve) => setTimeout(resolve, 1200));
  await s.do({
    action: 'OpenAlbum',
    payload: { id: ALBUM },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.hasLoadedRating, true);
      assert.equal(state.myRating, 6);
    },
  });
});

test('a guest rating is asked to sign in', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await openAlbum(s);

  await s.do({
    action: 'Rate',
    payload: { rating: 8 },
    expectation: ({ name, state }) => {
      assert.equal(name, 'LoginPrompt');
      assert.equal(state.reason, 'rating');
    },
  });
});

test('an album opens its artist and an album from the artist', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await openAlbum(s);

  await s.do({
    action: 'OpenArtist',
    expectation: ({ name, state }) => {
      assert.equal(name, 'ArtistDetails');
      assert.equal(state.phase, 'ready');
      assert.equal(state.artist.name, 'Daft Punk');
      assert.deepEqual(state.sections.map((section) => section.kind), ['latestRelease', 'albums']);
    },
  });
  await s.do({
    action: 'OpenAlbum',
    payload: { id: '1' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.albumId, '1');
    },
  });
  await s.do({ action: 'goBack', expectation: ({ name }) => assert.equal(name, 'ArtistDetails') });
  await s.do({
    action: 'SeeAll',
    payload: { section: 'albums' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'SectionGrid');
      assert.deepEqual(state.title, { artist: { kind: 'albums' } });
      assert.equal(state.source, 'artist_details');
    },
  });
});

test('the tracklist and the play button are logged for the album', async (t) => {
  const s = session(t, ...signedIn);
  await openAlbum(s);
  await s.precondition('AlbumDetails', ({ state }) => {
    assert.equal(state.player, 'appleMusic');
    assert.ok(state.playUrl);
  });

  await s.do({ action: 'ToggleTracklist', payload: { expanded: true } });
  await s.do({ action: 'Play' });

  assert.equal(await s.eventCount('tracklist_toggle'), 1);
  assert.equal(await s.eventCount('open_in_player_tap'), 1);
});
