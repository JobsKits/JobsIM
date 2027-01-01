// Both standalone sites ship this same helper. Keep the explanation outside table overflow.
(() => {
  const explanations = new Map();
  let current, pinned, timer, pointer;

  function place() {
    if (!current) return;
    const tip = explanations.get(current);
    const rect = current.getBoundingClientRect();
    if (rect.bottom < 0 || rect.top > innerHeight) return hide();
    const left = rect.left + (rect.width - tip.offsetWidth) / 2;
    const above = rect.top - tip.offsetHeight - 6;
    const top = above >= 10 ? above : rect.bottom + 6;
    tip.style.left = Math.max(10, Math.min(left, innerWidth - tip.offsetWidth - 10)) + 'px';
    tip.style.top = Math.max(10, Math.min(top, innerHeight - tip.offsetHeight - 10)) + 'px';
  }

  function hide() {
    clearTimeout(timer);
    if (!current) return;
    explanations.get(current).hidden = true;
    current.setAttribute('aria-expanded', 'false');
    current = pinned = null;
  }

  function show(button) {
    clearTimeout(timer);
    if (current === button) return;
    hide();
    current = button;
    explanations.get(button).hidden = false;
    button.setAttribute('aria-expanded', 'true');
    place();
  }

  function leave() {
    if (!pinned) timer = setTimeout(hide, 120);
  }

  for (const button of document.querySelectorAll(':is(#test-report, #engineering-score) button[data-help]')) {
    const tip = document.createElement('div');
    tip.id = 'report-tip-' + explanations.size;
    tip.className = 'report-tip';
    tip.setAttribute('role', 'tooltip');
    tip.hidden = true;
    document.body.append(tip);
    explanations.set(button, tip);
    button.setAttribute('aria-describedby', tip.id);
    button.setAttribute('aria-expanded', 'false');
    button.onpointerenter = e => {
      if (e.pointerType === 'mouse') show(button);
    };
    button.onpointerleave = e => {
      if (e.pointerType === 'mouse' && current === button) leave();
    };
    button.onpointerdown = e => { pointer = e.pointerType; };
    button.onfocus = () => {
      if (button.matches(':focus-visible')) show(button);
    };
    button.onblur = () => { if (current === button) hide(); };
    button.onclick = e => {
      // A mouse click never pins a hover tip. Keyboard activation still works.
      const source = e.pointerType || (e.detail ? pointer : 'keyboard');
      if (source === 'mouse') return;
      if (pinned === button) return hide();
      show(button);
      pinned = button;
    };
    tip.onpointerenter = () => clearTimeout(timer);
    tip.onpointerleave = leave;
  }

  document.addEventListener('pointerdown', e => {
    if (current && !current.contains(e.target) && !explanations.get(current).contains(e.target)) hide();
  });
  document.addEventListener('keydown', e => { if (e.key === 'Escape') hide(); });
  window.addEventListener('resize', place);
  window.addEventListener('scroll', place, { passive: true });
  window.translateReportHelp = words => {
    hide();
    for (const [button, tip] of explanations) {
      const cell = button.parentElement;
      const label = cell.matches('td') ? cell.previousElementSibling :
        cell.matches('dd') ? cell.previousElementSibling : cell;
      const context = label.textContent.replace('?', '').trim();
      button.setAttribute('aria-label', words.testHelp + ' · ' + context);
      tip.textContent = words[button.dataset.help];
    }
  };
})();
