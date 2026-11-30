(() => {
  const tabs = [...document.querySelectorAll(".tab")];
  const panels = {
    map: document.getElementById("panel-map"),
    launcher: document.getElementById("panel-launcher"),
    windows: document.getElementById("panel-windows"),
  };

  function activate(name) {
    tabs.forEach((tab) => {
      const on = tab.dataset.tab === name;
      tab.classList.toggle("on", on);
      tab.setAttribute("aria-selected", on ? "true" : "false");
    });
    Object.entries(panels).forEach(([key, panel]) => {
      if (!panel) return;
      const on = key === name;
      panel.classList.toggle("on", on);
      panel.hidden = !on;
    });
  }

  tabs.forEach((tab) => {
    tab.addEventListener("click", () => activate(tab.dataset.tab));
  });

  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const id = btn.getAttribute("data-copy");
      const el = document.getElementById(id);
      if (!el) return;
      const text = el.textContent || "";
      try {
        await navigator.clipboard.writeText(text);
        const prev = btn.textContent;
        btn.textContent = "已复制";
        setTimeout(() => { btn.textContent = prev; }, 1200);
      } catch (_) {
        btn.textContent = "复制失败";
      }
    });
  });
})();
