// Manual check against the Debug app in the simulator (not part of ./test):
//   node behavior/live/navigation-race.mjs <albumId> [runs]
// Drives open → back → switch tab → back at machine speed over localhost:7777. SwiftUI writes
// back the stack it displays when a transition ends; if StackView took that stale write as a
// user pop, a fresh push would vanish and the journey would find itself on the wrong screen.
// Adapted from ReflexArchitecture_iOS @ befa64a. Start on Home with consent answered.
import net from 'node:net';
import { createInterface } from 'node:readline';

const albumId = process.argv[2];
const runs = Number(process.argv[3] ?? 120);
if (!albumId) throw new Error('usage: node behavior/live/navigation-race.mjs <albumId> [runs]');

const socket = net.connect(7777, '127.0.0.1');
await new Promise((resolve, reject) => socket.once('connect', resolve).once('error', reject));
const waiting = [];
createInterface({ input: socket }).on('line', (line) => waiting.shift()?.(JSON.parse(line)));
const send = (body) =>
  new Promise((resolve) => {
    waiting.push(resolve);
    socket.write(JSON.stringify(body) + '\n');
  });

if ((await send({ cmd: 'ls' })).name !== 'Home') throw new Error('start on Home');

const steps = [
  [{ cmd: 'do', action: 'OpenAlbum', payload: { id: albumId } }, 'AlbumDetails'],
  [{ cmd: 'do', action: 'goBack' }, 'Home'],
  [{ cmd: 'do', action: 'OpenAlbum', payload: { id: albumId } }, 'AlbumDetails'],
  [{ cmd: 'do', action: 'selectTab', payload: { tab: 'search' } }, 'Search'],
  [{ cmd: 'do', action: 'selectTab', payload: { tab: 'home' } }, 'AlbumDetails'],
  [{ cmd: 'do', action: 'selectTab', payload: { tab: 'home' } }, 'Home'],
];
let lost = 0;
for (let run = 0; run < runs; run++) {
  for (const [step, expected] of steps) {
    const answer = await send(step);
    const { name } = await send({ cmd: 'ls' });
    if (answer.error || name !== expected) {
      lost++;
      await send({ cmd: 'do', action: 'selectTab', payload: { tab: 'home' } });
      await send({ cmd: 'do', action: 'selectTab', payload: { tab: 'home' } });
      break;
    }
  }
}
socket.end();
console.log(`${lost}/${runs} journeys lost a screen`);
process.exitCode = lost ? 1 : 0;
