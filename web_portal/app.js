(function () {
  const cfg = window.BEHAVIORAL_AI_CONFIG || {};
  const API = (cfg.API_BASE_URL || "http://127.0.0.1:8000").replace(/\/+$/, "");

  const $ = (id) => document.getElementById(id);

  $("apiUrlLabel").textContent = API;
  $("adminDashLink").href = `${API}/admin`;

  function wireStoreLink(elId, url, readyLabel) {
    const el = $(elId);
    if (!el) return;
    if (url && url.trim() && url !== "#") {
      el.href = url;
      el.textContent = readyLabel;
    } else {
      el.href = "#cai-dat";
      el.removeAttribute("target");
      el.addEventListener("click", (e) => {
        e.preventDefault();
        alert("Link trên kho này đang được đội ngũ Nhóm 05 cập nhật. Bạn có thể cài qua Aptoide hoặc dùng Web App ngay!");
      });
    }
  }
  const stores = cfg.STORES || {};
  wireStoreLink("linkAptoide", stores.aptoide, "Tải qua Aptoide");
  wireStoreLink("linkGalaxy", stores.galaxyStore, "Mở Galaxy Store");
  wireStoreLink("linkPlay", stores.googlePlay, "Mở Google Play");
  wireStoreLink("linkBackup", stores.directApk, "Tải APK đã ký số");

  function showMsg(el, text, ok) {
    el.textContent = text;
    el.className = `msg show ${ok ? "ok" : "err"}`;
  }

  // ---- Health & Live Stats ----
  async function refreshStatus() {
    try {
      const r = await fetch(`${API}/health`);
      if (!r.ok) throw new Error("offline");
      $("apiDot").className = "status-dot online";
      $("apiStatus").textContent = "Cloud AI Online";
    } catch (_) {
      $("apiDot").className = "status-dot";
      $("apiStatus").textContent = "Server Offline";
    }

    try {
      const s = await fetch(`${API}/admin/stats`);
      if (!s.ok) return;
      const d = await s.json();
      $("statUsers").textContent = `${d.user_count} / ${d.user_goal}`;
      $("statFeedbacks").textContent = `${d.feedback_count} / ${d.feedback_goal}`;
      $("statRating").textContent = `${d.avg_rating} ⭐`;
    } catch (_) {}
  }
  refreshStatus();

  // ---- Auth ----
  let isRegister = true;
  const tabReg = $("tabReg");
  const tabLogin = $("tabLogin");
  const nameGroup = $("nameGroup");
  const authSubmitBtn = $("authSubmitBtn");
  const authMsg = $("authMsg");

  function setAuthMode(reg) {
    isRegister = reg;
    tabReg.classList.toggle("active", reg);
    tabLogin.classList.toggle("active", !reg);
    nameGroup.style.display = reg ? "block" : "none";
    authSubmitBtn.textContent = reg ? "Đăng ký & Đồng bộ tài khoản" : "Đăng nhập ngay";
    authMsg.className = "msg";
  }

  tabReg.addEventListener("click", () => setAuthMode(true));
  tabLogin.addEventListener("click", () => setAuthMode(false));

  function renderUser() {
    let raw = null;
    try {
      raw = localStorage.getItem("behavioral_ai_web_user");
    } catch (_) {}
    if (!raw) {
      $("loggedOutBox").style.display = "block";
      $("loggedInBox").style.display = "none";
      return;
    }
    try {
      const u = JSON.parse(raw);
      $("loggedOutBox").style.display = "none";
      $("loggedInBox").style.display = "block";
      $("userDisplayName").textContent = u.full_name || "Người dùng";
      $("userDisplayContact").textContent = u.contact || "";
      if (!$("fbName").value) $("fbName").value = u.full_name || "";
      if (!$("fbContact").value) $("fbContact").value = u.contact || "";
    } catch (_) {
      $("loggedOutBox").style.display = "block";
      $("loggedInBox").style.display = "none";
    }
  }
  renderUser();

  $("logoutBtn").addEventListener("click", () => {
    localStorage.removeItem("behavioral_ai_web_user");
    localStorage.removeItem("behavioral_ai_web_token");
    renderUser();
  });

  $("authForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const fullName = $("authName").value.trim();
    const contact = $("authContact").value.trim();
    const password = $("authPass").value;
    if (isRegister && fullName.length < 2) {
      showMsg(authMsg, "Vui lòng nhập họ và tên đầy đủ.", false);
      return;
    }
    authSubmitBtn.disabled = true;
    try {
      const endpoint = isRegister ? "/auth/register" : "/auth/login";
      const payload = isRegister
        ? { full_name: fullName, contact, password, source: "web_portal" }
        : { contact, password };
      const res = await fetch(`${API}${endpoint}`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.detail || "Lỗi xác thực tài khoản");
      localStorage.setItem("behavioral_ai_web_token", data.token || "");
      localStorage.setItem("behavioral_ai_web_user", JSON.stringify(data.user));
      renderUser();
      refreshStatus();
    } catch (err) {
      showMsg(authMsg, err.message || "Không thể kết nối máy chủ.", false);
    } finally {
      authSubmitBtn.disabled = false;
    }
  });

  // ---- Feedback ----
  let currentRating = 5;
  document.querySelectorAll("#starRow .star-btn").forEach((btn) => {
    btn.addEventListener("click", () => {
      currentRating = Number(btn.dataset.val || 5);
      document.querySelectorAll("#starRow .star-btn").forEach((b) => {
        b.classList.toggle("active", Number(b.dataset.val) <= currentRating);
      });
    });
  });

  $("feedbackForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const fbMsg = $("fbMsg");
    const btn = $("fbSubmitBtn");
    btn.disabled = true;
    try {
      const res = await fetch(`${API}/feedback`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          user_name: $("fbName").value.trim(),
          contact: $("fbContact").value.trim(),
          rating: currentRating,
          category: $("fbCat").value,
          comment: $("fbComment").value.trim(),
          source: "web_portal",
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.detail || "Gửi góp ý thất bại");
      showMsg(fbMsg, "Cảm ơn bạn đã đóng góp ý kiến cho Nhóm 05!", true);
      $("fbComment").value = "";
      refreshStatus();
    } catch (err) {
      showMsg(fbMsg, err.message || "Không kết nối được máy chủ.", false);
    } finally {
      btn.disabled = false;
    }
  });

  // ---- AI Chat ----
  async function sendChat() {
    const input = $("chatInput");
    const box = $("chatBox");
    const text = input.value.trim();
    if (!text) return;
    input.value = "";

    const uDiv = document.createElement("div");
    uDiv.className = "chat-bubble user";
    uDiv.textContent = text;
    box.appendChild(uDiv);

    const aDiv = document.createElement("div");
    aDiv.className = "chat-bubble ai";
    aDiv.textContent = "Đang phân tích…";
    box.appendChild(aDiv);
    box.scrollTop = box.scrollHeight;

    try {
      const res = await fetch(`${API}/ai/chat`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ message: text }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.detail || "Lỗi AI Chat");
      aDiv.textContent = data.answer || "Không có phản hồi.";
    } catch (err) {
      aDiv.textContent = `Không thể kết nối AI (${err.message}).`;
    }
    box.scrollTop = box.scrollHeight;
  }

  $("chatSendBtn").addEventListener("click", sendChat);
  $("chatInput").addEventListener("keydown", (e) => {
    if (e.key === "Enter") sendChat();
  });

  // ---- Live WebRTC FaceMesh Scanner + 5-Question Quiz ----
  const video = $("camVideo");
  const canvas = $("camCanvas");
  const ctx = canvas.getContext("2d");
  const banner = $("camBanner");
  const truthScoreText = $("truthScoreText");
  const truthFill = $("truthFill");
  const facsDetail = $("facsDetail");
  const quizStatus = $("quizStatus");

  let stream = null;
  let faceMesh = null;
  let rafId = null;
  let headStraightNow = false;
  let lastTruthScore = 90;
  let quizTimer = null;

  function drawOvalGuide(aligned, labelText) {
    const w = canvas.width;
    const h = canvas.height;
    ctx.clearRect(0, 0, w, h);

    ctx.save();
    ctx.strokeStyle = aligned ? "#35d6b0" : "#ff5d6c";
    ctx.lineWidth = 3;
    ctx.setLineDash([8, 6]);
    ctx.beginPath();
    ctx.ellipse(w / 2, h / 2, w * 0.24, h * 0.36, 0, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();

    banner.textContent = labelText;
    banner.style.color = aligned ? "#35d6b0" : "#ffb4ab";
  }

  function analyzeLandmarks(lm) {
    const le = lm[33];
    const re = lm[263];
    const nose = lm[1];
    const lmCorner = lm[61];
    const rmCorner = lm[291];
    const ul = lm[13];
    const ll = lm[14];

    const dx = re.x - le.x;
    const dy = re.y - le.y;
    const rollDeg = (Math.atan2(dy, dx) * 180) / Math.PI;
    const eyeSpan = Math.hypot(dx, dy) || 0.001;
    const centerOk = Math.abs(nose.x - 0.5) < 0.12 && Math.abs(nose.y - 0.5) < 0.14;
    const sizeOk = eyeSpan > 0.12 && eyeSpan < 0.38;
    const straightOk = Math.abs(rollDeg) <= 10.0;

    headStraightNow = centerOk && sizeOk && straightOk;
    if (!headStraightNow) {
      const hint = !straightOk
        ? "Đầu đang bị nghiêng! Vui lòng giữ đầu thẳng"
        : !sizeOk
        ? "Di chuyển mặt vừa khung bầu dục"
        : "Đưa khuôn mặt vào chính giữa khung hình";
      drawOvalGuide(false, hint);
      facsDetail.textContent = "Tạm dừng phân tích FACS cho tới khi đầu thẳng trong khung.";
      return;
    }

    // Counter-rotate mouth corners relative to eye axis so head roll does not create fake smirk
    const cos = Math.cos((-rollDeg * Math.PI) / 180);
    const sin = Math.sin((-rollDeg * Math.PI) / 180);
    const rotY = (p) => (p.x - nose.x) * sin + (p.y - nose.y) * cos;

    const mouthHeight = Math.abs(ll.y - ul.y) / eyeSpan;
    const mouthWidth = Math.hypot(rmCorner.x - lmCorner.x, rmCorner.y - lmCorner.y) / eyeSpan;
    const cornerAsym = Math.abs(rotY(lmCorner) - rotY(rmCorner)) / eyeSpan;

    let label = "Bình tĩnh · Trung thực";
    let truth = 91;
    if (cornerAsym > 0.045 && mouthWidth > 0.68) {
      label = "Nhếch mép / Bất đối xứng (AU14)";
      truth = 36;
    } else if (mouthWidth > 0.88 && mouthHeight < 0.09) {
      label = "Cười gượng căng thẳng (AU20)";
      truth = 44;
    } else if (mouthHeight < 0.025 && mouthWidth < 0.64) {
      label = "Mím chặt môi kiềm chế (AU24)";
      truth = 52;
    }

    lastTruthScore = Math.round(lastTruthScore * 0.7 + truth * 0.3);
    truthScoreText.textContent = `${lastTruthScore} %`;
    truthScoreText.style.color = lastTruthScore >= 70 ? "#35d6b0" : "#ff5d6c";
    truthFill.style.width = `${lastTruthScore}%`;
    truthFill.style.background = lastTruthScore >= 70 ? "#35d6b0" : "#ff5d6c";

    drawOvalGuide(true, `Đã khóa 478 điểm · ${label}`);
    facsDetail.textContent = `Biểu cảm hiện tại: ${label} · Góc nghiêng đầu: ${rollDeg.toFixed(1)}°`;
  }

  async function frameLoop() {
    if (!stream) return;
    if (video.readyState >= 2 && faceMesh) {
      canvas.width = video.videoWidth || 640;
      canvas.height = video.videoHeight || 480;
      await faceMesh.send({ image: video });
    }
    rafId = requestAnimationFrame(frameLoop);
  }

  $("startCamBtn").addEventListener("click", async () => {
    try {
      stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: "user", width: { ideal: 640 }, height: { ideal: 480 } },
        audio: false,
      });
      video.srcObject = stream;
      $("startCamBtn").disabled = true;
      $("stopCamBtn").disabled = false;
      $("startQuizBtn").disabled = false;
      banner.textContent = "Đang khởi tạo mô hình 478 điểm…";

      if (window.FaceMesh) {
        faceMesh = new window.FaceMesh({
          locateFile: (f) => `https://cdn.jsdelivr.net/npm/@mediapipe/face_mesh/${f}`,
        });
        faceMesh.setOptions({
          maxNumFaces: 1,
          refineLandmarks: true,
          minDetectionConfidence: 0.55,
          minTrackingConfidence: 0.55,
        });
        faceMesh.onResults((results) => {
          const faces = results.multiFaceLandmarks || [];
          if (!faces.length) {
            headStraightNow = false;
            drawOvalGuide(false, "Chưa thấy khuôn mặt trong khung hình");
            return;
          }
          analyzeLandmarks(faces[0]);
        });
      } else {
        drawOvalGuide(true, "Camera đang chạy (chưa tải được CDN FaceMesh)");
      }
      frameLoop();
    } catch (err) {
      banner.textContent = `Không mở được camera: ${err.message}`;
    }
  });

  $("stopCamBtn").addEventListener("click", () => {
    if (rafId) cancelAnimationFrame(rafId);
    if (quizTimer) clearInterval(quizTimer);
    if (stream) {
      stream.getTracks().forEach((t) => t.stop());
      stream = null;
    }
    video.srcObject = null;
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    banner.textContent = "Camera đã tắt";
    $("startCamBtn").disabled = false;
    $("stopCamBtn").disabled = true;
    $("startQuizBtn").disabled = true;
  });

  $("startQuizBtn").addEventListener("click", () => {
    if (!headStraightNow) {
      showMsg(quizStatus, "Vui lòng giữ đầu thẳng đúng giữa khung bầu dục trước khi thẩm vấn!", false);
      return;
    }
    const questions = Array.from(document.querySelectorAll(".quiz-q"))
      .map((el) => el.value.trim())
      .filter(Boolean);
    if (!questions.length) return;

    let idx = 0;
    let secLeft = 3;
    let scores = [];
    let tiltedDuringScan = false;

    if (quizTimer) clearInterval(quizTimer);
    showMsg(quizStatus, `Câu 1/${questions.length} (${secLeft}s): ${questions[0]}`, true);

    quizTimer = setInterval(() => {
      if (!headStraightNow) tiltedDuringScan = true;
      scores.push(lastTruthScore);
      secLeft -= 1;
      if (secLeft <= 0) {
        idx += 1;
        if (idx >= questions.length) {
          clearInterval(quizTimer);
          const avg = Math.round(scores.reduce((a, b) => a + b, 0) / scores.length);
          const warn = tiltedDuringScan
            ? " (Cảnh báo: Trong lúc quét đầu có lúc bị lệch khung hình — nên quét lại để chính xác nhất)"
            : "";
          showMsg(
            quizStatus,
            `Hoàn tất 5 câu! Điểm trung thực trung bình: ${avg}% · Kết luận: ${avg >= 70 ? "TRUNG THỰC / ỔN ĐỊNH" : "CÓ DẤU HIỆU CĂNG THẲNG / NÓI DỐI"}.${warn}`,
            avg >= 70 && !tiltedDuringScan
          );
          return;
        }
        secLeft = 3;
      }
      showMsg(quizStatus, `Câu ${idx + 1}/${questions.length} (${secLeft}s): ${questions[idx]}`, true);
    }, 1000);
  });
})();
