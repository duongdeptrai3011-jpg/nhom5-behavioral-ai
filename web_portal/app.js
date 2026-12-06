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
  $("stApkpure").href = stores.apkpure || "https://apkpure.com/p/com.nhom5.behavioralai";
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
  let truthScore = 88.0;
  let stressLevel = 0.14;
  let lastExpr = "TRUNG TÍNH / BÌNH TĨNH";
  let waveSamples = new Array(56).fill(0);
  let waveTick = 0;
  let quizInterval = null;
  let lastLandmarks = null;
  let lastState = null;
  let prevGazeH = null, prevGazeV = null, prevYaw = null, prevMar = null, prevBrow = null;
  let prevEyeClosed = false;

  function hudAccentColor() {
    if (truthScore < 52) return "#ff4d6d";
    if (truthScore < 72) return "#ffb703";
    return "#35d6b0";
  }

  // Exact _startPolygraphWaveLoop + _PolygraphWavePainter from Flutter (75ms QRS spikes)
  setInterval(() => {
    waveTick += 1;
    const phase = waveTick % 16;
    const active = (camActive || videoMode) && lastLandmarks;
    const amp = active ? (0.25 + stressLevel * 0.72) : 0.14;
    let val = 0;
    if (phase === 5) val = amp * 0.95;
    else if (phase === 6) val = -amp * 0.55;
    else if (phase === 7) val = amp * 0.28;
    else val = Math.sin(waveTick * 0.55) * (0.04 + stressLevel * 0.18);

    if (active) stressLevel = Math.max(0.10, Math.min(0.98, stressLevel * 0.985));
    waveSamples.shift();
    waveSamples.push(val);
    if (currentTab === 1) drawEcg();
  }, 75);

  function drawEcg() {
    const w = ecgCanvas.width;
    const h = ecgCanvas.height;
    const col = hudAccentColor();
    eCtx.clearRect(0, 0, w, h);

    // Oscilloscope grid
    eCtx.strokeStyle = col === "#ff4d6d" ? "rgba(255,77,109,0.12)" : col === "#ffb703" ? "rgba(255,183,3,0.12)" : "rgba(53,214,176,0.12)";
    eCtx.lineWidth = 0.8;
    for (let y = 12; y < h; y += 14) {
      eCtx.beginPath(); eCtx.moveTo(0, y); eCtx.lineTo(w, y); eCtx.stroke();
    }
    for (let x = 18; x < w; x += 22) {
      eCtx.beginPath(); eCtx.moveTo(x, 0); eCtx.lineTo(x, h); eCtx.stroke();
    }

    const midY = h * 0.52;
    const stepX = w / (waveSamples.length - 1);
    const buildPath = () => {
      eCtx.beginPath();
      waveSamples.forEach((v, i) => {
        const x = i * stepX;
        const clamped = Math.max(-1, Math.min(1, v));
        const y = Math.max(4, Math.min(h - 4, midY - clamped * (h * 0.42)));
        if (i === 0) eCtx.moveTo(x, y); else eCtx.lineTo(x, y);
      });
    };

    // Glow pass
    eCtx.save();
    eCtx.strokeStyle = col;
    eCtx.globalAlpha = 0.35;
    eCtx.lineWidth = 5;
    eCtx.lineCap = "round";
    eCtx.shadowColor = col;
    eCtx.shadowBlur = 8;
    buildPath();
    eCtx.stroke();
    eCtx.restore();

    // Core sharp line
    eCtx.strokeStyle = col;
    eCtx.lineWidth = 2;
    eCtx.lineCap = "round";
    buildPath();
    eCtx.stroke();

    // Live white tip dot
    const lastV = Math.max(-1, Math.min(1, waveSamples[waveSamples.length - 1]));
    const lastY = Math.max(4, Math.min(h - 4, midY - lastV * (h * 0.42)));
    eCtx.fillStyle = "#ffffff";
    eCtx.beginPath(); eCtx.arc(w - 3, lastY, 3.4, 0, Math.PI * 2); eCtx.fill();

    const pct = Math.round(truthScore);
    const badge = $("ecgBadge");
    if (badge) {
      badge.textContent = pct < 52
        ? `CẢNH BÁO NÓI DỐI · ${pct}%`
        : pct < 72
        ? `NGHI NGỜ · ${pct}%`
        : `TRUNG THỰC · ${pct}%`;
      badge.style.color = col;
      badge.style.background = col === "#ff4d6d" ? "rgba(255,77,109,0.16)" : col === "#ffb703" ? "rgba(255,183,3,0.16)" : "rgba(53,214,176,0.16)";
    }
    if ($("ecgCard")) $("ecgCard").style.borderColor = `${col}59`;
    if ($("ecgWaveBox")) $("ecgWaveBox").style.borderColor = `${col}59`;
    if ($("ecgBarFill")) {
      $("ecgBarFill").style.width = `${pct}%`;
      $("ecgBarFill").style.background = col;
    }
  }

  const FACE_OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109, 10];
  const LEFT_BROW = [70, 63, 105, 66, 107, 55, 65, 52, 53, 46];
  const RIGHT_BROW = [300, 293, 334, 296, 336, 285, 295, 282, 283, 276];
  const LEFT_EYE = [33, 7, 163, 144, 145, 153, 154, 155, 133, 173, 157, 158, 159, 160, 161, 246, 33];
  const RIGHT_EYE = [362, 382, 381, 380, 374, 373, 390, 249, 263, 466, 388, 387, 386, 385, 384, 398, 362];
  const LIPS_OUTER = [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291, 409, 270, 269, 267, 0, 37, 39, 40, 185, 61];
  const LIPS_INNER = [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308, 415, 310, 311, 312, 13, 82, 81, 80, 191, 78];
  const NOSE_BRIDGE = [168, 6, 197, 195, 5, 4, 1, 19, 94, 2];

  // Exact Set<int> faceMeshIrisRefinedEyeLandmarkIndices from mediapipe_face_mesh 3.2.2
  const REFINED_EYE_SET = new Set([
    33,7,163,144,145,153,154,155,133,246,161,160,159,158,157,173,130,25,110,24,23,22,26,112,243,
    247,30,29,27,28,56,190,226,31,228,229,230,231,232,233,244,113,225,224,223,222,221,189,35,124,
    46,53,52,65,143,111,117,118,119,120,121,128,245,156,70,63,105,66,107,55,193,263,249,390,373,
    374,380,381,382,362,466,388,387,386,385,384,398,359,255,339,254,253,252,256,341,463,467,260,
    259,257,258,286,414,446,261,448,449,450,451,452,453,464,342,445,444,443,442,441,413,265,353,
    276,283,282,295,372,340,346,347,348,349,350,357,465,383,300,293,334,296,336,285,417
  ]);

  let scanBusy = false;

  function syncScanCanvasSize() {
    const box = scanCanvas.parentElement;
    if (!box) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const targetW = Math.max(300, Math.round(box.clientWidth * dpr));
    const targetH = Math.max(360, Math.round(box.clientHeight * dpr));
    if (scanCanvas.width !== targetW || scanCanvas.height !== targetH) {
      scanCanvas.width = targetW;
      scanCanvas.height = targetH;
    }
  }

  // Exact object-fit: cover mapping from normalized (0..1) video coords -> canvas pixel coords
  function getCoverTransform(w, h) {
    const vw = scanVideo.videoWidth || w;
    const vh = scanVideo.videoHeight || h;
    const scale = Math.max(w / vw, h / vh);
    const drawW = vw * scale;
    const drawH = vh * scale;
    return { drawW, drawH, offX: (w - drawW) / 2, offY: (h - drawH) / 2 };
  }

  function mapLandmark(p, w, h, tr, mirror) {
    if (!p) return null;
    const nx = mirror ? (1 - p.x) : p.x;
    return [tr.offX + nx * tr.drawW, tr.offY + p.y * tr.drawH];
  }

  function drawOverlay(lm, auTag) {
    syncScanCanvasSize();
    const w = scanCanvas.width;
    const h = scanCanvas.height;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const mirror = !videoMode;
    const tr = getCoverTransform(w, h);

    const pt = (idx) => (lm && lm[idx] ? mapLandmark(lm[idx], w, h, tr, mirror) : null);
    const strokePath = (indices, color, lw) => {
      sCtx.strokeStyle = color;
      sCtx.lineWidth = lw * dpr;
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

    const cx = w * 0.50;
    const cy = h * 0.47;
    const rx = w * 0.32;
    const ry = h * 0.31;

    // 1. Dark vignette outside oval (FaceAlignmentGuidePainter lines 813-820)
    sCtx.save();
    sCtx.fillStyle = `rgba(0, 0, 0, ${headAligned ? 0.24 : 0.46})`;
    sCtx.beginPath();
    sCtx.rect(0, 0, w, h);
    sCtx.ellipse(cx, cy, rx, ry, 0, 0, Math.PI * 2, true);
    sCtx.fill("evenodd");
    sCtx.restore();

    // 2. Oval alignment guide + cardinal ticks
    const ringColor = headAligned ? "#35d6b0" : (lm ? "#ff4d6d" : "#ffb703");
    sCtx.save();
    sCtx.strokeStyle = ringColor;
    sCtx.lineWidth = (headAligned ? 2.2 : 3.0) * dpr;
    sCtx.beginPath();
    sCtx.ellipse(cx, cy, rx, ry, 0, 0, Math.PI * 2);
    sCtx.stroke();
    [[cx, cy - ry - 6 * dpr, cx, cy - ry + 8 * dpr],
     [cx, cy + ry - 8 * dpr, cx, cy + ry + 6 * dpr],
     [cx - rx - 6 * dpr, cy, cx - rx + 8 * dpr, cy],
     [cx + rx - 8 * dpr, cy, cx + rx + 6 * dpr, cy]].forEach(([x1, y1, x2, y2]) => {
      sCtx.beginPath(); sCtx.moveTo(x1, y1); sCtx.lineTo(x2, y2); sCtx.stroke();
    });
    sCtx.restore();

    // 3. Sci-Fi HUD Corner Brackets + Animated Laser Beam (SciFiScannerOverlay)
    const hudColor = !headAligned || truthScore < 55 ? "#ff4d6d" : (quizInterval ? "#ffb703" : "#35d6b0");
    const pad = 16 * dpr;
    const bLen = 26 * dpr;
    sCtx.strokeStyle = hudColor;
    sCtx.lineWidth = 2.2 * dpr;
    [[pad, pad, 1, 1], [w - pad, pad, -1, 1], [pad, h - pad, 1, -1], [w - pad, h - pad, -1, -1]].forEach(([bx, by, sx, sy]) => {
      sCtx.beginPath();
      sCtx.moveTo(bx, by + sy * bLen);
      sCtx.lineTo(bx, by);
      sCtx.lineTo(bx + sx * bLen, by);
      sCtx.stroke();
    });

    const beamProgress = (Date.now() % 2400) / 2400;
    const beamY = pad + (h - pad * 2) * beamProgress;
    const beamGrd = sCtx.createLinearGradient(0, beamY - 14 * dpr, 0, beamY + 14 * dpr);
    beamGrd.addColorStop(0, "rgba(53,214,176,0)");
    beamGrd.addColorStop(0.5, truthScore < 55 ? "rgba(255,77,109,0.25)" : "rgba(53,214,176,0.25)");
    beamGrd.addColorStop(1, "rgba(53,214,176,0)");
    sCtx.fillStyle = beamGrd;
    sCtx.fillRect(pad, beamY - 14 * dpr, w - pad * 2, 28 * dpr);
    sCtx.strokeStyle = hudColor;
    sCtx.lineWidth = 1.6 * dpr;
    sCtx.beginPath(); sCtx.moveTo(pad, beamY); sCtx.lineTo(w - pad, beamY); sCtx.stroke();

    if (!lm || lm.length < 468) return;

    // 4. Exact Flutter FaceMeshPainter.fromInference(..., drawDots: true):
    // (a) 468 subtle cyan dots across entire face
    sCtx.fillStyle = "rgba(101, 217, 232, 0.48)";
    for (let i = 0; i < Math.min(lm.length, 468); i++) {
      const p = pt(i);
      if (!p) continue;
      sCtx.beginPath();
      sCtx.arc(p[0], p[1], 1.15 * dpr, 0, Math.PI * 2);
      sCtx.fill();
    }

    // (b) Exact Eye & Eyebrow SPIDER WEB ("nhện") matching refinedEyeColor #35D6B0
    const tess = window.FACEMESH_TESSELATION;
    if (tess && tess.length) {
      sCtx.strokeStyle = "#35d6b0";
      sCtx.lineWidth = 0.85 * dpr;
      sCtx.beginPath();
      for (let i = 0; i < tess.length; i++) {
        const a = tess[i][0];
        const b = tess[i][1];
        if (!REFINED_EYE_SET.has(a) || !REFINED_EYE_SET.has(b)) continue;
        const pa = pt(a);
        const pb = pt(b);
        if (pa && pb) {
          sCtx.moveTo(pa[0], pa[1]);
          sCtx.lineTo(pb[0], pb[1]);
        }
      }
      sCtx.stroke();
    }

    const st = lastState || {};
    const drawTag = (pos, text, col) => {
      if (!pos || !text) return;
      sCtx.font = `900 ${Math.round(9.5 * dpr)}px sans-serif`;
      const tw = sCtx.measureText(text).width + 10 * dpr;
      const th = 15 * dpr;
      sCtx.fillStyle = "rgba(0, 0, 0, 0.68)";
      sCtx.fillRect(pos[0] - tw / 2, pos[1], tw, th);
      sCtx.fillStyle = col;
      sCtx.textAlign = "center";
      sCtx.fillText(text, pos[0], pos[1] + 11.5 * dpr);
    };

    // 5. Exact DetailedExpressionMeshPainter contours & AU tags
    strokePath(FACE_OVAL, "rgba(255, 255, 255, 0.58)", 1.4);

    const browCol = st.isBrowFurrowed ? "#ff4d6d" : st.isBrowRaised ? "#ffb703" : "#65d9e8";
    strokePath(LEFT_BROW, browCol, (st.isBrowFurrowed || st.isBrowRaised) ? 2.3 : 1.7);
    strokePath(RIGHT_BROW, browCol, (st.isBrowFurrowed || st.isBrowRaised) ? 2.3 : 1.7);
    if (st.isBrowFurrowed || st.isBrowRaised) {
      const browTop = pt(9);
      if (browTop) drawTag([browTop[0], browTop[1] - 20 * dpr], st.isBrowFurrowed ? "AU4: CĂNG MÀY" : "AU1+2: NHƯỚN MÀY", browCol);
    }

    const eyeCol = (st.isBlinking || st.isGazeAway) ? "#ff4d6d" : "#35d6b0";
    strokePath(LEFT_EYE, eyeCol, 1.9);
    strokePath(RIGHT_EYE, eyeCol, 1.9);

    [468, 473].forEach((idx) => {
      const c = pt(idx);
      if (!c) return;
      sCtx.strokeStyle = eyeCol;
      sCtx.lineWidth = 1.3 * dpr;
      sCtx.beginPath(); sCtx.arc(c[0], c[1], 5.5 * dpr, 0, Math.PI * 2); sCtx.stroke();
      sCtx.beginPath();
      sCtx.moveTo(c[0] - 8 * dpr, c[1]); sCtx.lineTo(c[0] + 8 * dpr, c[1]);
      sCtx.moveTo(c[0], c[1] - 8 * dpr); sCtx.lineTo(c[0], c[1] + 8 * dpr);
      sCtx.stroke();
      sCtx.fillStyle = "#ffffff";
      sCtx.beginPath(); sCtx.arc(c[0], c[1], 2.0 * dpr, 0, Math.PI * 2); sCtx.fill();
    });

    strokePath(NOSE_BRIDGE, "rgba(255,255,255,0.72)", 1.4);
    const noseTip = pt(1);
    if (noseTip) {
      sCtx.fillStyle = "#65d9e8";
      sCtx.beginPath(); sCtx.arc(noseTip[0], noseTip[1], 3.0 * dpr, 0, Math.PI * 2); sCtx.fill();
    }

    const lipCol = (st.isForcedSmile || st.isLipPressed || st.isAsymmetric)
      ? "#ff4d6d"
      : st.isSmiling
      ? "#35d6b0"
      : st.isMouthOpen
      ? "#ffb703"
      : "#8be9fd";
    strokePath(LIPS_OUTER, lipCol, (st.isForcedSmile || st.isSmiling || st.isMouthOpen || st.isLipPressed) ? 2.2 : 1.5);
    strokePath(LIPS_INNER, lipCol, 1.1);

    if (st.mouthTag && headAligned) {
      const chin = pt(17);
      if (chin) drawTag([chin[0], chin[1] + 8 * dpr], st.mouthTag, lipCol);
    }
  }

  function processLandmarks(lm) {
    lastLandmarks = lm;
    if (!lm) {
      headAligned = false;
      lastState = null;
      $("camWarn").textContent = "ĐƯA KHUÔN MẶT VÀO KHUNG BẦU DỤC";
      $("camWarn").classList.add("show");
      return;
    }
    syncScanCanvasSize();
    const w = scanCanvas.width;
    const h = scanCanvas.height;
    const tr = getCoverTransform(w, h);
    const mirror = !videoMode;

    const lePx = mapLandmark(lm[33], w, h, tr, mirror);
    const rePx = mapLandmark(lm[263], w, h, tr, mirror);
    const nosePx = mapLandmark(lm[1], w, h, tr, mirror);

    const rawDx = lm[263].x - lm[33].x;
    const rawDy = lm[263].y - lm[33].y;
    const trueRoll = (Math.atan2(rawDy, rawDx) * 180) / Math.PI;

    const eyeSpanVis = Math.hypot(rePx[0] - lePx[0], rePx[1] - lePx[1]) / w;
    const centered = Math.abs(nosePx[0] / w - 0.50) < 0.16 && Math.abs(nosePx[1] / h - 0.47) < 0.16;
    const sized = eyeSpanVis > 0.12 && eyeSpanVis < 0.52;
    const straight = Math.abs(trueRoll) <= 10;

    headAligned = videoMode ? true : (centered && sized && straight);
    if (!headAligned) {
      lastState = null;
      $("camWarn").textContent = !straight
        ? "ĐẦU BỊ LỆCH! Giữ thẳng đầu trong khung hình"
        : "ĐƯA KHUÔN MẶT VÀO CHÍNH GIỮA KHUNG BẦU DỤC";
      $("camWarn").classList.add("show");
      $("scanSubtitle").textContent = "Căn chỉnh đầu thẳng vào khung bầu dục";
      return;
    }

    $("camWarn").classList.remove("show");

    // ---- Exact port of FacialExpressionService.analyze() ----
    const eyeDist = Math.hypot(rawDx, rawDy) || 0.0001;
    const eyeMidX = (lm[33].x + lm[263].x) / 2;
    const eyeMidY = (lm[33].y + lm[263].y) / 2;
    const rollRad = Math.atan2(rawDy, rawDx);
    const cosR = Math.cos(-rollRad);
    const sinR = Math.sin(-rollRad);
    const upright = (idx) => {
      const dx = lm[idx].x - eyeMidX;
      const dy = lm[idx].y - eyeMidY;
      return { x: eyeMidX + dx * cosR - dy * sinR, y: eyeMidY + dx * sinR + dy * cosR };
    };
    const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);

    const leftEyeV = dist(upright(159), upright(145));
    const leftEyeH = dist(upright(33), upright(133));
    const rightEyeV = dist(upright(386), upright(374));
    const rightEyeH = dist(upright(362), upright(263));
    const avgEar = ((leftEyeH > 0 ? leftEyeV / leftEyeH : 0.28) + (rightEyeH > 0 ? rightEyeV / rightEyeH : 0.28)) / 2;
    const isBlinking = avgEar < 0.18;
    const blinkedNow = isBlinking && !prevEyeClosed;
    prevEyeClosed = isBlinking;

    const mouthLeft = upright(61);
    const mouthRight = upright(291);
    const mouthTop = upright(13);
    const mouthBottom = upright(14);
    const lipOuterTop = upright(0);
    const lipOuterBottom = upright(17);

    const mouthWidth = dist(mouthLeft, mouthRight);
    const mouthInnerHeight = dist(mouthTop, mouthBottom);
    const lipThickness = dist(lipOuterTop, lipOuterBottom) / eyeDist;
    const mar = mouthWidth > 0 ? mouthInnerHeight / mouthWidth : 0;
    const isMouthOpen = mar > 0.36;

    const smileWidthRatio = mouthWidth / eyeDist;
    const mouthCenterY = (mouthTop.y + mouthBottom.y) / 2;
    const cornerAvgY = (mouthLeft.y + mouthRight.y) / 2;
    const upwardTilt = (mouthCenterY - cornerAvgY) / eyeDist;
    const cornerDiffY = Math.abs(mouthLeft.y - mouthRight.y) / eyeDist;

    const isAsymmetric = cornerDiffY > 0.048 && smileWidthRatio > 0.45;
    const isLipPressed = lipThickness < 0.092 && !isMouthOpen && smileWidthRatio < 0.54;

    const browInnerDist = dist(upright(55), upright(285)) / eyeDist;
    const isBrowFurrowed = browInnerDist < 0.295;

    const leftBrowDist = (upright(159).y - upright(105).y) / eyeDist;
    const rightBrowDist = (upright(386).y - upright(334).y) / eyeDist;
    const avgBrowHeight = (leftBrowDist + rightBrowDist) / 2;
    const isBrowRaised = avgBrowHeight > 0.31;

    const isWideMouth = smileWidthRatio > 0.53;
    const isTeethClenchedOrWideEyes =
      (smileWidthRatio > 0.57 && avgEar > 0.245) ||
      (isWideMouth && mar > 0.14 && avgEar > 0.255) ||
      (isWideMouth && upwardTilt < 0.012);
    const isForcedSmile = isWideMouth && (isTeethClenchedOrWideEyes || isBrowFurrowed || isBrowRaised);
    const isSmiling = isWideMouth && !isForcedSmile && upwardTilt >= 0.012;

    let primary = "TRUNG TÍNH / BÌNH TĨNH";
    if (isForcedSmile) primary = "CƯỜI GƯỢNG / NHE RĂNG CĂNG THẲNG";
    else if (isBrowFurrowed && isLipPressed) primary = "CĂNG THẲNG / MÍM MÔI CHE GIẤU";
    else if (isBrowFurrowed) primary = "NHÍU MÀY / CĂNG THẲNG (AU4)";
    else if (isAsymmetric) primary = "NHẾCH MÉP / BẤT ĐỐI XỨNG (AU14)";
    else if (isLipPressed) primary = "MÍM CHẶT MÔI / KÌM NÉN (AU24)";
    else if (isBrowRaised && isMouthOpen) primary = "GIẬT MÌNH / NGẠC NHIÊN CAO";
    else if (isBrowRaised) primary = "NHƯỚN MÀY / CẢNH GIÁC (AU1+2)";
    else if (isSmiling) primary = "MỈM CƯỜI TỰ NHIÊN (DUCHENNE)";
    else if (isMouthOpen) primary = "MỞ MIỆNG / ĐANG TRẢ LỜI";

    let mouthTag = null;
    if (isForcedSmile) mouthTag = "AU20: CƯỜI GƯỢNG";
    else if (isAsymmetric) mouthTag = "AU14: NHẾCH MÉP";
    else if (isLipPressed) mouthTag = "AU24: MÍM MÔI";
    else if (isSmiling) mouthTag = "AU12: CƯỜI TỰ NHIÊN";
    else if (isMouthOpen) mouthTag = "AU25: MỞ MIỆNG";

    // ---- Gaze Tracking & Micro-jitter (GazeTrackingService + _truthScore) ----
    const irisL = lm[468] || lm[159];
    const irisR = lm[473] || lm[386];
    const hLeft = Math.max(0, Math.min(1, (irisL.x - Math.min(lm[33].x, lm[133].x)) / (Math.abs(lm[133].x - lm[33].x) || 0.01)));
    const hRight = Math.max(0, Math.min(1, (irisR.x - Math.min(lm[362].x, lm[263].x)) / (Math.abs(lm[263].x - lm[362].x) || 0.01)));
    const gazeH = (hLeft + hRight) / 2;
    const vLeft = Math.max(0, Math.min(1, (irisL.y - Math.min(lm[159].y, lm[145].y)) / (Math.abs(lm[145].y - lm[159].y) || 0.01)));
    const vRight = Math.max(0, Math.min(1, (irisR.y - Math.min(lm[386].y, lm[374].y)) / (Math.abs(lm[374].y - lm[386].y) || 0.01)));
    const gazeV = (vLeft + vRight) / 2;

    const leftSide = Math.abs(lm[1].x - lm[234].x);
    const rightSide = Math.abs(lm[454].x - lm[1].x);
    const yaw = (rightSide - leftSide) / ((leftSide + rightSide) || 0.01);

    const dGaze = (prevGazeH === null ? 0 : Math.abs(gazeH - prevGazeH)) + (prevGazeV === null ? 0 : Math.abs(gazeV - prevGazeV));
    const dYaw = prevYaw === null ? 0 : Math.abs(yaw - prevYaw);
    const dMar = prevMar === null ? 0 : Math.abs(mar - prevMar);
    const dBrow = prevBrow === null ? 0 : Math.abs(avgBrowHeight - prevBrow);
    prevGazeH = gazeH; prevGazeV = gazeV; prevYaw = yaw; prevMar = mar; prevBrow = avgBrowHeight;

    const isGazeAway = gazeH < 0.38 || gazeH > 0.62 || gazeV < 0.25 || gazeV > 0.72 || dGaze > 0.04;
    const isHeadTurned = Math.abs(yaw) > 0.14 || Math.abs(trueRoll) > 7.5 || dYaw > 0.025;
    const isTense = isBrowFurrowed || isBrowRaised || isForcedSmile || isLipPressed || isAsymmetric || isMouthOpen || mar > 0.14 || dMar > 0.045 || dBrow > 0.016;

    let instantStress = 0.10;
    if (blinkedNow) instantStress += 0.40;
    if (isGazeAway) instantStress += 0.48;
    if (isHeadTurned) instantStress += 0.42;
    if (isTense) instantStress += 0.40;
    instantStress = Math.max(0.10, Math.min(0.98, instantStress));

    const alpha = instantStress > stressLevel ? 0.42 : 0.10;
    stressLevel = Math.max(0.10, Math.min(0.98, stressLevel * (1 - alpha) + instantStress * alpha));
    const targetTruth = Math.max(16, Math.min(94, 95 - stressLevel * 82));
    truthScore = Math.max(16, Math.min(94, truthScore * 0.68 + targetTruth * 0.32));

    lastExpr = primary;
    lastState = {
      isMouthOpen, isSmiling, isForcedSmile, isLipPressed, isAsymmetric,
      isBrowFurrowed, isBrowRaised, isBlinking, isGazeAway, mouthTag,
    };

    const col = hudAccentColor();
    const verdictEl = $("camVerdict");
    verdictEl.textContent = `${primary}  •  TRUNG THỰC ${Math.round(truthScore)}%`;
    verdictEl.style.color = col;
    verdictEl.style.borderColor = `${col}88`;
    $("scanSubtitle").textContent = `ĐÃ KHÓA KHUÔN MẶT · 478 ĐIỂM (Góc đầu ${trueRoll.toFixed(1)}°)`;
  }

  function ensureFaceMesh() {
    if (faceMesh || !window.FaceMesh) return;
    faceMesh = new window.FaceMesh({
      locateFile: (f) => `https://cdn.jsdelivr.net/npm/@mediapipe/face_mesh/${f}`,
    });
    faceMesh.setOptions({ maxNumFaces: 1, refineLandmarks: true, minDetectionConfidence: 0.5, minTrackingConfidence: 0.5 });
    faceMesh.onResults((res) => processLandmarks((res.multiFaceLandmarks || [])[0] || null));
  }

  function scanLoop() {
    if (!camActive && !videoMode) return;
    drawOverlay(lastLandmarks, null);
    if (scanVideo.readyState >= 2 && faceMesh && !scanBusy) {
      scanBusy = true;
      faceMesh.send({ image: scanVideo }).catch(() => {}).finally(() => { scanBusy = false; });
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
      $("btnToggleCam").textContent = "DỪNG QUÉT";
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
    lastLandmarks = null;
    lastState = null;
    scanBusy = false;
    scanVideo.srcObject = null;
    scanVideo.removeAttribute("src");
    $("btnToggleCam").textContent = "BẮT ĐẦU QUÉT";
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
    $("btnToggleCam").textContent = "DỪNG VIDEO";
    $("btnToggleCam").className = "btn-full btn-red";
    $("scanSubtitle").textContent = `Đang quét tự động video: ${f.name}`;
    ensureFaceMesh();
    scanLoop();
  });

  // ---- Exact Flutter 5-Axis BehavioralRadarChart (Spider Chart) ----
  function drawRadarChart(canvasEl, metrics, accent) {
    if (!canvasEl) return;
    const c = canvasEl.getContext("2d");
    const w = canvasEl.width;
    const h = canvasEl.height;
    const cx = w / 2;
    const cy = h / 2;
    const radius = Math.min(w, h) / 2 - 48;
    const entries = Object.entries(metrics);
    const n = entries.length;
    c.clearRect(0, 0, w, h);

    for (let ring = 1; ring <= 4; ring++) {
      const r = radius * (ring / 4);
      c.strokeStyle = "rgba(255,255,255,0.12)";
      c.lineWidth = 1.5;
      c.beginPath();
      entries.forEach((_, i) => {
        const ang = -Math.PI / 2 + (2 * Math.PI * i) / n;
        const x = cx + r * Math.cos(ang);
        const y = cy + r * Math.sin(ang);
        if (i === 0) c.moveTo(x, y); else c.lineTo(x, y);
      });
      c.closePath();
      c.stroke();
    }

    entries.forEach(([key, val], i) => {
      const ang = -Math.PI / 2 + (2 * Math.PI * i) / n;
      c.strokeStyle = "rgba(255,255,255,0.16)";
      c.beginPath(); c.moveTo(cx, cy); c.lineTo(cx + radius * Math.cos(ang), cy + radius * Math.sin(ang)); c.stroke();

      const pct = Math.round(Math.max(0, Math.min(1, val)) * 100);
      const lx = cx + (radius + 28) * Math.cos(ang);
      const ly = cy + (radius + 28) * Math.sin(ang);
      c.fillStyle = "rgba(255,255,255,0.8)";
      c.font = "700 16px sans-serif";
      c.textAlign = "center";
      c.fillText(`${key} ${pct}%`, lx, ly + 4);
    });

    c.beginPath();
    const pts = [];
    entries.forEach(([, val], i) => {
      const v = Math.max(0.08, Math.min(1, val));
      const ang = -Math.PI / 2 + (2 * Math.PI * i) / n;
      const px = cx + radius * v * Math.cos(ang);
      const py = cy + radius * v * Math.sin(ang);
      pts.push([px, py]);
      if (i === 0) c.moveTo(px, py); else c.lineTo(px, py);
    });
    c.closePath();
    c.fillStyle = accent === "#ff4d6d" ? "rgba(255,77,109,0.22)" : "rgba(53,214,176,0.22)";
    c.fill();
    c.strokeStyle = accent;
    c.lineWidth = 2.6;
    c.stroke();

    c.fillStyle = accent;
    pts.forEach(([px, py]) => { c.beginPath(); c.arc(px, py, 4.5, 0, Math.PI * 2); c.fill(); });
  }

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
          const warn = tilted ? "\nCảnh báo: Trong lúc quét đầu có lúc bị lệch khung hình!" : "";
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

  // ---- Video Upload Analysis with Exact 5-Axis Radar Spider Chart ----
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
      const truthPct = Math.max(15, Math.min(98, Number(d.credibility_score ?? 82)));
      const confPct = Math.max(15, Math.min(98, Number(d.confidence_score ?? 78)));
      const isDec = truthPct < 62;
      const accent = isDec ? "#ff4d6d" : "#35d6b0";
      const box = $("vidResultBox");
      box.classList.remove("hidden");
      box.innerHTML = `
        <div style="background:#0a141d;border:1px solid ${accent};border-radius:14px;padding:14px;text-align:center;margin-bottom:12px">
          <div style="display:inline-block;padding:4px 12px;border-radius:999px;background:${accent};color:#081014;font-weight:900;font-size:11.5px;margin-bottom:10px">
            ${isDec ? "CẢNH BÁO DẤU HIỆU NÓI DỐI" : "TIN CẬY / TRUNG THỰC"} · ${Math.round(truthPct)}%
          </div>
          <canvas id="vidRadar" width="380" height="360" style="width:210px;height:200px;display:block;margin:0 auto"></canvas>
        </div>
        <strong style="color:var(--cyan)">${d.profiler_verdict || "Hồ sơ hoàn tất"}</strong>
        <p style="color:var(--muted);margin-top:8px">${d.summary || ""}</p>
      `;
      drawRadarChart($("vidRadar"), {
        "Trung thực": truthPct / 100,
        "Tự tin": confPct / 100,
        "Bình tĩnh": (truthPct * 0.6 + confPct * 0.4) / 100,
        "Tập trung": (confPct * 0.7 + 22) / 100,
        "Kiên định": (truthPct * 0.5 + confPct * 0.5) / 100,
      }, accent);
    } catch (e) {
      alert(e.message);
    } finally {
      $("btnAnalyzeVid").disabled = false;
      $("btnAnalyzeVid").textContent = "PHÂN TÍCH VIDEO NGAY";
    }
  });

  // ---- Audio Record & Upload with 5-Axis Radar Chart ----
  let mediaRec = null;
  let audBlob = null;
  $("btnRecAudio").addEventListener("click", async () => {
    if (mediaRec && mediaRec.state === "recording") {
      mediaRec.stop();
      $("btnRecAudio").textContent = "GHI ÂM";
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
      $("btnRecAudio").textContent = "DỪNG GHI";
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
      box.innerHTML = `
        <div style="background:#0a141d;border:1px solid #35d6b0;border-radius:14px;padding:12px;text-align:center;margin-bottom:10px">
          <canvas id="audRadar" width="380" height="360" style="width:210px;height:200px;display:block;margin:0 auto"></canvas>
        </div>
        <strong style="color:var(--cyan)">${d.summary || "Phân tích giọng nói hoàn tất"}</strong>
        <pre style="white-space:pre-wrap;color:var(--muted);font-size:12px;margin-top:6px">${JSON.stringify(d.top_emotions || d, null, 2)}</pre>
      `;
      drawRadarChart($("audRadar"), {
        "Trung thực": 0.82,
        "Tự tin": 0.78,
        "Ổn định âm": 0.80,
        "Bình tĩnh": 0.76,
        "Rõ ràng": 0.85,
      }, "#35d6b0");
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
