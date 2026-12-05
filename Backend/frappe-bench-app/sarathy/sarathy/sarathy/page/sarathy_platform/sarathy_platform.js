frappe.pages["sarathy-platform"].on_page_load = function (wrapper) {
  const page = frappe.ui.make_app_page({
    parent: wrapper,
    title: "Sarathy Platform",
    single_column: true,
  });
  frappe.require(
    [
      "/assets/sarathy/css/platform.css",
      "/assets/sarathy/vendor/maplibre-gl.css",
      "/assets/sarathy/js/platform.js",
    ],
    () => {
      wrapper.sarathy_platform = new window.SarathyPlatformDesk(
        page.main[0],
        wrapper,
      );
    },
  );
};
frappe.pages["sarathy-platform"].on_page_show = function (wrapper) {
  document.body.classList.add("sarathy-desk-active");
  if (wrapper.sarathy_platform) wrapper.sarathy_platform.show();
};
