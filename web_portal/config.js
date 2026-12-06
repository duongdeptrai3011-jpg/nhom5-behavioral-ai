// Cấu hình trung tâm cho Web Portal - Nhóm 05 (Lớp PM28.18)
// Sau khi đẩy Backend lên Render/Railway và đẩy App lên Kho ứng dụng,
// bạn chỉ cần thay đúng đường link thật vào các dòng dưới đây:
(function () {
  var savedApi = "";
  try {
    savedApi = localStorage.getItem("behavioral_ai_api_url") || "";
  } catch (_) {}

  var params = new URLSearchParams(window.location.search);
  var queryApi = params.get("api");
  if (queryApi) {
    savedApi = queryApi.replace(/\/+$/, "");
    try {
      localStorage.setItem("behavioral_ai_api_url", savedApi);
    } catch (_) {}
  }

  // URL Backend Cloud mặc định (thay bằng URL Render của nhóm sau khi deploy)
  var DEFAULT_CLOUD_API = "https://nhom5-behavioral-ai-api.onrender.com";

  var isLocal =
    window.location.hostname === "127.0.0.1" ||
    window.location.hostname === "localhost";

  // Nếu đang mở trực tiếp từ FastAPI /portal thì dùng chính origin hiện tại
  var isServedFromApi = window.location.pathname.indexOf("/portal") === 0;

  var resolvedApi =
    savedApi ||
    (isServedFromApi
      ? window.location.origin
      : isLocal
      ? "http://127.0.0.1:8000"
      : DEFAULT_CLOUD_API);

  window.BEHAVIORAL_AI_CONFIG = {
    API_BASE_URL: resolvedApi.replace(/\/+$/, ""),
    APP_NAME: "Behavioral AI · Nhóm 05",
    STORES: {
      // Thay "#" bằng link thật sau khi App đã được duyệt trên các kho:
      aptoide: "https://nhom5-behavioral-ai.en.aptoide.com/app",
      galaxyStore: "",
      appGallery: "",
      googlePlay: "",
      // Link dự phòng (GitHub Release chính thức)
      directApk: "https://github.com/duongdeptrai3011-jpg/nhom5-behavioral-ai/releases/download/v1.0.0/Nhom_5_Behavioral_AI_Signed.apk"
    }
  };
})();
