// The theme button, the contents on a narrow screen, and the search. The
// site reads without any of it.
(function () {
  "use strict";

  var root = document.documentElement;
  var script = document.currentScript;

  // the theme
  var theme = document.getElementById("theme-toggle");
  function nameTheme() {
    theme.textContent = root.dataset.theme === "light" ? "Dark" : "Light";
    theme.setAttribute("aria-label", theme.textContent + " theme");
  }
  theme.addEventListener("click", function () {
    if (root.dataset.theme === "light") delete root.dataset.theme;
    else root.dataset.theme = "light";
    try { localStorage.setItem("theme", root.dataset.theme || "dark"); } catch (e) {}
    nameTheme();
  });
  nameTheme();
  theme.hidden = false;

  // the contents, which style.css puts away on a narrow screen
  var contents = document.getElementById("contents");
  if (contents) {
    var toggle = document.getElementById("contents-toggle");
    var show = function (open) {
      root.toggleAttribute("data-contents", open);
      toggle.setAttribute("aria-expanded", String(open));
    };
    root.setAttribute("data-script", "");
    toggle.hidden = false;
    toggle.addEventListener("click", function () { show(!root.hasAttribute("data-contents")); });
    contents.addEventListener("click", function (event) {
      if (event.target.closest("a")) show(false);
    });
  }

  // the search: every section of every page, fetched on the first use
  var box = document.getElementById("search");
  var input = box.querySelector("input");
  var results = document.getElementById("results");
  var sections = null;
  box.hidden = false;

  function load() {
    if (!sections) {
      sections = fetch(script.dataset.search).then(function (response) {
        if (!response.ok) throw new Error(response.status);
        return response.json();
      }).catch(function () { sections = null; return []; });
    }
    return sections;
  }

  function element(tag, text) {
    var node = document.createElement(tag);
    node.textContent = text;
    return node;
  }

  function score(section, terms) {
    var title = section.title.toLowerCase();
    var text = section.text.toLowerCase();
    var sum = 0;
    for (var i = 0; i < terms.length; i++) {
      var s = (title.includes(terms[i]) ? 10 : 0) + (text.includes(terms[i]) ? 1 : 0);
      if (!s) return 0;
      sum += s;
    }
    return sum;
  }

  function search() {
    var query = input.value;
    var terms = query.toLowerCase().split(/\s+/).filter(Boolean);
    if (!terms.length) { results.hidden = true; return; }
    load().then(function (all) {
      if (input.value !== query) return;
      var hits = all.map(function (section) { return { section: section, score: score(section, terms) }; })
        .filter(function (hit) { return hit.score; })
        .sort(function (a, b) { return b.score - a.score; });
      results.textContent = "";
      if (!hits.length) results.append(element("p", "Nothing found"));
      hits.slice(0, 20).forEach(function (hit) {
        var a = document.createElement("a");
        a.href = hit.section.url;
        var at = Math.max(0, hit.section.text.toLowerCase().indexOf(terms[0]) - 40);
        a.append(element("strong", hit.section.title), element("span", hit.section.page),
          element("small", hit.section.text.slice(at, at + 140)));
        results.append(a);
      });
      results.hidden = false;
    });
  }

  input.addEventListener("focus", search);
  input.addEventListener("input", search);
  results.addEventListener("click", function () { results.hidden = true; });
  document.addEventListener("click", function (event) {
    if (!box.contains(event.target)) results.hidden = true;
  });
  document.addEventListener("keydown", function (event) {
    if (event.key === "Escape") {
      results.hidden = true;
      input.blur();
    } else if (event.key === "/" && !/^(INPUT|TEXTAREA)$/.test(event.target.tagName)) {
      event.preventDefault();
      input.focus();
    }
  });
})();
