(() => {
  "use strict";

  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  const finePointer = window.matchMedia("(hover: hover) and (pointer: fine)");
  const scrollBehavior = () => (reduceMotion.matches ? "auto" : "smooth");

  /* ------------------------------------------------------------------ *
   * 导航：滚动状态 + 当前区块高亮
   * ------------------------------------------------------------------ */
  const nav = document.getElementById("site-nav");
  const features = document.getElementById("map");
  const download = document.getElementById("download");

  function syncNavState() {
    if (!nav) return;
    nav.classList.toggle("is-scrolled", window.scrollY > 6);

    const probe = window.scrollY + nav.offsetHeight + 90;
    let name = null;
    if (download && download.offsetTop <= probe) name = "download";
    else if (features && features.offsetTop <= probe) name = currentTab;

    document.querySelectorAll("[data-nav]").forEach((link) => {
      link.classList.toggle("is-active", link.dataset.nav === name);
    });
  }

  let scrollQueued = false;
  window.addEventListener(
    "scroll",
    () => {
      if (scrollQueued) return;
      scrollQueued = true;
      requestAnimationFrame(() => {
        scrollQueued = false;
        syncNavState();
      });
    },
    { passive: true }
  );
  window.addEventListener("resize", syncNavState, { passive: true });

  /* ------------------------------------------------------------------ *
   * 移动端菜单
   * ------------------------------------------------------------------ */
  const toggle = document.querySelector(".nav-toggle");
  const sheet = document.getElementById("nav-sheet");

  function setMenu(open) {
    if (!toggle || !sheet) return;
    toggle.setAttribute("aria-expanded", String(open));
    toggle.setAttribute("aria-label", open ? "关闭菜单" : "打开菜单");
    sheet.classList.toggle("is-open", open);
  }
  const closeMenu = () => setMenu(false);

  if (sheet) sheet.hidden = false;

  if (toggle && sheet) {
    toggle.addEventListener("click", () => {
      setMenu(toggle.getAttribute("aria-expanded") !== "true");
    });
    document.addEventListener("keydown", (e) => {
      if (e.key === "Escape" && toggle.getAttribute("aria-expanded") === "true") {
        closeMenu();
        toggle.focus();
      }
    });
    window.addEventListener(
      "resize",
      () => {
        if (window.innerWidth > 900) closeMenu();
      },
      { passive: true }
    );
  }

  /* ------------------------------------------------------------------ *
   * 能力切换（Tab）
   * ------------------------------------------------------------------ */
  const tabs = Array.from(document.querySelectorAll(".tab"));
  const panes = Array.from(document.querySelectorAll(".stage > .pane"));
  let currentTab = "map";

  function activate(name, focusTab) {
    if (!tabs.some((t) => t.dataset.tab === name)) return;
    currentTab = name;

    tabs.forEach((tab) => {
      const on = tab.dataset.tab === name;
      tab.classList.toggle("is-on", on);
      tab.setAttribute("aria-selected", on ? "true" : "false");
      tab.tabIndex = on ? 0 : -1;
      if (on && focusTab) tab.focus({ preventScroll: true });
    });

    panes.forEach((pane) => {
      const on = pane.dataset.pane === name;
      pane.classList.toggle("is-on", on);
      pane.inert = !on;
    });

    syncNavState();
  }

  // JS 接管过渡后移除 hidden，让淡入淡出生效
  panes.forEach((pane) => {
    pane.hidden = false;
    pane.inert = !pane.classList.contains("is-on");
  });

  tabs.forEach((tab, i) => {
    tab.addEventListener("click", () => activate(tab.dataset.tab));

    tab.addEventListener("keydown", (e) => {
      const last = tabs.length - 1;
      let next = null;
      if (e.key === "ArrowDown" || e.key === "ArrowRight") next = i === last ? 0 : i + 1;
      else if (e.key === "ArrowUp" || e.key === "ArrowLeft") next = i === 0 ? last : i - 1;
      else if (e.key === "Home") next = 0;
      else if (e.key === "End") next = last;

      if (next !== null) {
        e.preventDefault();
        activate(tabs[next].dataset.tab, true);
      }
    });
  });

  const initialHash = (location.hash || "").replace("#", "");
  if (["map", "commands", "dispatch"].includes(initialHash)) activate(initialHash);

  window.addEventListener("hashchange", () => {
    const h = (location.hash || "").replace("#", "");
    if (["map", "commands", "dispatch"].includes(h)) activate(h);
  });

  /* ------------------------------------------------------------------ *
   * 锚点：统一由 JS 滚动，保证 Tab 与滚动位置一致
   * ------------------------------------------------------------------ */
  document.querySelectorAll('a[href^="#"]').forEach((link) => {
    link.addEventListener("click", (e) => {
      const id = link.getAttribute("href").slice(1);
      const target = document.getElementById(id);
      if (!target) return;
      e.preventDefault();
      if (["map", "commands", "dispatch"].includes(id)) activate(id);
      target.scrollIntoView({ behavior: scrollBehavior(), block: "start" });
      history.replaceState(null, "", "#" + id);
      closeMenu();
    });
  });

  /* ------------------------------------------------------------------ *
   * 入场动效
   * ------------------------------------------------------------------ */
  const revealables = document.querySelectorAll("[data-reveal]");
  function revealInView() {
    document.querySelectorAll("[data-reveal]:not(.is-in)").forEach((el) => {
      const rect = el.getBoundingClientRect();
      if (rect.top < window.innerHeight * 0.96 && rect.bottom > 0) {
        el.classList.add("is-in");
      }
    });
  }

  if ("IntersectionObserver" in window) {
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          entry.target.classList.add("is-in");
          io.unobserve(entry.target);
        });
      },
      { rootMargin: "0px 0px -6% 0px", threshold: 0.08 }
    );
    revealables.forEach((el) => io.observe(el));
  } else {
    revealables.forEach((el) => el.classList.add("is-in"));
  }

  // 图片加载完成后视图高度变化，补一次视口内兜底
  window.addEventListener("load", revealInView);
  window.addEventListener("resize", revealInView, { passive: true });

  /* ------------------------------------------------------------------ *
   * 卡片指针柔光（仅精确指针设备）
   * ------------------------------------------------------------------ */
  if (finePointer.matches) {
    document.querySelectorAll(".card").forEach((card) => {
      let queued = 0;
      let mx = 0;
      let my = 0;

      card.addEventListener("pointermove", (e) => {
        const rect = card.getBoundingClientRect();
        mx = e.clientX - rect.left;
        my = e.clientY - rect.top;
        if (queued) return;
        queued = requestAnimationFrame(() => {
          queued = 0;
          card.style.setProperty("--mx", mx + "px");
          card.style.setProperty("--my", my + "px");
        });
      });
    });
  }

  /* ------------------------------------------------------------------ *
   * 复制命令
   * ------------------------------------------------------------------ */
  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const el = document.getElementById(btn.getAttribute("data-copy") || "");
      if (!el) return;
      const label = btn.textContent;
      try {
        await navigator.clipboard.writeText((el.textContent || "").trim());
        btn.textContent = "已复制";
        btn.classList.add("is-done");
      } catch (_) {
        btn.textContent = "复制失败";
      }
      setTimeout(() => {
        btn.textContent = label;
        btn.classList.remove("is-done");
      }, 1400);
    });
  });

  syncNavState();
})();
