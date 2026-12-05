// The feed is a view model: it loads when the tabs come into view and opens what it shows.
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

const guest = ['device.guest', 'consent.given', 'catalog.discovery'];

test('a signed-in user sees the feed and opens an album from it', async (t) => {
  const s = session(t, 'device.signedIn', 'consent.given', 'catalog.discovery');
  await s.see('Home', (state) => {
    assert.equal(state.phase, 'ready');
    assert.equal(state.sections[0].name, 'New Releases');
  });

  await s.do('OpenAlbum', { id: '1440935467' });
  await s.see('AlbumDetails', { albumId: '1440935467' });
});

test('an empty backend shows the empty state, not a failure', async (t) => {
  const s = session(t, ...guest, 'db.noSections');
  await s.see('Home', { phase: 'empty' });
});

test('a backend that fails shows the failure and retry tries again', async (t) => {
  const s = session(t, ...guest, 'db.sectionsFail');
  await s.see('Home', { phase: 'failed' });

  await s.do('Retry');
  await s.see('Home', { phase: 'failed' });
});

test("see all opens the section's grid and an album from it", async (t) => {
  const s = session(t, ...guest);
  await s.see('Home', { phase: 'ready' });

  await s.do('SeeAll', { section: 'New Releases' });
  await s.see('SectionGrid', { analyticsName: 'New Releases', source: 'home' });
  await s.do('OpenAlbum', { id: '1440935467' });
  await s.see('AlbumDetails', { albumId: '1440935467' });
});

test('pull to refresh reloads the feed', async (t) => {
  const s = session(t, ...guest);
  await s.see('Home', { phase: 'ready' });
  const before = await s.eventCount('pull_to_refresh');

  await s.do('Refresh');
  await s.see('Home', { phase: 'ready', isRefreshing: false });

  assert.equal(await s.eventCount('pull_to_refresh'), before + 1);
});
