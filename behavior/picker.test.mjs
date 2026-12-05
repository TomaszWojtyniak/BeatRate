// The player picker is a view model: a player is saved only once it connects (parity 20).
import assert from 'node:assert/strict';
import test from 'node:test';
import { createBehaviorSession, fixture } from './sdk.mjs';

function session(t, ...names) {
  const s = createBehaviorSession({ fixtures: names.map(fixture) });
  t.after(() => s.close());
  return s;
}

test('a signed-in user without a player picks one and goes on to the tabs', async (t) => {
  const s = session(t, 'device.signedIn', 'player.none', 'consent.given', 'catalog.discovery');
  await s.precondition('PlayerPicker', ({ state }) => {
    assert.equal(state.mode, 'onboarding');
    assert.equal(state.current, undefined);
  });

  await s.do({ action: 'Choose', payload: { player: 'appleMusic' }, expectation: ({ name }) => assert.equal(name, 'Home') });
});

test('a refused apple music keeps the user on the picker and offers settings', async (t) => {
  const s = session(t, 'device.signedIn', 'player.none', 'consent.given', 'catalog.discovery', 'music.refused');
  await s.precondition('MusicExplainer');
  await s.do({ action: 'Continue', expectation: ({ name }) => assert.equal(name, 'PlayerPicker') });

  await s.do({
    action: 'Choose',
    payload: { player: 'appleMusic' },
    expectation: ({ name, state }) => {
      assert.equal(name, 'PlayerPicker');
      assert.deepEqual(state.failure, { accessDenied: { player: 'appleMusic' } });
      assert.equal(state.offersSettings, true);
    },
  });
});
