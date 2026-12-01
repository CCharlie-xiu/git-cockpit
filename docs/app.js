(() => {
  "use strict";

  const reduce = window.matchMedia("(prefers-reduced-motion: reduce)");

  /* ---------------- nav ---------------- */
  const nav = document.getElementById("nav");
  let raf = 0;
  function onScroll() {
    if (raf) return;
    raf = requestAnimationFrame(() => {
      raf = 0;
      nav.classList.toggle("is-stuck", window.scrollY > 12);
    });
  }
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();

  /* ---------------- mobile menu ---------------- */
  const menuBtn = document.getElementById("menu-btn");
  const menu = document.getElementById("mobile-menu");
  if (menu) menu.hidden = false;

  function setMenu(open) {
    menuBtn.setAttribute("aria-expanded", String(open));
    menuBtn.setAttribute("aria-label", open ? "关闭菜单" : "打开菜单");
    menu.classList.toggle("is-open", open);
  }
  if (menuBtn && menu) {
    menuBtn.addEventListener("click", () =>
      setMenu(menuBtn.getAttribute("aria-expanded") !== "true")
    );
    menu.querySelectorAll("a").forEach((a) => a.addEventListener("click", () => setMenu(false)));
    document.addEventListener("keydown", (e) => {
      if (e.key === "Escape") setMenu(false);
    });
    window.addEventListener("resize", () => {
      if (window.innerWidth > 860) setMenu(false);
    });
  }

  /* ---------------- theme ---------------- */
  const themeBtn = document.getElementById("theme-btn");
  const root = document.documentElement;
  const stored = localStorage.getItem("gc-theme");
  if (stored === "dark") root.setAttribute("data-theme", "dark");
  themeBtn?.addEventListener("click", () => {
    const dark = root.getAttribute("data-theme") === "dark";
    if (dark) {
      root.removeAttribute("data-theme");
      localStorage.setItem("gc-theme", "light");
    } else {
      root.setAttribute("data-theme", "dark");
      localStorage.setItem("gc-theme", "dark");
    }
  });

  /* ---------------- hero skeleton ---------------- */
  const heroFrame = document.querySelector("[data-skeleton]");
  const heroShot = document.querySelector("[data-hero-shot]");
  function markHeroReady() {
    heroFrame?.classList.add("is-ready");
  }
  if (heroShot) {
    if (heroShot.complete && heroShot.naturalWidth > 0) markHeroReady();
    else {
      heroShot.addEventListener("load", markHeroReady, { once: true });
      heroShot.addEventListener("error", markHeroReady, { once: true });
    }
  } else {
    markHeroReady();
  }

  /* ---------------- reveal ---------------- */
  const revealables = document.querySelectorAll("[data-reveal], .reveal");
  if ("IntersectionObserver" in window && !reduce.matches) {
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          entry.target.classList.add("is-in");
          io.unobserve(entry.target);
        });
      },
      { rootMargin: "0px 0px -8% 0px", threshold: 0.05 }
    );
    revealables.forEach((el) => io.observe(el));
  } else {
    revealables.forEach((el) => el.classList.add("is-in"));
  }

  /* ---------------- tabs (spring pill + staggered panels) ---------------- */
  const tablist = document.querySelector(".tabs");
  const tabs = Array.from(document.querySelectorAll(".tab"));
  const panels = Array.from(document.querySelectorAll(".panel-grid"));
  const pill = tablist?.querySelector(".tab-pill");
  let activeId = tabs.find((t) => t.classList.contains("is-on"))?.getAttribute("aria-controls") || panels[0]?.id;
  let tabTimer = 0;

  function syncPill(instant) {
    if (!tablist || !pill) return;
    const on = tabs.find((t) => t.classList.contains("is-on"));
    if (!on) return;
    const tr = tablist.getBoundingClientRect();
    const br = on.getBoundingClientRect();
    const x = br.left - tr.left - tablist.clientLeft;
    if (instant) pill.style.transition = "none";
    tablist.style.setProperty("--pill-x", `${Math.round(x)}px`);
    tablist.style.setProperty("--pill-w", `${Math.round(br.width)}px`);
    tablist.style.setProperty("--pill-opacity", "1");
    if (instant) {
      void pill.offsetWidth;
      pill.style.transition = "";
    }
  }

  function clearMotion(panel) {
    panel.classList.remove("is-enter-fwd", "is-enter-back", "is-exit-fwd", "is-exit-back");
  }

  function activate(id, focus) {
    if (!id || id === activeId) {
      syncPill();
      return;
    }
    const next = panels.find((p) => p.id === id);
    const prev = panels.find((p) => p.id === activeId);
    const nextIdx = panels.indexOf(next);
    const prevIdx = panels.indexOf(prev);
    const fwd = nextIdx >= prevIdx;
    const dir = fwd ? "fwd" : "back";

    tabs.forEach((tab) => {
      const on = tab.getAttribute("aria-controls") === id;
      tab.classList.toggle("is-on", on);
      tab.setAttribute("aria-selected", on ? "true" : "false");
      tab.tabIndex = on ? 0 : -1;
      if (on && focus) tab.focus({ preventScroll: true });
    });
    syncPill();

    if (reduce.matches || !prev || !next) {
      panels.forEach((panel) => {
        const on = panel.id === id;
        clearMotion(panel);
        panel.classList.toggle("is-on", on);
        panel.hidden = !on;
      });
      activeId = id;
      return;
    }

    clearTimeout(tabTimer);
    clearMotion(prev);
    clearMotion(next);

    prev.classList.remove("is-on");
    prev.classList.add(fwd ? "is-exit-fwd" : "is-exit-back");
    prev.hidden = false;

    next.hidden = false;
    next.classList.add(fwd ? "is-enter-fwd" : "is-enter-back");
    void next.offsetWidth;
    next.classList.add("is-on");
    next.classList.remove(fwd ? "is-enter-fwd" : "is-enter-back");

    activeId = id;
    tabTimer = window.setTimeout(() => {
      panels.forEach((panel) => {
        if (panel.id !== activeId) {
          panel.hidden = true;
          panel.classList.remove("is-on");
        }
        clearMotion(panel);
      });
    }, 380);
  }

  tabs.forEach((tab, i) => {
    tab.addEventListener("click", () => activate(tab.getAttribute("aria-controls")));
    tab.addEventListener("keydown", (e) => {
      const last = tabs.length - 1;
      let next = null;
      if (e.key === "ArrowRight" || e.key === "ArrowDown") next = i === last ? 0 : i + 1;
      else if (e.key === "ArrowLeft" || e.key === "ArrowUp") next = i === 0 ? last : i - 1;
      else if (e.key === "Home") next = 0;
      else if (e.key === "End") next = last;
      if (next === null) return;
      e.preventDefault();
      activate(tabs[next].getAttribute("aria-controls"), true);
    });
  });

  requestAnimationFrame(() => syncPill(true));
  window.addEventListener("resize", () => syncPill(true));
  if (document.fonts?.ready) document.fonts.ready.then(() => syncPill(true));

  /* ---------------- shot parallax (1–2°) ---------------- */
  if (!reduce.matches) {
    document.querySelectorAll("[data-parallax]").forEach((shot) => {
      let frame = 0;
      shot.addEventListener("pointermove", (e) => {
        if (frame) return;
        frame = requestAnimationFrame(() => {
          frame = 0;
          const r = shot.getBoundingClientRect();
          const x = (e.clientX - r.left) / r.width - 0.5;
          const y = (e.clientY - r.top) / r.height - 0.5;
          shot.style.setProperty("--rx", `${(-y * 1.6).toFixed(2)}deg`);
          shot.style.setProperty("--ry", `${(x * 1.8).toFixed(2)}deg`);
        });
      });
      shot.addEventListener("pointerleave", () => {
        shot.style.setProperty("--rx", "0deg");
        shot.style.setProperty("--ry", "0deg");
      });
    });
  }

  /* ---------------- 复制命令（行内实时反馈） ---------------- */
  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const el = document.getElementById(btn.getAttribute("data-copy") || "");
      if (!el) return;
      const status = document.getElementById(btn.getAttribute("aria-describedby") || "")
        || btn.closest("[data-field]")?.parentElement?.querySelector(".field-status");
      const label = btn.textContent;
      try {
        await navigator.clipboard.writeText((el.textContent || "").trim());
        btn.textContent = "已复制";
        btn.classList.add("is-done");
        if (status) {
          status.textContent = "已复制到剪贴板 · 可直接粘贴进终端";
          status.classList.remove("is-error");
        }
      } catch (_) {
        btn.textContent = "复制失败";
        if (status) {
          status.textContent = "复制失败 · 请手动选中命令";
          status.classList.add("is-error");
        }
      }
      setTimeout(() => {
        btn.textContent = label;
        btn.classList.remove("is-done");
      }, 1400);
    });
  });

  /* ---------------- smooth anchor scroll ---------------- */
  document.querySelectorAll('a[href^="#"]').forEach((link) => {
    link.addEventListener("click", (e) => {
      const id = link.getAttribute("href");
      if (id === "#" || id.length < 2) return;
      const target = document.querySelector(id);
      e.preventDefault();
      if (!target) return; // 未实现的目标保持无跳转
      target.scrollIntoView({ behavior: reduce.matches ? "auto" : "smooth", block: "start" });
      history.replaceState(null, "", id);
      setMenu(false);
    });
  });
})();
