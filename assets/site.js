/* g-0s Shared Site Script (<80 LOC, zero external dependencies, offline-safe) */
(() => {
  const root = document.documentElement;
  const KEY = "g-0s-theme";
  const applyTheme = (t) => {
    if (t === "dark" || t === "light") root.setAttribute("data-theme", t);
    else root.removeAttribute("data-theme");
    const btn = document.getElementById("theme-toggle");
    if (!btn) return;
    const dk = t === "dark" || (!t && matchMedia("(prefers-color-scheme: dark)").matches);
    btn.textContent = dk ? "Light" : "Dark";
    btn.setAttribute("aria-label", dk ? "Switch to light theme" : "Switch to dark theme");
  };
  let saved = null;
  try { saved = localStorage.getItem(KEY); } catch (_) {}
  applyTheme(saved);

  document.addEventListener("DOMContentLoaded", () => {
    const btn = document.getElementById("theme-toggle");
    if (btn) {
      applyTheme(saved);
      btn.addEventListener("click", () => {
        const dk = root.getAttribute("data-theme") === "dark" ||
          (!root.getAttribute("data-theme") && matchMedia("(prefers-color-scheme: dark)").matches);
        saved = dk ? "light" : "dark";
        try { localStorage.setItem(KEY, saved); } catch (_) {}
        applyTheme(saved);
      });
    }
    document.querySelectorAll("pre").forEach((pre) => {
      if (pre.parentElement?.classList.contains("pre-wrap")) return;
      const wrap = Object.assign(document.createElement("div"), { className: "pre-wrap" });
      pre.parentNode.insertBefore(wrap, pre);
      wrap.appendChild(pre);
      const copy = Object.assign(document.createElement("button"), { type: "button", className: "copy-btn", textContent: "Copy" });
      copy.addEventListener("click", () => {
        const done = () => { copy.textContent = "Copied"; setTimeout(() => (copy.textContent = "Copy"), 1400); };
        if (navigator.clipboard?.writeText) navigator.clipboard.writeText(pre.innerText).then(done).catch(() => {});
        else {
          const ta = Object.assign(document.createElement("textarea"), { value: pre.innerText });
          document.body.appendChild(ta); ta.select();
          try { document.execCommand("copy"); done(); } catch (_) {}
          ta.remove();
        }
      });
      wrap.appendChild(copy);
    });
    const toc = [...document.querySelectorAll(".toc-list a[href^='#']")];
    if (toc.length && "IntersectionObserver" in window) {
      const map = new Map(toc.map((a) => [a.getAttribute("href").slice(1), a]));
      const obs = new IntersectionObserver((es) => es.forEach((e) => {
        if (!e.isIntersecting) return;
        toc.forEach((a) => a.classList.remove("active"));
        map.get(e.target.id)?.classList.add("active");
      }), { rootMargin: "-15% 0px -70% 0px" });
      map.forEach((_, id) => { const el = document.getElementById(id); if (el) obs.observe(el); });
    }
    document.querySelectorAll("[data-matrix-filter]").forEach((fb) => fb.addEventListener("click", () => {
      const mode = fb.getAttribute("data-matrix-filter");
      const tbl = document.getElementById("os-matrix");
      if (!tbl) return;
      document.querySelectorAll("[data-matrix-filter]").forEach((b) => b.classList.remove("active"));
      fb.classList.add("active");
      tbl.classList.toggle("highlight-g-0s", mode === "highlight");
      tbl.querySelectorAll("tbody tr").forEach((tr) => tr.classList.toggle("dim-hidden", mode === "pillars" && tr.dataset.pillar !== "1"));
    }));
  });
})();
