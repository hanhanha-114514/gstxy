(function () {
  var root = document.documentElement;
  var KEY = "gstc-theme";

  function label(theme) {
    var btn = document.querySelector(".theme-toggle");
    if (btn) {
      btn.textContent = theme === "dark" ? "日间模式" : "夜间模式";
      btn.setAttribute("aria-label", theme === "dark" ? "切换到浅色" : "切换到深色");
    }
  }

  function apply(theme) {
    root.setAttribute("data-theme", theme);
    label(theme);
  }

  var saved = null;
  try {
    saved = localStorage.getItem(KEY);
  } catch (e) {
    saved = null;
  }
  var prefersDark = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
  apply(saved || (prefersDark ? "dark" : "light"));

  document.addEventListener("click", function (event) {
    var btn = event.target.closest(".theme-toggle");
    if (!btn) return;
    var next = root.getAttribute("data-theme") === "dark" ? "light" : "dark";
    try {
      localStorage.setItem(KEY, next);
    } catch (e) {}
    apply(next);
  });

  // 当前页高亮
  var path = location.pathname.split("/").pop() || "index.html";
  document.querySelectorAll("nav.site-nav a").forEach(function (link) {
    var href = link.getAttribute("href") || "";
    if (href === path || (path === "index.html" && href === "./")) {
      link.classList.add("active");
    }
  });

  // 滚动淡入
  var items = document.querySelectorAll(".reveal");
  if ("IntersectionObserver" in window) {
    var observer = new IntersectionObserver(
      function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            entry.target.classList.add("in");
            observer.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.12 }
    );
    items.forEach(function (item) {
      observer.observe(item);
    });
  } else {
    items.forEach(function (item) {
      item.classList.add("in");
    });
  }

  // 页脚年份
  document.querySelectorAll("[data-year]").forEach(function (node) {
    node.textContent = String(new Date().getFullYear());
  });

  // 开屏动画：每个标签页只播放一次
  var splash = document.getElementById("splash");
  if (splash) {
    var seen = false;
    try {
      seen = sessionStorage.getItem("gstc-splash") === "1";
    } catch (e) {
      seen = false;
    }
    if (seen || document.documentElement.classList.contains("no-splash")) {
      splash.parentNode.removeChild(splash);
    } else {
      try {
        sessionStorage.setItem("gstc-splash", "1");
      } catch (e) {}
      setTimeout(function () {
        splash.classList.add("hide");
      }, 1500);
      setTimeout(function () {
        if (splash.parentNode) splash.parentNode.removeChild(splash);
      }, 2200);
    }
  }
})();
