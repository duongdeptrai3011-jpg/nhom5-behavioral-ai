(function () {
  const cfg = window.BEHAVIORAL_AI_CONFIG || {};
  const API = (cfg.API_BASE_URL || "http://127.0.0.1:8000").replace(/\/+$/, "");
  const $ = (id) => document.getElementById(id);

  const DEFAULT_QUESTIONS = [
    "Bạn có đang che giấu điều gì quan trọng hôm nay không?",
    "Bạn có chắc chắn 100% câu trả lời vừa rồi là sự thật?",
    "Lần gần nhất bạn nói dối để tránh rắc rối là khi nào?",
    "Nếu kiểm tra lịch sử tin nhắn lúc này, bạn có lo lắng không?",
    "Bạn cam kết mọi lời khai vừa rồi đều trung thực chứ?"
  ];

  let questions = JSON.parse(localStorage.getItem("bai_web_questions") || "null") || [...DEFAULT_QUESTIONS];
  let currentUser = JSON.parse(localStorage.getItem("behavioral_ai_web_user") || "null");
  let currentTab = 0;
  let isRegister = true;

  // Store links
  const stores = cfg.STORES || {};
  $("stAptoide").href = stores.aptoide || "#";
  $("stDirect").href = stores.directApk || "https://github.com/duongdeptrai3011-jpg/nhom5-behavioral-ai/releases/tag/v1.0.0";
  $("stAdmin").href = `${API}/admin`;
  $("authServerText").textContent = `Máy chủ: ${API}`;

  window.__closeModals = () => {
    ["modalFeedback", "modalStores", "modalQuestions"].forEach((m) => $(m).classList.remove("show"));
  };

  function showErr(el, msg) {
    if (!msg) {
      el.classList.remove("show");
      return;
    }
    el.textContent = msg;
    el.classList.add("show");
  }

  // ---- Exact Flutter HeroAiFaceSculpture Port ----
  function drawHeroFace(online) {
    const cv = $("heroFaceCanvas");
    if (!cv) return;
    const c = cv.getContext("2d");
    const w = cv.width;
    const h = cv.height;
    c.clearRect(0, 0, w, h);

    const cx = w * 0.54;
    const cy = h * 0.50;
    const r = w * 0.38;

    // Studio radial backlight
    const grd = c.createRadialGradient(cx, cy, 0, cx, cy, r * 1.35);
    grd.addColorStop(0, "rgba(255,255,255,0.22)");
    grd.addColorStop(0.55, "rgba(255,255,255,0.05)");
    grd.addColorStop(1, "rgba(255,255,255,0)");
    c.fillStyle = grd;
    c.beginPath();
    c.arc(cx, cy, r * 1.35, 0, Math.PI * 2);
    c.fill();

    // Outer orbital scanner rings
    c.strokeStyle = "rgba(255,255,255,0.16)";
    c.lineWidth = 2.2;
    c.beginPath();
    c.arc(cx, cy, r * 1.12, 0, Math.PI * 2);
    c.stroke();

    c.strokeStyle = "rgba(255,255,255,0.55)";
    c.lineWidth = 3.6;
    c.beginPath();
    c.arc(cx, cy, r * 1.02, -0.8, -0.8 + 2.3);
    c.stroke();

    // Sculpted futuristic metallic silver face silhouette
    c.save();
    c.beginPath();
    c.moveTo(cx, cy - r * 0.92);
    c.bezierCurveTo(cx + r * 0.72, cy - r * 0.90, cx + r * 0.78, cy - r * 0.10, cx + r * 0.56, cy + r * 0.42);
    c.bezierCurveTo(cx + r * 0.36, cy + r * 0.84, cx + r * 0.14, cy + r * 0.95, cx, cy + r * 0.96);
    c.bezierCurveTo(cx - r * 0.14, cy + r * 0.95, cx - r * 0.36, cy + r * 0.84, cx - r * 0.56, cy + r * 0.42);
    c.bezierCurveTo(cx - r * 0.78, cy - r * 0.10, cx - r * 0.72, cy - r * 0.90, cx, cy - r * 0.92);
    c.closePath();

    const fg = c.createLinearGradient(cx - r, cy - r, cx + r, cy + r);
    fg.addColorStop(0, "rgba(245,247,250,0.92)");
    fg.addColorStop(0.5, "rgba(170,178,188,0.78)");
    fg.addColorStop(1, "rgba(62,68,76,0.88)");
    c.fillStyle = fg;
    c.fill();

    c.strokeStyle = "rgba(255,255,255,0.9)";
    c.lineWidth = 3.2;
    c.stroke();
    c.restore();

    // Wireframe mesh
    c.strokeStyle = "rgba(26,29,33,0.45)";
    c.lineWidth = 2;
    const drawLn = (x1, y1, x2, y2) => {
      c.beginPath();
      c.moveTo(x1, y1);
      c.lineTo(x2, y2);
      c.stroke();
    };
    drawLn(cx, cy - r * 0.90, cx, cy + r * 0.94);
    drawLn(cx - r * 0.62, cy - r * 0.16, cx + r * 0.62, cy - r * 0.16);
    drawLn(cx - r * 0.52, cy + r * 0.24, cx + r * 0.52, cy + r * 0.24);

    const nodes = [
      [cx, cy - r * 0.64],
      [cx - r * 0.32, cy - r * 0.18],
      [cx + r * 0.32, cy - r * 0.18],
      [cx, cy + r * 0.12],
      [cx - r * 0.26, cy + r * 0.46],
      [cx + r * 0.26, cy + r * 0.46],
      [cx, cy + r * 0.78],
    ];
    [[0, 1], [0, 2], [1, 2], [1, 3], [2, 3], [0, 3], [1, 4], [2, 5], [3, 4], [3, 5], [4, 5], [4, 6], [5, 6], [3, 6]]
      .forEach(([a, b]) => drawLn(nodes[a][0], nodes[a][1], nodes[b][0], nodes[b][1]));

    const iris = online ? "#35D6B0" : "#FFB703";
    [nodes[1], nodes[2]].forEach(([ex, ey]) => {
      c.fillStyle = "#141618";
      c.beginPath(); c.arc(ex, ey, 15, 0, Math.PI * 2); c.fill();
      c.fillStyle = iris;
      c.beginPath(); c.arc(ex, ey, 8.4, 0, Math.PI * 2); c.fill();
      c.fillStyle = "#fff";
      c.beginPath(); c.arc(ex, ey, 3.6, 0, Math.PI * 2); c.fill();
    });
    c.fillStyle = "#fff";
    nodes.forEach(([nx, ny]) => {
      c.beginPath(); c.arc(nx, ny, 4.6, 0, Math.PI * 2); c.fill();
    });
  }
  drawHeroFace(true);

  $("btnTogglePass")?.addEventListener("click", () => {
    const inp = $("authPass");
    inp.type = inp.type === "password" ? "text" : "password";
  });

  // ---- Navigation & App Shell State ----
  function updateShell() {
    const loggedOrGuest = Boolean(currentUser || sessionStorage.getItem("bai_guest") === "1");
    $("viewAuth").classList.toggle("hidden", loggedOrGuest);
    $("bottomNav").classList.toggle("hidden", !loggedOrGuest);
    $("mainScroll").classList.toggle("no-nav", !loggedOrGuest);
    $("subAppBar").classList.toggle("hidden", !loggedOrGuest || currentTab === 0);

    for (let i = 0; i <= 5; i++) {
      $(`tab${i}`).classList.toggle("hidden", !loggedOrGuest || currentTab !== i);
    }
    document.querySelectorAll("#bottomNav .nav-item").forEach((btn) => {
      btn.classList.toggle("active", Number(btn.dataset.tab) === currentTab);
    });

    $("homeUserTxt").textContent = currentUser ? currentUser.full_name : "Dùng thử Web";
    if (currentUser) {
      if (!$("fbName").value) $("fbName").value = currentUser.full_name || "";
      if (!$("fbContact").value) $("fbContact").value = currentUser.contact || "";
    }
    if (loggedOrGuest && currentTab === 1 && !camActive && !videoMode) {
      startCamera();
    }
  }

  window.__switchTab = (idx) => {
    currentTab = idx;
    $("mainScroll").scrollTop = 0;
    updateShell();
  };

  document.querySelectorAll("#bottomNav .nav-item").forEach((btn) => {
    btn.addEventListener("click", () => window.__switchTab(Number(btn.dataset.tab)));
  });

  // ---- Backend Health & Stats ----
  async function checkBackend() {
    const now = new Date();
    const t = `${String(now.getHours()).padStart(2, "0")}:${String(now.getMinutes()).padStart(2, "0")}`;
    try {
      const r = await fetch(`${API}/health`);
      if (!r.ok) throw new Error();
      const h = await r.json();
      $("homeDot").classList.add("on");
      $("homeBackendTxt").textContent = "Trạng thái · Đang kết nối";
      $("heroTitle").innerHTML = "SẴN<br />SÀNG";
      $("readyPct").textContent = "100";
      $("readyFill").style.width = "100%";
      $("homeUpdateLine").textContent = `Cập nhật lúc ${t} • Hệ thống AI hoạt động tốt (${h.gemini_model || "Gemini"})`;
      drawHeroFace(true);
    } catch (_) {
      $("homeDot").classList.remove("on");
      $("homeBackendTxt").textContent = "Trạng thái · Ngoại tuyến";
      $("heroTitle").innerHTML = "QUÉT<br />MẶT AI";
      $("readyPct").textContent = "65";
      $("readyFill").style.width = "65%";
      $("homeUpdateLine").textContent = `Cập nhật lúc ${t} • Chế độ cục bộ (Chờ Cloud AI)`;
      drawHeroFace(false);
    }

    try {
      const s = await fetch(`${API}/admin/stats`);
      if (s.ok) {
        const d = await s.json();
        $("homeCountStats").textContent = `${d.user_count}/100 tài khoản • ${d.feedback_count}/10 góp ý`;
      }
    } catch (_) {}
  }
  checkBackend();

  // ---- Auth ----
  $("authTabReg").addEventListener("click", () => {
    isRegister = true;
    $("authTabReg").classList.add("active");
    $("authTabLog").classList.remove("active");
    $("authNameWrap").classList.remove("hidden");
    $("authSubmit").textContent = "ĐĂNG KÝ & BẮT ĐẦU";
    showErr($("authErr"), "");
  });
  $("authTabLog").addEventListener("click", () => {
    isRegister = false;
    $("authTabLog").classList.add("active");
    $("authTabReg").classList.remove("active");
    $("authNameWrap").classList.add("hidden");
    $("authSubmit").textContent = "ĐĂNG NHẬP NGAY";
    showErr($("authErr"), "");
  });

  $("authForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const fullName = $("authName").value.trim();
    const contact = $("authContact").value.trim();
    const password = $("authPass").value;
    if (isRegister && fullName.length < 2) {
      showErr($("authErr"), "Vui lòng nhập họ và tên (tối thiểu 2 ký tự).");
      return;
    }
    $("authSubmit").disabled = true;
    showErr($("authErr"), "");
    try {
      const res = await fetch(`${API}${isRegister ? "/auth/register" : "/auth/login"}`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(
          isRegister ? { full_name: fullName, contact, password, source: "web_portal" } : { contact, password }
        ),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.detail || "Lỗi xác thực");
      currentUser = data.user;
      localStorage.setItem("behavioral_ai_web_user", JSON.stringify(currentUser));
      localStorage.setItem("behavioral_ai_web_token", data.token || "");
      currentTab = 0;
      updateShell();
      checkBackend();
    } catch (err) {
      showErr($("authErr"), err.message || "Không kết nối được máy chủ.");
    } finally {
      $("authSubmit").disabled = false;
    }
  });

  $("btnSkipAuth").addEventListener("click", () => {
    sessionStorage.setItem("bai_guest", "1");
    currentTab = 0;
    updateShell();
  });

  function openAccountOrAuth() {
    if (!currentUser) {
      sessionStorage.removeItem("bai_guest");
      updateShell();
      return;
    }
    if (confirm(`Đang đăng nhập: ${currentUser.full_name} (${currentUser.contact}).\nBạn muốn đăng xuất để đổi tài khoản?`)) {
      currentUser = null;
      localStorage.removeItem("behavioral_ai_web_user");
      localStorage.removeItem("behavioral_ai_web_token");
      sessionStorage.removeItem("bai_guest");
      updateShell();
    }
  }

  $("btnHomeAccount").addEventListener("click", openAccountOrAuth);
  $("chipUser").addEventListener("click", openAccountOrAuth);
  $("btnBarAccount").addEventListener("click", openAccountOrAuth);
  $("chipBackend").addEventListener("click", checkBackend);
  $("heroFaceBtn").addEventListener("click", () => window.__switchTab(1));
  $("btnBarScan").addEventListener("click", () => window.__switchTab(1));

  // ---- Modals ----
  ["btnHomeFeedback", "btnBarFeedback", "btnHomeFeedbackCard"].forEach((id) =>
    $(id).addEventListener("click", () => $("modalFeedback").classList.add("show"))
  );
  ["btnAuthStores", "chipStores", "btnHomeStoreCard"].forEach((id) =>
    $(id).addEventListener("click", () => $("modalStores").classList.add("show"))
  );

  // Feedback Stars & Submit
  let fbRating = 5;
  document.querySelectorAll("#fbStars .star-btn").forEach((b) => {
    b.addEventListener("click", () => {
      fbRating = Number(b.dataset.v);
      document.querySelectorAll("#fbStars .star-btn").forEach((s) => s.classList.toggle("on", Number(s.dataset.v) <= fbRating));
    });
  });

  $("fbForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    $("fbSubmit").disabled = true;
    showErr($("fbErr"), "");
    try {
      const res = await fetch(`${API}/feedback`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          user_name: $("fbName").value.trim(),
          contact: $("fbContact").value.trim() || "N/A",
          rating: fbRating,
          category: $("fbCat").value,
          comment: $("fbComment").value.trim(),
          source: "web_portal",
        }),
      });
      const d = await res.json();
      if (!res.ok) throw new Error(d.detail || "Gửi góp ý thất bại");
      $("fbComment").value = "";
      window.__closeModals();
      alert("Cảm ơn bạn! Góp ý đã được lưu về hệ thống Nhóm 05.");
      checkBackend();
    } catch (err) {
      showErr($("fbErr"), err.message || "Không kết nối được máy chủ.");
    } finally {
      $("fbSubmit").disabled = false;
    }
  });

  // ---- Question Editor ----
  $("btnEditQuestions").addEventListener("click", () => {
    const wrap = $("qEditInputs");
    wrap.innerHTML = "";
    questions.forEach((q, idx) => {
      const lbl = document.createElement("label");
      lbl.className = "inp-label";
      lbl.textContent = `Câu ${idx + 1}`;
      const inp = document.createElement("input");
      inp.className = "inp q-edit-val";
      inp.value = q;
      wrap.appendChild(lbl);
      wrap.appendChild(inp);
    });
    $("modalQuestions").classList.add("show");
  });

  $("btnSaveQuestions").addEventListener("click", () => {
    const vals = Array.from(document.querySelectorAll(".q-edit-val")).map((i) => i.value.trim()).filter(Boolean);
    if (vals.length) {
      questions = vals;
      localStorage.setItem("bai_web_questions", JSON.stringify(questions));
    }
    window.__closeModals();
  });

  // ---- Face Scanner + ECG Wave ----
  const scanVideo = $("scanVideo");
  const scanCanvas = $("scanCanvas");
  const sCtx = scanCanvas.getContext("2d");
  const ecgCanvas = $("ecgCanvas");
  const eCtx = ecgCanvas.getContext("2d");

  let camStream = null;
  let camActive = false;
  let videoMode = false;
  let faceMesh = null;
  let rafId = null;
  let headAligned = false;
  let truthScore = 90;
  let lastExpr = "BÌNH TĨNH · TRUNG THỰC";
  let ecgHistory = new Array(50).fill(90);
  let quizInterval = null;

  function drawEcg() {
    const w = ecgCanvas.width;
    const h = ecgCanvas.height;
    eCtx.clearRect(0, 0, w, h);
    eCtx.strokeStyle = "#2b2f35";
    eCtx.lineWidth = 1;
    eCtx.beginPath();
    eCtx.moveTo(0, h / 2);
    eCtx.lineTo(w, h / 2);
    eCtx.stroke();

    eCtx.strokeStyle = truthScore >= 70 ? "#35d6b0" : "#ff5d6c";
    eCtx.lineWidth = 2.2;
    eCtx.beginPath();
    ecgHistory.forEach((val, i) => {
      const x = (i / (ecgHistory.length - 1)) * w;
      const jitter = Math.sin(Date.now() * 0.015 + i) * (truthScore < 70 ? 11 : 4);
      const y = h - (val / 100) * (h - 16) - 8 + jitter;
      if (i === 0) eCtx.moveTo(x, y);
      else eCtx.lineTo(x, y);
    });
    eCtx.stroke();
    $("ecgBadge").textContent = `${truthScore >= 70 ? "TRUNG THỰC" : "CẢNH BÁO NÓI DỐI"} · ${truthScore}%`;
    $("ecgBadge").style.color = truthScore >= 70 ? "#35d6b0" : "#ff5d6c";
  }

  const FACE_OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109, 10];
  const LEFT_BROW = [70, 63, 105, 66, 107, 55, 65, 52, 53, 46];
  const RIGHT_BROW = [300, 293, 334, 296, 336, 285, 295, 282, 283, 276];
  const LEFT_EYE = [33, 7, 163, 144, 145, 153, 154, 155, 133, 173, 157, 158, 159, 160, 161, 246, 33];
  const RIGHT_EYE = [362, 382, 381, 380, 374, 373, 390, 249, 263, 466, 388, 387, 386, 385, 384, 398, 362];
  const LIPS_OUTER = [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291, 409, 270, 269, 267, 0, 37, 39, 40, 185, 61];
  const LIPS_INNER = [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308, 415, 310, 311, 312, 13, 82, 81, 80, 191, 78];
  const NOSE_BRIDGE = [168, 6, 197, 195, 5, 4, 1, 19, 94, 2];

  function drawOverlay(lm, auTag) {
    const w = scanCanvas.width;
    const h = scanCanvas.height;
    const mirror = !videoMode;
    const pt = (idx) => {
      const p = lm[idx];
      return p ? [(mirror ? 1 - p.x : p.x) * w, p.y * h] : null;
    };
    const strokePath = (indices, color, lw) => {
      sCtx.strokeStyle = color;
      sCtx.lineWidth = lw;
      sCtx.lineCap = "round";
      sCtx.lineJoin = "round";
      sCtx.beginPath();
      let started = false;
      indices.forEach((idx) => {
        const xy = pt(idx);
        if (!xy) return;
        if (!started) { sCtx.moveTo(xy[0], xy[1]); started = true; }
        else sCtx.lineTo(xy[0], xy[1]);
      });
      sCtx.stroke();
    };

    sCtx.clearRect(0, 0, w, h);

    // Corner Sci-Fi HUD Brackets (matching Flutter SciFiScannerOverlay)
    const bLen = Math.min(w, h) * 0.07;
    const pad = 16;
    const guideColor = headAligned ? "#35d6b0" : "#ff5d6c";
    sCtx.strokeStyle = guideColor;
    sCtx.lineWidth = 2.4;
    [[pad, pad, 1, 1], [w - pad, pad, -1, 1], [pad, h - pad, 1, -1], [w - pad, h - pad, -1, -1]].forEach(([bx, by, sx, sy]) => {
      sCtx.beginPath();
      sCtx.moveTo(bx, by + sy * bLen);
      sCtx.lineTo(bx, by);
      sCtx.lineTo(bx + sx * bLen, by);
      sCtx.stroke();
    });

    // Oval alignment guide + cardinal ticks (matching FaceAlignmentGuidePainter)
    const rx = w * 0.30;
    const ry = h * 0.31;
    sCtx.save();
    sCtx.strokeStyle = guideColor;
    sCtx.lineWidth = 3;
    sCtx.beginPath();
    sCtx.ellipse(w / 2, h / 2, rx, ry, 0, 0, Math.PI * 2);
    sCtx.stroke();
    // 4 cardinal ticks on the oval
    [[w / 2, h / 2 - ry - 6, w / 2, h / 2 - ry + 6],
     [w / 2, h / 2 + ry - 6, w / 2, h / 2 + ry + 6],
     [w / 2 - rx - 6, h / 2, w / 2 - rx + 6, h / 2],
     [w / 2 + rx - 6, h / 2, w / 2 + rx + 6, h / 2]].forEach(([x1, y1, x2, y2]) => {
      sCtx.beginPath(); sCtx.moveTo(x1, y1); sCtx.lineTo(x2, y2); sCtx.stroke();
    });
    sCtx.restore();

    if (!lm) return;

    // Subtle 478-point wireframe tessellation around eyes, brows & cheeks (matching Flutter FaceMesh mask)
    if (window.FACEMESH_TESSELATION) {
      sCtx.strokeStyle = "rgba(53, 214, 176, 0.22)";
      sCtx.lineWidth = 0.7;
      sCtx.beginPath();
      for (let i = 0; i < window.FACEMESH_TESSELATION.length; i++) {
        const [a, b] = window.FACEMESH_TESSELATION[i];
        const pa = pt(a);
        const pb = pt(b);
        if (pa && pb) {
          sCtx.moveTo(pa[0], pa[1]);
          sCtx.lineTo(pb[0], pb[1]);
        }
      }
      sCtx.stroke();
    }

    // 1. Face Oval contour
    strokePath(FACE_OVAL, "rgba(255, 255, 255, 0.65)", 1.5);
    // 2. Eyebrows
    strokePath(LEFT_BROW, "#65d9e8", 2.0);
    strokePath(RIGHT_BROW, "#65d9e8", 2.0);
    // 3. Eyes + Iris Crosshairs
    const eyeCol = headAligned ? "#35d6b0" : "#ff4d6d";
    strokePath(LEFT_EYE, eyeCol, 2.0);
    strokePath(RIGHT_EYE, eyeCol, 2.0);
    [468, 473].forEach((idx) => {
      const c = pt(idx);
      if (!c) return;
      sCtx.strokeStyle = "#ff4d6d";
      sCtx.lineWidth = 1.4;
      sCtx.beginPath(); sCtx.arc(c[0], c[1], 6, 0, Math.PI * 2); sCtx.stroke();
      sCtx.beginPath();
      sCtx.moveTo(c[0] - 9, c[1]); sCtx.lineTo(c[0] + 9, c[1]);
      sCtx.moveTo(c[0], c[1] - 9); sCtx.lineTo(c[0], c[1] + 9);
      sCtx.stroke();
      sCtx.fillStyle = "#ffffff";
      sCtx.beginPath(); sCtx.arc(c[0], c[1], 2.2, 0, Math.PI * 2); sCtx.fill();
    });

    // 4. Nose symmetry vertical axis + cyan tip
    strokePath(NOSE_BRIDGE, "rgba(255,255,255,0.75)", 1.5);
    const noseTip = pt(1);
    if (noseTip) {
      sCtx.fillStyle = "#65d9e8";
      sCtx.beginPath(); sCtx.arc(noseTip[0], noseTip[1], 3.2, 0, Math.PI * 2); sCtx.fill();
    }

    // 5. Lips + AU Tag
    const lipCol = truthScore < 70 ? "#ff4d6d" : "#8be9fd";
    strokePath(LIPS_OUTER, lipCol, 2.0);
    strokePath(LIPS_INNER, "rgba(139, 233, 253, 0.65)", 1.1);

    if (auTag && headAligned) {
      const chin = pt(17);
      if (chin) {
        sCtx.font = "900 11px sans-serif";
        const tw = sCtx.measureText(auTag).width + 12;
        sCtx.fillStyle = "rgba(0, 0, 0, 0.72)";
        sCtx.fillRect(chin[0] - tw / 2, chin[1] + 6, tw, 18);
        sCtx.fillStyle = lipCol;
        sCtx.textAlign = "center";
        sCtx.fillText(auTag, chin[0], chin[1] + 19);
      }
    }
  }

  function processLandmarks(lm) {
    if (!lm) {
      headAligned = false;
      $("camWarn").textContent = "ĐƯA KHUÔN MẶT VÀO KHUNG BẦU DỤC";
      $("camWarn").classList.add("show");
      drawOverlay(null);
      return;
    }
    const le = lm[33];
    const re = lm[263];
    const nose = lm[1];
    const lmC = lm[61];
    const rmC = lm[291];
    const ul = lm[13];
    const ll = lm[14];

    const dx = re.x - le.x;
    const dy = re.y - le.y;
    const roll = (Math.atan2(dy, dx) * 180) / Math.PI;
    const eyeSpan = Math.hypot(dx, dy) || 0.001;
    const centered = Math.abs(nose.x - 0.5) < 0.13 && Math.abs(nose.y - 0.5) < 0.14;
    const sized = eyeSpan > 0.12 && eyeSpan < 0.42;
    const straight = Math.abs(roll) <= 10;

    headAligned = centered && sized && straight;
    if (!headAligned) {
      $("camWarn").textContent = !straight
        ? "ĐẦU BỊ LỆCH! Giữ thẳng đầu trong khung hình"
        : "ĐƯA KHUÔN MẶT VÀO CHÍNH GIỮA KHUNG BẦU DỤC";
      $("camWarn").classList.add("show");
      drawOverlay(lm);
      return;
    }

    $("camWarn").classList.remove("show");
    const rad = (-roll * Math.PI) / 180;
    const cos = Math.cos(rad);
    const sin = Math.sin(rad);
    const rotY = (p) => (p.x - nose.x) * sin + (p.y - nose.y) * cos;

    const mouthH = Math.abs(ll.y - ul.y) / eyeSpan;
    const mouthW = Math.hypot(rmC.x - lmC.x, rmC.y - lmC.y) / eyeSpan;
    const asym = Math.abs(rotY(lmC) - rotY(rmC)) / eyeSpan;

    let t = 91;
    let label = "BÌNH TĨNH · TRUNG THỰC";
    let auTag = null;
    if (asym > 0.045 && mouthW > 0.68) {
      label = "NHẾCH MÉP / BẤT ĐỐI XỨNG (AU14)";
      auTag = "AU14: NHẾCH MÉP";
      t = 36;
    } else if (mouthW > 0.88 && mouthH < 0.09) {
      label = "CƯỜI GƯỢNG CĂNG THẲNG (AU20)";
      auTag = "AU20: CƯỜI GƯỢNG";
      t = 44;
    } else if (mouthH < 0.025 && mouthW < 0.64) {
      label = "MÍM CHẶT MÔI (AU24)";
      auTag = "AU24: MÍM MÔI";
      t = 52;
    }

    truthScore = Math.round(truthScore * 0.7 + t * 0.3);
    lastExpr = label;
    ecgHistory.push(truthScore);
    if (ecgHistory.length > 50) ecgHistory.shift();

    $("camVerdict").textContent = `${label} • TRUNG THỰC ${truthScore}%`;
    $("camVerdict").style.color = truthScore >= 70 ? "#35d6b0" : "#ffb4ab";
    $("scanSubtitle").textContent = `ĐÃ KHÓA KHUÔN MẶT · 478 ĐIỂM (Góc đầu ${roll.toFixed(1)}°)`;
    drawOverlay(lm, auTag);
    drawEcg();
  }

  function ensureFaceMesh() {
    if (faceMesh || !window.FaceMesh) return;
    faceMesh = new window.FaceMesh({
      locateFile: (f) => `https://cdn.jsdelivr.net/npm/@mediapipe/face_mesh/${f}`,
    });
    faceMesh.setOptions({ maxNumFaces: 1, refineLandmarks: true, minDetectionConfidence: 0.5, minTrackingConfidence: 0.5 });
    faceMesh.onResults((res) => processLandmarks((res.multiFaceLandmarks || [])[0] || null));
  }

  async function scanLoop() {
    if (!camActive && !videoMode) return;
    if (scanVideo.readyState >= 2) {
      scanCanvas.width = scanVideo.videoWidth || 480;
      scanCanvas.height = scanVideo.videoHeight || 640;
      if (faceMesh) await faceMesh.send({ image: scanVideo });
      else drawOverlay(null);
    }
    rafId = requestAnimationFrame(scanLoop);
  }

  async function startCamera() {
    stopScanner();
    try {
      camStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "user" }, audio: false });
      scanVideo.srcObject = camStream;
      scanVideo.classList.add("mirror");
      camActive = true;
      videoMode = false;
      $("btnToggleCam").textContent = "⏹ DỪNG QUÉT";
      $("btnToggleCam").className = "btn-full btn-red";
      $("scanSubtitle").textContent = "Đang bật mô hình 478 điểm…";
      ensureFaceMesh();
      scanLoop();
    } catch (e) {
      $("scanSubtitle").textContent = `Camera chưa cấp quyền hoặc không tìm thấy (${e.message})`;
    }
  }

  function stopScanner() {
    if (rafId) cancelAnimationFrame(rafId);
    if (quizInterval) clearInterval(quizInterval);
    if (camStream) {
      camStream.getTracks().forEach((t) => t.stop());
      camStream = null;
    }
    camActive = false;
    videoMode = false;
    scanVideo.srcObject = null;
    scanVideo.removeAttribute("src");
    $("btnToggleCam").textContent = "▶ BẮT ĐẦU QUÉT";
    $("btnToggleCam").className = "btn-full btn-cyan";
    $("quizBanner").classList.remove("show");
  }

  $("btnToggleCam").addEventListener("click", () => {
    if (camActive || videoMode) stopScanner();
    else startCamera();
  });

  $("scanVideoFile").addEventListener("change", (e) => {
    const f = e.target.files[0];
    if (!f) return;
    stopScanner();
    videoMode = true;
    scanVideo.classList.remove("mirror");
    scanVideo.src = URL.createObjectURL(f);
    scanVideo.loop = true;
    scanVideo.play();
    $("btnToggleCam").textContent = "⏹ DỪNG VIDEO";
    $("btnToggleCam").className = "btn-full btn-red";
    $("scanSubtitle").textContent = `Đang quét tự động video: ${f.name}`;
    ensureFaceMesh();
    scanLoop();
  });

  $("btnStartQuiz").addEventListener("click", () => {
    if (!headAligned) {
      alert("Vui lòng căn đầu thẳng vào giữa khung hình bầu dục trước khi quét 5 câu!");
      return;
    }
    let idx = 0;
    let sec = 3;
    let scores = [];
    let tilted = false;
    $("quizBanner").classList.add("show");
    $("quizStepTxt").textContent = `CÂU 1/${questions.length}`;
    $("quizTimeTxt").textContent = `${sec}s`;
    $("quizQText").textContent = questions[0];

    if (quizInterval) clearInterval(quizInterval);
    quizInterval = setInterval(() => {
      if (!headAligned) tilted = true;
      scores.push(truthScore);
      sec -= 1;
      if (sec <= 0) {
        idx += 1;
        if (idx >= questions.length) {
          clearInterval(quizInterval);
          $("quizBanner").classList.remove("show");
          const avg = Math.round(scores.reduce((a, b) => a + b, 0) / scores.length);
          const warn = tilted ? "\n⚠️ Cảnh báo: Trong lúc quét đầu có lúc bị lệch khung hình!" : "";
          alert(`HOÀN TẤT THẨM VẤN 5 CÂU\nĐiểm trung thực: ${avg}%\nBiểu cảm nổi bật: ${lastExpr}${warn}`);
          return;
        }
        sec = 3;
      }
      $("quizStepTxt").textContent = `CÂU ${idx + 1}/${questions.length}`;
      $("quizTimeTxt").textContent = `${sec}s`;
      $("quizQText").textContent = questions[idx];
    }, 1000);
  });

  // ---- Video Upload Analysis ----
  $("btnAnalyzeVid").addEventListener("click", async () => {
    const f = $("vidInput").files[0];
    if (!f) return alert("Chọn một file video trước.");
    $("btnAnalyzeVid").disabled = true;
    $("btnAnalyzeVid").textContent = "ĐANG PHÂN TÍCH…";
    try {
      const fd = new FormData();
      fd.append("file", f);
      const r = await fetch(`${API}/analyze/video`, { method: "POST", body: fd });
      const d = await r.json();
      if (!r.ok) throw new Error(d.detail || "Lỗi phân tích video");
      const box = $("vidResultBox");
      box.classList.remove("hidden");
      box.innerHTML = `<strong style="color:var(--cyan)">${d.profiler_verdict || "Hoàn tất"}</strong><br/>Độ tự tin: <b>${d.confidence_score ?? "--"}%</b> • Tin cậy: <b>${d.credibility_score ?? "--"}%</b><p style="color:var(--muted);margin-top:8px">${d.summary || ""}</p>`;
    } catch (e) {
      alert(e.message);
    } finally {
      $("btnAnalyzeVid").disabled = false;
      $("btnAnalyzeVid").textContent = "PHÂN TÍCH VIDEO NGAY";
    }
  });

  // ---- Audio Record & Upload ----
  let mediaRec = null;
  let audBlob = null;
  $("btnRecAudio").addEventListener("click", async () => {
    if (mediaRec && mediaRec.state === "recording") {
      mediaRec.stop();
      $("btnRecAudio").textContent = "🎙 GHI ÂM";
      return;
    }
    try {
      const st = await navigator.mediaDevices.getUserMedia({ audio: true });
      const chunks = [];
      mediaRec = new MediaRecorder(st);
      mediaRec.ondataavailable = (e) => chunks.push(e.data);
      mediaRec.onstop = () => {
        audBlob = new Blob(chunks, { type: "audio/webm" });
        $("audFileLabel").textContent = `Đã ghi âm (${Math.round(audBlob.size / 1024)} KB)`;
        st.getTracks().forEach((t) => t.stop());
      };
      mediaRec.start();
      $("btnRecAudio").textContent = "⏹ DỪNG GHI";
      $("audFileLabel").textContent = "Đang thu âm…";
    } catch (e) {
      alert(`Không mở được micro: ${e.message}`);
    }
  });
  $("audInput").addEventListener("change", (e) => {
    const f = e.target.files[0];
    if (f) {
      audBlob = f;
      $("audFileLabel").textContent = `Đã chọn: ${f.name}`;
    }
  });
  $("btnAnalyzeAud").addEventListener("click", async () => {
    if (!audBlob) return alert("Ghi âm hoặc chọn file âm thanh trước.");
    $("btnAnalyzeAud").disabled = true;
    try {
      const fd = new FormData();
      fd.append("file", audBlob, audBlob.name || "voice.webm");
      const r = await fetch(`${API}/analyze/audio?engine=auto`, { method: "POST", body: fd });
      const d = await r.json();
      if (!r.ok) throw new Error(d.detail || "Lỗi phân tích giọng nói");
      const box = $("audResultBox");
      box.classList.remove("hidden");
      box.innerHTML = `<strong style="color:var(--cyan)">${d.summary || "Phân tích giọng nói hoàn tất"}</strong><pre style="white-space:pre-wrap;color:var(--muted);font-size:12px;margin-top:6px">${JSON.stringify(d.top_emotions || d, null, 2)}</pre>`;
    } catch (e) {
      alert(e.message);
    } finally {
      $("btnAnalyzeAud").disabled = false;
    }
  });

  // ---- Evidence Vault SHA-256 ----
  let vault = JSON.parse(localStorage.getItem("bai_web_vault") || "[]");
  function renderVault() {
    const list = $("vaultList");
    if (!vault.length) {
      list.innerHTML = `<div class="card" style="color:var(--muted);font-size:12.5px;text-align:center">Kho lưu đang trống. Tải file hoặc lưu phiên Quét mặt để băm SHA-256.</div>`;
      return;
    }
    list.innerHTML = vault
      .map(
        (v) =>
          `<div class="card"><div style="font-weight:700;font-size:13px">${v.name}</div><div style="color:var(--muted);font-size:11px;margin:3px 0">${v.time}</div><code style="font-size:10.5px;color:var(--cyan);word-break:break-all">SHA-256: ${v.sha256}</code></div>`
      )
      .join("");
  }
  renderVault();

  async function sha256Hex(buffer) {
    const hash = await crypto.subtle.digest("SHA-256", buffer);
    return Array.from(new Uint8Array(hash))
      .map((b) => b.toString(16).padStart(2, "0"))
      .join("");
  }

  $("vaultFileInput").addEventListener("change", async (e) => {
    const f = e.target.files[0];
    if (!f) return;
    const hex = await sha256Hex(await f.arrayBuffer());
    vault.unshift({ name: f.name, time: new Date().toLocaleString("vi-VN"), sha256: hex });
    localStorage.setItem("bai_web_vault", JSON.stringify(vault));
    renderVault();
  });

  $("btnSaveScanVault").addEventListener("click", async () => {
    const payload = `Phiên Quét Mặt AI | Trung thực ${truthScore}% | ${lastExpr} | ${new Date().toISOString()}`;
    const hex = await sha256Hex(new TextEncoder().encode(payload));
    vault.unshift({ name: payload, time: new Date().toLocaleString("vi-VN"), sha256: hex });
    localStorage.setItem("bai_web_vault", JSON.stringify(vault));
    renderVault();
    alert("Đã lưu biên bản quét + mã SHA-256 vào Kho chứng cứ!");
  });

  // ---- AI Chat ----
  async function askAi(msg) {
    const text = (msg || $("chatInp").value).trim();
    if (!text) return;
    $("chatInp").value = "";
    const log = $("chatLog");
    log.innerHTML += `<div class="bubble u"></div>`;
    log.lastElementChild.textContent = text;
    log.innerHTML += `<div class="bubble ai">Đang phân tích…</div>`;
    const replyEl = log.lastElementChild;
    log.scrollTop = log.scrollHeight;
    try {
      const r = await fetch(`${API}/ai/chat`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ message: text }),
      });
      const d = await r.json();
      replyEl.textContent = r.ok ? d.answer : d.detail || "Lỗi AI";
    } catch (e) {
      replyEl.textContent = `Lỗi kết nối AI: ${e.message}`;
    }
    log.scrollTop = log.scrollHeight;
  }
  $("btnSendChat").addEventListener("click", () => askAi());
  $("chatInp").addEventListener("keydown", (e) => e.key === "Enter" && askAi());
  document.querySelectorAll(".ai-prompt").forEach((b) => b.addEventListener("click", () => askAi(b.textContent)));

  drawEcg();
  updateShell();
})();
