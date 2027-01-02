// The first launch: the user rates albums they listened to before they have an account.
import assert from 'node:assert/strict';
import test from 'node:test';
import { session } from './sdk.mjs';

const RECENT = '1';
const KNOWN = '1440935467';
const fresh = ['device.guest', 'signin.ready', 'catalog.discovery', 'onboarding.albums', 'music.undecided'];

async function chooseAppleMusic(s) {
  await s.see('Onboarding', { step: 'welcome' });
  await s.do('Start');
  await s.see('Onboarding', { step: 'player' });
  await s.do('ChoosePlayer', { player: 'appleMusic' });
  await s.see('Onboarding', { step: 'access' });
  await s.do('Connect');
}

async function rateBoth(s) {
  await s.see('Onboarding', (state) => {
    assert.deepEqual(state.recent.map((a) => a.id), [RECENT]);
    assert.deepEqual(state.known.map((a) => a.id), [KNOWN]);
  });
  await s.do('ToggleAlbum', { id: RECENT });
  await s.do('ToggleAlbum', { id: KNOWN });
  await s.do('RateAlbums');
  await s.see('Onboarding', { step: 'rate', rateIndex: 0 });
  await s.do('Rate', { rating: 7 });
  await s.do('Next');
  await s.see('Onboarding', { rateIndex: 1 });
  await s.do('Rate', { rating: 9.5 });
  await s.do('Next');
  await s.see('LoginPrompt', { reason: 'onboarding' });
}

const ratings = (albums) => albums.map((a) => [a.id, a.userRating]);

test('a new user rates two albums, signs in, and the account has the ratings', async (t) => {
  const s = session(t, ...fresh);
  await chooseAppleMusic(s);
  await rateBoth(s);

  await s.see('LoginPrompt', (state) => assert.ok(state.hashedNonce));
  await s.do('SignIn');
  await s.see('AnalyticsConsent');
  await s.do('AllowAnalytics');
  await s.see('Home', (state) => {
    assert.equal(state.sections[0].albums[0].userRating, 9.5);
  });
  await s.do('selectTab', { tab: 'account' });
  await s.see('Account', (state) => {
    assert.deepEqual(new Map(ratings(state.rated)), new Map([[RECENT, 7], [KNOWN, 9.5]]));
  });
  await s.do('selectTab', { tab: 'home' });
  // From the account, not the device: the album page reads it from the database.
  await s.do('OpenAlbum', { id: KNOWN });
  await s.see('AlbumDetails', { savedRating: 9.5, isLoggedIn: true, player: 'appleMusic' });
});

test('a new user who puts the account off still sees their ratings on the feed', async (t) => {
  const s = session(t, ...fresh);
  await chooseAppleMusic(s);
  await rateBoth(s);

  await s.do('MaybeLater');
  await s.see('AnalyticsConsent');
  await s.do('DenyAnalytics');
  await s.see('Home', (state) => {
    assert.equal(state.sections[0].albums[0].userRating, 9.5);
    assert.deepEqual(state.unrated, []);
  });
});

test('skipping the albums leads home, with the albums waiting to be rated', async (t) => {
  const s = session(t, ...fresh);
  await chooseAppleMusic(s);
  await s.see('Onboarding', { step: 'albums', isLoadingHistory: false });

  await s.do('SkipAlbums');
  await s.see('AnalyticsConsent');
  await s.do('DenyAnalytics');
  await s.see('Home', (state) => {
    assert.deepEqual(state.unrated.map((a) => a.id), [RECENT]);
  });
});

test('someone with an account signs in from the welcome screen and skips the rest', async (t) => {
  const s = session(t, 'device.guest', 'signin.ready', 'catalog.discovery', 'account.u1');
  await s.see('Onboarding', { step: 'welcome' });

  await s.do('HaveAccount');
  await s.see('LoginPrompt', (state) => {
    assert.equal(state.reason, 'returning');
    assert.ok(state.hashedNonce);
  });
  await s.do('SignIn');
  await s.see('AnalyticsConsent');
  await s.do('DenyAnalytics');
  await s.see('Home');
});

test('refused music access explains itself and still lets the user in', async (t) => {
  const s = session(t, ...fresh, 'music.refused');
  await chooseAppleMusic(s);

  await s.see('Onboarding', { step: 'access', failure: { musicAccess: { offersSettings: true } } });
  await s.do('ContinueWithoutMusic');
  await s.see('AnalyticsConsent');
  await s.do('DenyAnalytics');
  await s.see('MusicAccessUnavailable');
});

// The CLI has no window for Spotify's sign-in, so connecting always fails here.
test('spotify that does not connect leaves the known albums to rate', async (t) => {
  const s = session(t, ...fresh);
  await s.see('Onboarding', { step: 'welcome' });
  await s.do('Start');
  await s.do('ChoosePlayer', { player: 'spotify' });
  await s.do('Connect');
  await s.see('Onboarding', { failure: { spotify: {} } });

  await s.do('ContinueWithoutHistory');
  await s.see('Onboarding', (state) => {
    assert.equal(state.step, 'albums');
    assert.deepEqual(state.recent, []);
    assert.deepEqual(state.known.map((a) => a.id), [KNOWN]);
  });
});
