/*
 * Hiyori 잡아 끌기 스크롤 (Firefox 확장, 2026-12-09)
 * 가운데 버튼을 누른 채 끌면 페이지(또는 마우스 아래의 스크롤 칸)를 손으로 잡은 듯 움직이고,
 * 놓을 때 빠르게 던졌으면 조금 더 미끄러지다 멈춤.
 * 끌지 않고 그냥 누르면 원래 동작 그대로 (링크 새 탭으로 열기 등). 글 입력 칸에서는 아무것도 안 함.
 * 마우스를 움직일 때만 일하고, 평소에는 아무것도 하지 않음.
 */
(() => {
  "use strict";
  const START = 5;          // 이만큼(px) 움직여야 끌기로 봄 (그 전에는 보통 클릭)
  const FRICTION = 0.92;    // 던진 뒤 미끄러짐이 줄어드는 정도 (프레임마다)
  let drag = null;          // { target, x, y, moved, vx, vy, t }
  let swallowClick = false; // 끌었다면 놓을 때의 가운데 클릭(새 탭 열기)을 막음
  let glide = 0;            // 미끄러짐 requestAnimationFrame 번호

  const EDITABLE = "input, textarea, select, [contenteditable=''], [contenteditable='true'], embed, object";

  function canScroll(el) {
    const s = getComputedStyle(el);
    const y = /(auto|scroll|overlay)/.test(s.overflowY) && el.scrollHeight > el.clientHeight + 1;
    const x = /(auto|scroll|overlay)/.test(s.overflowX) && el.scrollWidth > el.clientWidth + 1;
    return y || x;
  }
  // 마우스 아래에서 가장 가까운 스크롤 칸, 없으면 페이지 전체
  function scrollTarget(el) {
    for (let n = el; n && n !== document.body && n !== document.documentElement; n = n.parentElement) {
      if (n instanceof Element && canScroll(n)) return n;
    }
    return document.scrollingElement || document.documentElement;
  }
  function scrollBy(target, dx, dy) {
    if (target === document.scrollingElement || target === document.documentElement) window.scrollBy(dx, dy);
    else { target.scrollLeft += dx; target.scrollTop += dy; }
  }
  function setGrabbing(on) {
    const root = document.documentElement;
    if (!root) return;
    if (on) root.style.setProperty("cursor", "grabbing", "important");
    else root.style.removeProperty("cursor");
  }
  function stopGlide() { if (glide) { cancelAnimationFrame(glide); glide = 0; } }

  addEventListener("mousedown", e => {
    if (e.button !== 1 || e.ctrlKey || e.shiftKey || e.altKey || e.metaKey) return;
    if (e.target instanceof Element && e.target.closest(EDITABLE)) return;
    stopGlide();
    drag = { target: scrollTarget(e.target), x: e.clientX, y: e.clientY, moved: false, vx: 0, vy: 0, t: e.timeStamp };
    e.preventDefault();               // 자동 스크롤 · 붙여넣기 시작 막기
  }, true);

  addEventListener("mousemove", e => {
    if (!drag) return;
    if (!(e.buttons & 4)) { end(false); return; }   // 창 밖에서 놓은 경우
    const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
    if (!drag.moved) {
      if (Math.abs(dx) + Math.abs(dy) < START) return;
      drag.moved = true;
      setGrabbing(true);
    }
    scrollBy(drag.target, -dx, -dy);
    const dt = Math.max(1, e.timeStamp - drag.t);
    drag.vx = 0.7 * drag.vx + 0.3 * (-dx / dt);      // px/ms, 살짝 부드럽게
    drag.vy = 0.7 * drag.vy + 0.3 * (-dy / dt);
    drag.x = e.clientX; drag.y = e.clientY; drag.t = e.timeStamp;
    e.preventDefault();
  }, true);

  function end(fling) {
    const d = drag;
    drag = null;
    if (!d || !d.moved) return;
    setGrabbing(false);
    swallowClick = true;
    setTimeout(() => { swallowClick = false; }, 300);
    if (!fling) return;
    let vx = d.vx * 16, vy = d.vy * 16;               // px/프레임
    if (Math.abs(vx) + Math.abs(vy) < 2) return;
    const step = () => {
      scrollBy(d.target, vx, vy);
      vx *= FRICTION; vy *= FRICTION;
      glide = (Math.abs(vx) + Math.abs(vy) > 0.5) ? requestAnimationFrame(step) : 0;
    };
    glide = requestAnimationFrame(step);
  }

  addEventListener("mouseup", e => {
    if (e.button !== 1 || !drag) return;
    const moved = drag.moved;
    // 놓기 직전 잠깐 멈췄다면 던지지 않음
    end(e.timeStamp - drag.t < 80);
    if (moved) { e.preventDefault(); e.stopPropagation(); }
  }, true);

  for (const type of ["auxclick", "click"]) {
    addEventListener(type, e => {
      if (e.button === 1 && swallowClick) { e.preventDefault(); e.stopPropagation(); swallowClick = false; }
    }, true);
  }
  // 바퀴를 굴리거나 다른 버튼을 누르면 미끄러짐 멈춤
  addEventListener("wheel", stopGlide, { capture: true, passive: true });
  addEventListener("mousedown", e => { if (e.button !== 1) stopGlide(); }, true);
})();
