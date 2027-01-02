// The demo: one set of ratings, shown in the hero's rating card, the shelf and the library.
// Nothing is stored or sent. The texts live in the page, in data attributes.
const sleeves = {
  "tide-arithmetic": "#0c4252", "tiger-folded": "#7d2c08", "slow-satellites": "#3c2179",
  "glasshouse-weather": "#0f4a2e", "two-suns-at-noon": "#85113b", "block-c-lights-on": "#2c4160",
};
const $ = (selector) => document.querySelector(selector);
const $$ = (selector) => [...document.querySelectorAll(selector)];
const slider = $("#rating");
const texts = slider.dataset;
const score = (value) => value.toLocaleString(document.documentElement.lang, { minimumFractionDigits: 1, maximumFractionDigits: 1 });
const albums = Object.fromEntries($$(".picker button").map(({ dataset, title }) =>
  [dataset.album, { title, artist: dataset.artist, average: +dataset.average, rating: +dataset.rating }]));
let current = "tide-arithmetic";
let savedTimer;

function verdict({ rating, average }) {
  if (!rating) return texts.slide;
  const gap = Math.round((rating - average) * 10) / 10;
  if (!gap) return texts.same;
  return (gap > 0 ? texts.above : texts.below).replace("%", score(Math.abs(gap)));
}

// What is under the finger: the number, the slider's fill and the comparison.
function showRating(rating) {
  const mine = $(".mine");
  slider.value = rating;
  // The thumb stops inside the track, so its centre is not at the plain percentage.
  slider.style.setProperty("--at", `calc(19px + (100% - 38px) * ${rating / 10})`);
  mine.textContent = score(rating);
  mine.classList.toggle("none", !rating);
  slider.setAttribute("aria-valuetext", rating ? texts.outOf.replace("%", score(rating)) : texts.none);
  $(".verdict").textContent = verdict({ ...albums[current], rating });
}

function showAlbum(id) {
  current = id;
  const album = albums[id];
  clearTimeout(savedTimer);
  $(".hero").style.setProperty("--sleeve", sleeves[id]);
  $("meta[name=theme-color]").content = sleeves[id];
  $$(".sleeve img").forEach((img) => img.classList.toggle("on", img.dataset.album === id));
  $$(".picker button").forEach((button) => button.setAttribute("aria-pressed", button.dataset.album === id));
  $(".rating .title").textContent = album.title;
  $(".rating .artist").textContent = album.artist;
  $(".theirs").textContent = score(album.average);
  showRating(album.rating);
}

function showLibrary() {
  const rated = Object.values(albums).filter((album) => album.rating);
  const average = rated.reduce((sum, album) => sum + album.rating, 0) / (rated.length || 1);
  $("#count").textContent = rated.length;
  $("#average").textContent = rated.length ? score(average) : "–";
  $$(".shelf li").forEach((li) => { li.hidden = albums[li.dataset.album].rating > 0; });
  $("#all-rated").hidden = rated.length < Object.keys(albums).length;
  const rows = $$(".rows li").sort((a, b) => albums[b.dataset.album].rating - albums[a.dataset.album].rating);
  rows.forEach((li) => {
    const { rating } = albums[li.dataset.album];
    li.hidden = !rating;
    li.querySelector(".number").textContent = score(rating);
  });
  $(".rows").append(...rows);
}

// Once, on arrival: the slider goes up to its rating, to show that it moves.
let intro;
function playIntro() {
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const end = albums[current].rating;
  let value = 5;
  showRating(value);
  intro = setInterval(() => {
    value += 0.5;
    showRating(value);
    if (value >= end) clearInterval(intro);
  }, 110);
}

slider.addEventListener("input", () => {
  clearInterval(intro);
  clearTimeout(savedTimer);
  showRating(+slider.value);
});
slider.addEventListener("change", () => {
  albums[current].rating = +slider.value;
  showLibrary();
  $(".verdict").textContent = albums[current].rating ? texts.saved : texts.removed;
  savedTimer = setTimeout(() => showRating(albums[current].rating), 1400);
});
$$("button[data-album]").forEach((button) => button.addEventListener("click", () => {
  clearInterval(intro);
  showAlbum(button.dataset.album);
  if (button.closest(".picker")) return;
  $(".rating").scrollIntoView({ block: "center" });
  slider.focus({ preventScroll: true });
}));

showAlbum(current);
showLibrary();
playIntro();

// Anonymous ping: ntfy.sh emails the owner that someone clicked. Nothing about the visitor is sent.
const android = $("#android");
android.addEventListener("click", async () => {
  android.disabled = true;
  try {
    const response = await fetch("https://ntfy.sh/beatrate-android-6faf7e74908a", {
      method: "POST",
      headers: { Title: "BeatRate: Android interest", Email: "wojtyniaktomek@gmail.com" },
      body: `Someone clicked "Want it on Android?" on beatrateapp.com (${document.documentElement.lang.toUpperCase()})`,
    });
    if (!response.ok) throw new Error(response.status);
    android.textContent = android.dataset.thanks;
  } catch {
    android.textContent = android.dataset.failed;
    android.disabled = false;
  }
});
