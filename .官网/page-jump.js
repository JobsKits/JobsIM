const pageJump = document.querySelector(".page-jump");

if (pageJump) {
  const scroller = document.scrollingElement;
  const featuresTitle = document.querySelector(".features-title");
  const topLink = pageJump.querySelector('a[href="#page-top"]');
  const bottomLink = pageJump.querySelector('a[href="#page-bottom"]');
  const updateDirections = () => {
    const end = scroller.scrollHeight - scroller.clientHeight;
    const position = scroller.scrollTop;
    const focused = document.activeElement;
    pageJump.hidden = end <= 1;
    topLink.hidden = position <= 1;
    bottomLink.hidden = position >= end - 1;
    if (!pageJump.hidden && focused === topLink && topLink.hidden) {
      bottomLink.focus({ preventScroll: true });
    } else if (!pageJump.hidden && focused === bottomLink && bottomLink.hidden) {
      topLink.focus({ preventScroll: true });
    }
  };
  const updateLayout = () => {
    // 项目特色下的四个子标题跟随翻译后的实际行高。
    featuresTitle.parentElement.style.setProperty("--features-height", `${featuresTitle.offsetHeight}px`);
    updateDirections();
  };
  const observer = new ResizeObserver(updateLayout);
  observer.observe(document.documentElement);
  observer.observe(document.body);
  observer.observe(featuresTitle);
  window.addEventListener("resize", updateLayout);
  window.addEventListener("scroll", updateDirections, { passive: true });
  pageJump.addEventListener("click", (event) => {
    const target = event.target.closest("a");
    if (!target || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    window.scrollTo({
      top: target.hash === "#page-top" ? 0 : scroller.scrollHeight,
      behavior: "instant",
    });
    updateDirections();
  });
  updateLayout();
}
