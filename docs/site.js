(() => {
  const tabs = [...document.querySelectorAll(".feature-item")];
  const panels = [...document.querySelectorAll(".feature-panel .panel")];

  function activate(name) {
    tabs.forEach((tab) => {
      const on = tab.dataset.tab === name;
      tab.classList.toggle("on", on);
      tab.setAttribute("aria-selected", on ? "true" : "false");
    });
    panels.forEach((panel) => {
      const on = panel.dataset.panel === name;
      panel.classList.toggle("on", on);
      panel.hidden = !on;
    });
  }

  tabs.forEach((tab) => {
    tab.addEventListener("click", () => activate(tab.dataset.tab));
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
