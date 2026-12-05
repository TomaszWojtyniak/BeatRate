// The player picker is a view model: a player is saved only once it connects (parity 20).
import test from 'node:test';
import { session } from './sdk.mjs';

test('a signed-in user without a player picks one and goes on to the tabs', async (t) => {
  const s = session(t, 'device.signedIn', 'player.none', 'consent.given', 'catalog.discovery');
  await s.see('PlayerPicker', { mode: 'onboarding', current: undefined });

  await s.do('Choose', { player: 'appleMusic' });
  await s.see('Home');
});

test('a refused apple music keeps the user on the picker and offers settings', async (t) => {
  const s = session(t, 'device.signedIn', 'player.none', 'consent.given', 'catalog.discovery', 'music.refused');
  await s.see('MusicExplainer');
  await s.do('Continue');
  await s.see('PlayerPicker');

  await s.do('Choose', { player: 'appleMusic' });
  await s.see('PlayerPicker', { failure: { accessDenied: { player: 'appleMusic' } }, offersSettings: true });
});
