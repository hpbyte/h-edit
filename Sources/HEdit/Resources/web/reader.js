(function () {
  const contentEl = document.getElementById("content");
  const progressEl = document.getElementById("reading-progress");
  const findBar = document.getElementById("find-bar");
  const findInput = document.getElementById("find-input");
  const findCount = document.getElementById("find-count");
  const findPrevBtn = document.getElementById("find-prev");
  const findNextBtn = document.getElementById("find-next");
  const findCloseBtn = document.getElementById("find-close");

  let currentMarkdown = "";
  let currentBaseDir = "";
  let renderGeneration = 0;
  let mermaidCounter = 0;
  const mermaidCache = new Map();
  let elkRegistered = false;
  let elkRegistrationPromise = null;

  let findHits = [];
  let findIndex = -1;
  const zoomCleanups = new Set();
  const zoomControllers = new Set();
  let modifierZoomActive = false;

  function setModifierZoomActive(active) {
    if (modifierZoomActive === active) return;
    modifierZoomActive = active;
    zoomControllers.forEach((toggle) => toggle(active));
  }

  window.addEventListener("keydown", (e) => {
    if (e.key === "Meta" || e.key === "Control") setModifierZoomActive(true);
  }, { passive: true });
  window.addEventListener("keyup", (e) => {
    if (e.key === "Meta" || e.key === "Control") setModifierZoomActive(false);
  }, { passive: true });
  window.addEventListener("blur", () => setModifierZoomActive(false), { passive: true });

  function ensureElkRegistered() {
    if (elkRegistered) return Promise.resolve();
    if (!elkRegistrationPromise) {
      elkRegistrationPromise = import("./elk/mermaid-layout-elk.esm.min.mjs")
        .then((mod) => {
          if (typeof mermaid !== "undefined" && typeof mermaid.registerLayoutLoaders === "function" && mod && mod.default) {
            mermaid.registerLayoutLoaders(mod.default);
            elkRegistered = true;
          }
        })
        .catch(() => {});
    }
    return elkRegistrationPromise;
  }

  function postMessage(payload) {
    if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hedit) {
      window.webkit.messageHandlers.hedit.postMessage(payload);
    }
  }

  function isDarkMode() {
    return window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
  }

  function initMermaid() {
    if (typeof mermaid === "undefined") return;
    const dark = isDarkMode();
    mermaid.initialize({
      startOnLoad: false,
      securityLevel: "loose",
      theme: "base",
      fontFamily: '"Menlo", ui-monospace, monospace',
      themeVariables: dark ? {
        darkMode: true,
        background: "#251F1B",
        primaryColor: "#2F2620",
        primaryTextColor: "#F0E5D8",
        primaryBorderColor: "#D97757",
        lineColor: "#9A8778",
        secondaryColor: "#2A221D",
        tertiaryColor: "#1F1916",
        mainBkg: "#2F2620",
        nodeBorder: "#D97757",
        clusterBkg: "#211B18",
        clusterBorder: "#4A3D34",
        edgeLabelBackground: "#251F1B",
        actorBkg: "#2F2620",
        actorBorder: "#D97757",
        actorTextColor: "#F0E5D8",
        signalColor: "#B8A697",
        signalTextColor: "#F0E5D8",
        noteBkgColor: "#332820",
        noteBorderColor: "#A67A17",
        noteTextColor: "#F0E5D8",
        fontSize: "13px"
      } : {
        darkMode: false,
        background: "#F2E8DB",
        primaryColor: "#FCF7F0",
        primaryTextColor: "#3B2E24",
        primaryBorderColor: "#B44D2E",
        lineColor: "#6B594B",
        secondaryColor: "#EFE4D6",
        tertiaryColor: "#F8F0E5",
        mainBkg: "#FCF7F0",
        nodeBorder: "#B44D2E",
        clusterBkg: "#EFE4D6",
        clusterBorder: "#D4C2AE",
        edgeLabelBackground: "#F2E8DB",
        actorBkg: "#FCF7F0",
        actorBorder: "#B44D2E",
        actorTextColor: "#3B2E24",
        signalColor: "#6B594B",
        signalTextColor: "#3B2E24",
        noteBkgColor: "#EED5B6",
        noteBorderColor: "#B44D2E",
        noteTextColor: "#3B2E24",
        fontSize: "13px"
      }
    });
  }

  initMermaid();

  if (window.matchMedia) {
    window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => {
      initMermaid();
      mermaidCache.clear();
      if (currentMarkdown) {
        renderMarkdown(currentMarkdown, currentBaseDir, true);
      }
    });
  }

  function escapeHtml(str) {
    return str
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function resolveLocalImageSrc(src, baseDir) {
    if (!src) return src;
    if (/^(https?:|data:|hedit-file:)/i.test(src)) return src;
    let filePath = src;
    if (src.startsWith("file://")) {
      try {
        filePath = decodeURIComponent(new URL(src).pathname);
      } catch (_) {
        filePath = src.replace(/^file:\/\//, "");
      }
    } else if (!src.startsWith("/") && baseDir) {
      filePath = baseDir.replace(/\/$/, "") + "/" + src;
    }
    return "hedit-file://local" + encodeURI(filePath);
  }

  function transformCallouts(container) {
    const calloutMeta = {
      NOTE: { cls: "callout-note", label: "Note" },
      TIP: { cls: "callout-tip", label: "Tip" },
      IMPORTANT: { cls: "callout-important", label: "Important" },
      WARNING: { cls: "callout-warning", label: "Warning" },
      CAUTION: { cls: "callout-caution", label: "Caution" }
    };

    container.querySelectorAll("blockquote").forEach((bq) => {
      const firstP = bq.querySelector("p");
      if (!firstP) return;
      const match = firstP.innerHTML.match(/^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*(?:<br\s*\/?>|\n)?([\s\S]*)/i);
      if (!match) return;
      const kind = match[1].toUpperCase();
      const meta = calloutMeta[kind];
      if (!meta) return;

      const wrapper = document.createElement("div");
      wrapper.className = "callout " + meta.cls;

      const title = document.createElement("div");
      title.className = "callout-title";
      title.textContent = meta.label;
      wrapper.appendChild(title);

      const body = document.createElement("div");
      body.className = "callout-body";
      const restHtml = match[2].trim();
      if (restHtml) {
        firstP.innerHTML = restHtml;
      } else {
        firstP.remove();
      }
      while (bq.firstChild) {
        body.appendChild(bq.firstChild);
      }
      wrapper.appendChild(body);
      bq.replaceWith(wrapper);
    });
  }

  function decorateCodeBlocks(container) {
    const mermaidJobs = [];

    container.querySelectorAll("pre > code").forEach((codeEl) => {
      const pre = codeEl.parentElement;
      const classes = Array.from(codeEl.classList);
      const langClass = classes.find((c) => c.startsWith("language-"));
      const lang = langClass ? langClass.replace("language-", "").toLowerCase() : "";
      const rawText = codeEl.textContent || "";

      if (lang === "mermaid") {
        const card = document.createElement("div");
        card.className = "mermaid-card";

        const header = document.createElement("div");
        header.className = "mermaid-header";

        const hint = document.createElement("span");
        hint.className = "mermaid-hint";
        hint.textContent = "Diagram";

        const actions = document.createElement("div");
        actions.className = "mermaid-actions";

        const zoomOutBtn = document.createElement("button");
        zoomOutBtn.className = "mermaid-btn";
        zoomOutBtn.textContent = "−";
        zoomOutBtn.title = "Zoom Out";

        const zoomLabel = document.createElement("span");
        zoomLabel.className = "mermaid-zoom-label";
        zoomLabel.textContent = "100%";

        const zoomInBtn = document.createElement("button");
        zoomInBtn.className = "mermaid-btn";
        zoomInBtn.textContent = "+";
        zoomInBtn.title = "Zoom In";

        const fitBtn = document.createElement("button");
        fitBtn.className = "mermaid-btn";
        fitBtn.textContent = "Fit";
        fitBtn.title = "Fit to Width";

        const actualBtn = document.createElement("button");
        actualBtn.className = "mermaid-btn";
        actualBtn.textContent = "100%";
        actualBtn.title = "Readable 100% Size";

        const copySvgBtn = document.createElement("button");
        copySvgBtn.className = "mermaid-btn";
        copySvgBtn.textContent = "Copy SVG";

        const copySrcBtn = document.createElement("button");
        copySrcBtn.className = "mermaid-btn";
        copySrcBtn.textContent = "Copy Code";
        copySrcBtn.addEventListener("click", () => {
          postMessage({ type: "copy", text: rawText });
          flashButton(copySrcBtn, "Copied");
        });

        actions.appendChild(zoomOutBtn);
        actions.appendChild(zoomLabel);
        actions.appendChild(zoomInBtn);
        actions.appendChild(fitBtn);
        actions.appendChild(actualBtn);
        actions.appendChild(copySvgBtn);
        actions.appendChild(copySrcBtn);

        header.appendChild(hint);
        header.appendChild(actions);

        const viewport = document.createElement("div");
        viewport.className = "mermaid-viewport";

        const target = document.createElement("div");
        target.className = "mermaid-diagram";
        viewport.appendChild(target);

        card.appendChild(header);
        card.appendChild(viewport);
        pre.replaceWith(card);

        mermaidJobs.push({
          card,
          viewport,
          target,
          hint,
          zoomLabel,
          zoomOutBtn,
          zoomInBtn,
          fitBtn,
          actualBtn,
          copySvgBtn,
          source: rawText.trim()
        });
        return;
      }

      if (typeof hljs !== "undefined") {
        try {
          if (lang && hljs.getLanguage(lang)) {
            codeEl.innerHTML = hljs.highlight(rawText, { language: lang, ignoreIllegals: true }).value;
          } else if (rawText.length < 40000) {
            codeEl.innerHTML = hljs.highlightAuto(rawText).value;
          }
        } catch (_) {}
      }

      const wrapper = document.createElement("div");
      wrapper.className = "code-block-wrapper";

      const header = document.createElement("div");
      header.className = "code-block-header";

      const langSpan = document.createElement("span");
      langSpan.className = "code-lang";
      langSpan.textContent = lang || "text";

      const copyBtn = document.createElement("button");
      copyBtn.className = "code-copy-btn";
      copyBtn.textContent = "Copy";
      copyBtn.addEventListener("click", () => {
        postMessage({ type: "copy", text: rawText });
        flashButton(copyBtn, "Copied");
      });

      header.appendChild(langSpan);
      header.appendChild(copyBtn);
      pre.parentNode.insertBefore(wrapper, pre);
      wrapper.appendChild(header);
      wrapper.appendChild(pre);
    });

    return mermaidJobs;
  }

  function flashButton(btn, label) {
    const original = btn.textContent;
    btn.textContent = label;
    setTimeout(() => {
      btn.textContent = original;
    }, 1100);
  }

  function cleanupMermaidTempNode(id) {
    const stale = document.getElementById("d" + id);
    if (stale) stale.remove();
    const direct = document.getElementById(id);
    if (direct && !direct.closest("#content")) direct.remove();
  }

  function withElkLayout(source) {
    if (/^\s*---[\s\S]*?---/.test(source)) {
      if (/\blayout\s*:/i.test(source)) return null;
      return source.replace(/^\s*---\s*\n/, "---\nconfig:\n  layout: elk\n");
    }
    return "---\nconfig:\n  layout: elk\n---\n" + source;
  }

  async function renderSingleMermaid(source) {
    if (/\blayout\s*:\s*elk/i.test(source)) {
      await ensureElkRegistered();
    }
    mermaidCounter += 1;
    const primaryId = "mmd-" + mermaidCounter;
    try {
      const result = await mermaid.render(primaryId, source);
      return result.svg;
    } catch (primaryErr) {
      cleanupMermaidTempNode(primaryId);
      const elkSource = withElkLayout(source);
      if (!elkSource) throw primaryErr;
      await ensureElkRegistered();
      mermaidCounter += 1;
      const fallbackId = "mmd-" + mermaidCounter;
      try {
        const result = await mermaid.render(fallbackId, elkSource);
        return result.svg;
      } catch (fallbackErr) {
        cleanupMermaidTempNode(fallbackId);
        throw primaryErr;
      }
    }
  }

  function parseSvgNaturalSize(svgEl) {
    const vb = svgEl.getAttribute("viewBox");
    if (vb) {
      const parts = vb.trim().split(/[\s,]+/).map(Number);
      if (parts.length === 4 && parts[2] > 0 && parts[3] > 0) {
        return { width: parts[2], height: parts[3] };
      }
    }
    const w = parseFloat(svgEl.getAttribute("width")) || svgEl.getBoundingClientRect().width || 600;
    const h = parseFloat(svgEl.getAttribute("height")) || svgEl.getBoundingClientRect().height || 300;
    return { width: w, height: h };
  }

  function setupInlineMermaidInteraction(job, svg) {
    job.target.innerHTML = svg;
    const svgEl = job.target.querySelector("svg");
    if (!svgEl) return;

    svgEl.removeAttribute("style");
    const natural = parseSvgNaturalSize(svgEl);
    let scale = 1;

    function applyScale(nextScale) {
      scale = Math.min(Math.max(nextScale, 0.25), 3.0);
      const w = Math.round(natural.width * scale);
      const h = Math.round(natural.height * scale);
      svgEl.setAttribute("width", String(w));
      svgEl.setAttribute("height", String(h));
      svgEl.style.width = w + "px";
      svgEl.style.height = h + "px";
      job.zoomLabel.textContent = Math.round(scale * 100) + "%";

      const overflowsX = w > job.viewport.clientWidth - 36;
      const isZoomedTall = scale > 1.05 && h > window.innerHeight * 0.76;
      job.viewport.classList.toggle("zoomed-tall", isZoomedTall);
      job.viewport.classList.toggle("pannable", overflowsX || isZoomedTall);
      job.hint.textContent = overflowsX
        ? "Diagram · Swipe sideways or drag to pan · ⌘+scroll to zoom"
        : "Diagram";
    }

    applyScale(scale);

    job.zoomInBtn.addEventListener("click", () => applyScale(scale * 1.2));
    job.zoomOutBtn.addEventListener("click", () => applyScale(scale / 1.2));
    job.fitBtn.addEventListener("click", () => {
      const curAvail = Math.max(job.viewport.clientWidth - 48, 320);
      applyScale(Math.min(1, curAvail / natural.width));
    });
    job.actualBtn.addEventListener("click", () => applyScale(1));

    job.copySvgBtn.addEventListener("click", () => {
      postMessage({ type: "copy", text: svg });
      flashButton(job.copySvgBtn, "Copied");
    });

    let wheelZoomAttached = false;
    function onModifierWheel(e) {
      if (!e.ctrlKey && !e.metaKey) return;
      e.preventDefault();
      const factor = Math.exp(-e.deltaY * 0.004);
      applyScale(scale * factor);
    }

    function syncZoomListener(active) {
      if (active && !wheelZoomAttached) {
        job.viewport.addEventListener("wheel", onModifierWheel, { passive: false });
        wheelZoomAttached = true;
      } else if (!active && wheelZoomAttached) {
        job.viewport.removeEventListener("wheel", onModifierWheel);
        wheelZoomAttached = false;
      }
    }

    zoomControllers.add(syncZoomListener);
    if (modifierZoomActive) syncZoomListener(true);
    zoomCleanups.add(() => {
      syncZoomListener(false);
      zoomControllers.delete(syncZoomListener);
    });

    let dragging = false;
    let startX = 0;
    let startY = 0;
    let startScrollLeft = 0;
    let startScrollTop = 0;

    job.viewport.addEventListener("mousedown", (e) => {
      if (e.button !== 0 || !job.viewport.classList.contains("pannable")) return;
      dragging = true;
      startX = e.clientX;
      startY = e.clientY;
      startScrollLeft = job.viewport.scrollLeft;
      startScrollTop = job.viewport.scrollTop;
      job.viewport.classList.add("dragging");
      e.preventDefault();
    });

    window.addEventListener("mousemove", (e) => {
      if (!dragging) return;
      job.viewport.scrollLeft = startScrollLeft - (e.clientX - startX);
      job.viewport.scrollTop = startScrollTop - (e.clientY - startY);
    });

    window.addEventListener("mouseup", () => {
      if (!dragging) return;
      dragging = false;
      job.viewport.classList.remove("dragging");
    });
  }

  async function renderMermaidJobs(jobs, generation) {
    if (!jobs.length || typeof mermaid === "undefined") return;
    const themeKey = isDarkMode() ? "dark" : "light";

    for (const job of jobs) {
      if (generation !== renderGeneration) return;
      const cacheKey = themeKey + "::" + job.source;
      try {
        let svg = mermaidCache.get(cacheKey);
        if (!svg) {
          svg = await renderSingleMermaid(job.source);
          if (generation !== renderGeneration) return;
          if (mermaidCache.size > 60) {
            const firstKey = mermaidCache.keys().next().value;
            mermaidCache.delete(firstKey);
          }
          mermaidCache.set(cacheKey, svg);
        }
        setupInlineMermaidInteraction(job, svg);
      } catch (err) {
        const errDiv = document.createElement("div");
        errDiv.className = "mermaid-error";
        errDiv.innerHTML =
          '<div class="mermaid-error-title">Mermaid diagram error: ' +
          escapeHtml(String(err && err.message ? err.message : err)) +
          "</div><pre><code>" +
          escapeHtml(job.source) +
          "</code></pre>";
        job.card.replaceWith(errDiv);
      }
    }
  }

  function wrapTables(container) {
    container.querySelectorAll("table").forEach((table) => {
      const wrap = document.createElement("div");
      wrap.className = "table-wrap";
      table.parentNode.insertBefore(wrap, table);
      wrap.appendChild(table);
    });
  }

  function assignHeadingIds(container) {
    let idx = 0;
    container.querySelectorAll("h1, h2, h3, h4, h5, h6").forEach((el) => {
      el.id = "h-" + idx;
      idx += 1;
    });
  }

  function rewriteImages(container, baseDir) {
    container.querySelectorAll("img").forEach((img) => {
      const rawSrc = img.getAttribute("src");
      if (rawSrc) {
        img.setAttribute("src", resolveLocalImageSrc(rawSrc, baseDir));
      }
    });
  }

  function markTaskLists(container) {
    container.querySelectorAll('li > input[type="checkbox"]').forEach((cb) => {
      cb.disabled = true;
      if (cb.parentElement) {
        cb.parentElement.classList.add("task-list-item");
      }
    });
  }

  async function renderMarkdown(markdown, baseDir, preserveScroll) {
    currentMarkdown = markdown;
    currentBaseDir = baseDir || "";
    renderGeneration += 1;
    const generation = renderGeneration;

    const savedScrollY = preserveScroll ? window.scrollY : 0;

    if (!markdown.trim()) {
      contentEl.innerHTML =
        '<div class="empty-state">Empty document. Press <kbd>⌘E</kbd> to start writing.</div>';
      return;
    }

    marked.setOptions({
      gfm: true,
      breaks: false
    });

    const html = marked.parse(markdown);
    const fragment = document.createElement("div");
    fragment.innerHTML = html;

    assignHeadingIds(fragment);
    transformCallouts(fragment);
    wrapTables(fragment);
    rewriteImages(fragment, currentBaseDir);
    markTaskLists(fragment);
    const mermaidJobs = decorateCodeBlocks(fragment);

    zoomCleanups.forEach((fn) => fn());
    zoomCleanups.clear();
    contentEl.innerHTML = "";
    while (fragment.firstChild) {
      contentEl.appendChild(fragment.firstChild);
    }

    await renderMermaidJobs(mermaidJobs, generation);
    if (generation !== renderGeneration) return;

    if (preserveScroll) {
      window.scrollTo({ top: savedScrollY, behavior: "instant" });
    } else {
      window.scrollTo({ top: 0, behavior: "instant" });
    }

    if (!findBar.classList.contains("hidden") && findInput.value) {
      runFind(findInput.value, false);
    }

    refreshScrollMetrics();
    reportActiveHeading();
  }

  contentEl.addEventListener("click", (e) => {
    const anchor = e.target.closest("a");
    if (!anchor) return;
    const href = anchor.getAttribute("href");
    if (!href) return;
    e.preventDefault();
    if (href.startsWith("#")) {
      const target = document.getElementById(href.slice(1));
      if (target) {
        target.scrollIntoView({ behavior: "smooth", block: "start" });
      }
      return;
    }
    postMessage({ type: "openLink", href });
  });

  let scrollTimer = null;
  function reportActiveHeading() {
    const headings = Array.from(contentEl.querySelectorAll("h1, h2, h3, h4, h5, h6"));
    if (!headings.length) return;
    let active = headings[0];
    for (const h of headings) {
      const rect = h.getBoundingClientRect();
      if (rect.top <= 90) {
        active = h;
      } else {
        break;
      }
    }
    if (active && active.id) {
      postMessage({ type: "activeHeading", id: active.id });
    }
  }

  let cachedMaxScroll = 0;
  let progressRaf = 0;

  function refreshScrollMetrics() {
    cachedMaxScroll = Math.max(0, document.documentElement.scrollHeight - window.innerHeight);
    updateReadingProgress();
  }

  function updateReadingProgress() {
    if (!progressEl) return;
    if (cachedMaxScroll <= 40) {
      progressEl.style.transform = "scaleX(0)";
      return;
    }
    const ratio = Math.min(Math.max(window.scrollY / cachedMaxScroll, 0), 1);
    progressEl.style.transform = "scaleX(" + ratio.toFixed(4) + ")";
  }

  window.addEventListener("resize", refreshScrollMetrics, { passive: true });

  window.addEventListener("scroll", () => {
    if (!progressRaf) {
      progressRaf = requestAnimationFrame(() => {
        progressRaf = 0;
        updateReadingProgress();
      });
    }
    if (scrollTimer) return;
    scrollTimer = setTimeout(() => {
      scrollTimer = null;
      refreshScrollMetrics();
    reportActiveHeading();
    }, 120);
  }, { passive: true });

  function clearFindHighlights() {
    contentEl.querySelectorAll("mark.find-hit").forEach((mark) => {
      const text = document.createTextNode(mark.textContent || "");
      mark.replaceWith(text);
    });
    contentEl.normalize();
    findHits = [];
    findIndex = -1;
    findCount.textContent = "";
  }

  function runFind(query, jumpToFirst) {
    clearFindHighlights();
    if (!query) return;

    const lower = query.toLowerCase();
    const walker = document.createTreeWalker(contentEl, NodeFilter.SHOW_TEXT, {
      acceptNode(node) {
        if (!node.parentElement) return NodeFilter.FILTER_REJECT;
        const tag = node.parentElement.tagName;
        if (tag === "SCRIPT" || tag === "STYLE" || node.parentElement.closest(".mermaid-diagram")) {
          return NodeFilter.FILTER_REJECT;
        }
        return node.nodeValue && node.nodeValue.toLowerCase().includes(lower)
          ? NodeFilter.FILTER_ACCEPT
          : NodeFilter.FILTER_REJECT;
      }
    });

    const nodes = [];
    let current;
    while ((current = walker.nextNode())) {
      nodes.push(current);
    }

    for (const textNode of nodes) {
      const value = textNode.nodeValue || "";
      const lowerVal = value.toLowerCase();
      let pos = 0;
      let idx;
      const frag = document.createDocumentFragment();
      while ((idx = lowerVal.indexOf(lower, pos)) !== -1) {
        if (idx > pos) {
          frag.appendChild(document.createTextNode(value.slice(pos, idx)));
        }
        const mark = document.createElement("mark");
        mark.className = "find-hit";
        mark.textContent = value.slice(idx, idx + query.length);
        frag.appendChild(mark);
        findHits.push(mark);
        pos = idx + query.length;
      }
      if (pos < value.length) {
        frag.appendChild(document.createTextNode(value.slice(pos)));
      }
      textNode.replaceWith(frag);
    }

    if (findHits.length) {
      findIndex = 0;
      highlightActiveHit(jumpToFirst);
    } else {
      findCount.textContent = "0 / 0";
    }
  }

  function highlightActiveHit(scroll) {
    findHits.forEach((m, i) => m.classList.toggle("active", i === findIndex));
    if (findIndex >= 0 && findIndex < findHits.length) {
      findCount.textContent = (findIndex + 1) + " / " + findHits.length;
      if (scroll) {
        findHits[findIndex].scrollIntoView({ behavior: "smooth", block: "center" });
      }
    }
  }

  function stepFind(delta) {
    if (!findHits.length) return;
    findIndex = (findIndex + delta + findHits.length) % findHits.length;
    highlightActiveHit(true);
  }

  function openFind() {
    findBar.classList.remove("hidden");
    findInput.focus();
    findInput.select();
    if (findInput.value) {
      runFind(findInput.value, true);
    }
  }

  function closeFind() {
    findBar.classList.add("hidden");
    clearFindHighlights();
  }

  findInput.addEventListener("input", () => runFind(findInput.value, true));
  findInput.addEventListener("keydown", (e) => {
    if (e.key === "Enter") {
      e.preventDefault();
      stepFind(e.shiftKey ? -1 : 1);
    } else if (e.key === "Escape") {
      e.preventDefault();
      closeFind();
    }
  });
  findNextBtn.addEventListener("click", () => stepFind(1));
  findPrevBtn.addEventListener("click", () => stepFind(-1));
  findCloseBtn.addEventListener("click", closeFind);

  window.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && !findBar.classList.contains("hidden")) {
      closeFind();
    }
  });

  window.hedit = {
    render(markdown, baseDir, preserveScroll) {
      renderMarkdown(markdown, baseDir, Boolean(preserveScroll));
    },
    setFontSize(px) {
      document.documentElement.style.setProperty("--base-font-size", px + "px");
    },
    scrollToHeading(id) {
      const target = document.getElementById(id);
      if (target) {
        target.scrollIntoView({ behavior: "smooth", block: "start" });
      }
    },
    openFind,
    findNext() { stepFind(1); },
    findPrevious() { stepFind(-1); }
  };

  postMessage({ type: "ready" });
})();
