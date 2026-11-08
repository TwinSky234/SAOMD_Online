import graphics from "./original-skin.json" with { type: "json" };

// Original English notice artwork from the archived assets-defrag-gl.gree.net
// web/images paths. Inline it so the in-game page does not depend on the old CDN.
const assets = Object.entries(graphics).map(([name, png]) =>
  `--${name}:url("data:image/png;base64,${png}");`
).join("\n");

export const noticeTheme = `
:root {
  ${assets}
  --page: #d6d6d6;
  --ink: #434343;
  --width: min(100vw, 560px);
  --text-size: clamp(14px, calc(var(--width) * .04), 21px);
}
*, *::before, *::after { box-sizing: border-box; }
body {
  margin: 0;
  background: var(--page);
  color: var(--ink);
  font: var(--text-size)/1.4 "Hiragino Kaku Gothic ProN", Meiryo, Arial, sans-serif;
}
a { color: inherit; text-decoration: none; }
a:focus-visible, summary:focus-visible { outline: 2px solid #167c88; outline-offset: 3px; }
.notice-page { max-width: 560px; margin: 0 auto; overflow-wrap: anywhere; }
.notice-list { padding: 0 1px 24px; }
.notice-tabs {
  position: sticky;
  top: 0;
  z-index: 2;
  display: flex;
  align-items: flex-start;
  min-height: 62px;
  background: var(--tab_bg) repeat-x top;
}
.notice-tabs a {
  flex: 1 1 0;
  display: grid;
  place-items: center;
  min-height: 43px;
  padding: 7px 4px;
  text-align: center;
  font-size: clamp(13px, calc(var(--width) * .043), 19px);
  line-height: 1.15;
  border: 8px solid transparent;
  border-width: 12px 24px 11px 6px;
  border-image: var(--button_tab) 23 29 21 6 fill stretch;
}
.notice-tabs a[aria-current="page"] {
  color: white;
  min-height: 58px;
  padding: 7px 4px 12px;
  border-width: 12px 20px 19px 44px;
  border-image: var(--button_tab_tetrameric_orange) 27 26 31 110 fill stretch;
}
.notice-entry {
  display: block;
  margin: 0 0 calc(var(--width) * .095);
  padding-bottom: calc(var(--width) * .04);
  background: var(--bgHeadlineBottom) no-repeat bottom / 100% auto;
}
.notice-date {
  display: flex;
  align-items: center;
  gap: .4em;
  min-height: calc(var(--width) * .07);
  padding-left: 3.5%;
  background: var(--bgHeadlineTop) no-repeat center top / 100% 100%;
  color: #54452a;
  font-size: clamp(12px, calc(var(--width) * .03), 17px);
}
.notice-badge {
  flex: 0 0 18.6%;
  aspect-ratio: 133 / 50;
  background: var(--category_00) no-repeat center / 100% auto;
}
.notice-badge.maintenance { background-image: var(--category_01); }
.notice-badge.update { background-image: var(--category_02); }
.notice-entry-body {
  padding: 0 4% 7px;
  background: var(--bgHeadlineMiddle) repeat-y center / 100% auto;
}
.notice-entry h2 {
  margin: 0;
  padding: .45em 1.35em .15em .3em;
  background: var(--arrow) no-repeat right .65em / auto .8em;
  font-size: inherit;
  text-align: center;
}
.notice-entry p { margin: .15em 0 0; text-align: center; }
.notice-entry .period {
  padding-top: .6em;
  background: var(--hr) no-repeat center top / 90% auto;
  font-size: .94em;
}
.notice-detail { padding: 0 0 70px; }
.notice-detail > h1 {
  display: grid;
  place-items: center;
  min-height: calc(var(--width) * .111);
  margin: 0;
  padding: .4em 6% .5em;
  background: var(--bgDetailTop) no-repeat center / 100% 100%;
  color: #fff;
  text-align: center;
  font-size: 1.025em;
  line-height: 1.15;
  text-shadow: 1px 1px #000;
}
.notice-detail-body {
  padding: .45em 5% .9em;
  background: var(--bgDetailMiddle) repeat-y center / 100% auto;
}
.notice-detail::after {
  content: "";
  display: block;
  height: calc(var(--width) * .041);
  background: var(--bgDetailBottom) no-repeat center top / 100% auto;
}
.notice-detail h2, .archive-heading {
  margin: .65em 0 .3em;
  padding: 0 0 .7em;
  background: var(--h1Hr) no-repeat center bottom / 100% auto;
  text-align: center;
  font-size: 1em;
  text-shadow: 1px 1px #eee;
}
.notice-detail h3 {
  display: table;
  margin: .9em 0 .35em;
  padding: .18em .55em;
  border-radius: 5px;
  background: #666;
  color: #fff;
  font-size: 1em;
}
.notice-detail p { margin: .45em 0 .75em; text-shadow: 1px 1px #eee; }
.notice-detail p strong { color: #ff5400; }
.notice-detail .notice-copy { white-space: pre-wrap; }
.notice-detail .period, .notice-detail .meta { font-size: .8em; }
.notice-detail .reward-tabs { position: static; margin: .6em 0; background: none; }
.notice-detail details, .notice-detail .card {
  padding: .5em .65em;
  margin: .6em 0;
  border: 1px solid #9a9a9a;
  background: #efefef;
}
.notice-detail summary { cursor: pointer; font-weight: bold; }
.notice-detail ul { padding-left: 1.3em; margin: .45em 0 .2em; }
.notice-detail li { margin: .17em 0; }
.empty { text-align: center; padding: 1.2em .5em; }
img.notice { display: block; width: 100%; height: auto; margin: 0 auto .45em; }
.notice-back {
  position: fixed;
  z-index: 3;
  bottom: max(5px, env(safe-area-inset-bottom));
  left: max(10px, calc((100% - 560px) / 2 + 10px));
  width: 100px;
  height: 42px;
  overflow: hidden;
  background: var(--btnBack) no-repeat top / 100% auto;
  text-indent: -9999px;
}
.notice-back:active { background-position: bottom; }
`;
