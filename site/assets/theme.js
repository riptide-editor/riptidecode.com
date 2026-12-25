// The light theme before the page paints, for who chose it; dark otherwise.
try {
  if (localStorage.getItem("theme") === "light") document.documentElement.dataset.theme = "light";
} catch (e) {}
