// The feed is a view model: it loads when the tabs come into view and opens what it shows.
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

const phase = (expected) => ({ name, state }) => {
  assert.equal(name, 'Home');
  assert.equal(state.phase, expected);
};

test('a signed-in user sees the feed and opens an album from it', async (t) => {
  const s = session(t, 'device.signedIn', 'consent.given', 'catalog.discovery');
  await s.precondition('Home', ({ state }) => {
    assert.equal(state.phase, 'ready');
    assert.equal(state.sections[0].name, 'New Releases');
  });

  await s.do({
    action: 'OpenAlbum',
    payload: { id: '1440935467' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.albumId, '1440935467');
    },
  });
});

test('an empty backend shows the empty state, not a failure', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery', 'db.noSections');
  await s.precondition('Home', phase('empty'));
});

test('a backend that fails shows the failure and retry tries again', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery', 'db.sectionsFail');
  await s.precondition('Home', phase('failed'));

  await s.do({ action: 'Retry', expectation: phase('failed') });
});

test("see all opens the section's grid and an album from it", async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await s.precondition('Home', phase('ready'));

  await s.do({
    action: 'SeeAll',
    payload: { section: 'New Releases' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'SectionGrid');
      assert.equal(state.analyticsName, 'New Releases');
      assert.equal(state.source, 'home');
    },
  });
  await s.do({
    action: 'OpenAlbum',
    payload: { id: '1440935467' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'AlbumDetails');
      assert.equal(state.albumId, '1440935467');
    },
  });
});

test('pull to refresh reloads the feed', async (t) => {
  const s = session(t, 'device.guest', 'consent.given', 'catalog.discovery');
  await s.precondition('Home', phase('ready'));
  const before = await s.eventCount('pull_to_refresh');

  await s.do({ action: 'Refresh', expectation: ({ state }) => {
    assert.equal(state.phase, 'ready');
    assert.equal(state.isRefreshing, false);
  } });

  assert.equal(await s.eventCount('pull_to_refresh'), before + 1);
});
