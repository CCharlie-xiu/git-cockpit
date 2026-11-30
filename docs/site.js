(() => {
  const tabs = [...document.querySelectorAll(".feature-tabs .tab")];
  const panes = [...document.querySelectorAll(".feature-stage .pane")];

  function activate(name) {
    tabs.forEach((tab) => {
      const on = tab.dataset.tab === name;
      tab.classList.toggle("on", on);
      tab.setAttribute("aria-selected", on ? "true" : "false");
    });
    panes.forEach((pane) => {
      const on = pane.dataset.pane === name;
      pane.classList.toggle("on", on);
      pane.hidden = !on;
    });
  }

  tabs.forEach((tab) => {
    tab.addEventListener("click", () => {
      activate(tab.dataset.tab);
      history.replaceState(null, "", "#" + tab.dataset.tab);
    });
  });

  const hash = (location.hash || "").replace("#", "");
  if (hash === "commands" || hash === "dispatch" || hash === "map") {
    activate(hash === "commands" ? "commands" : hash === "dispatch" ? "dispatch" : "map");
  }

  window.addEventListener("hashchange", () => {
    const h = (location.hash || "").replace("#", "");
    if (h === "commands") activate("commands");
    else if (h === "dispatch") activate("dispatch");
    else if (h === "map") activate("map");
  });

  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const el = document.getElementById(btn.getAttribute("data-copy") || "");
      if (!el) return;
      try {
        await navigator.clipboard.writeText(el.textContent || "");
        const prev = btn.textContent;
        btn.textContent = "已复制";
        setTimeout(() => { btn.textContent = prev; }, 1200);
      } catch (_) {
        btn.textContent = "失败";
      }
    });
  });
})();
