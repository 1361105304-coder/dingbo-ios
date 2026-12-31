import Foundation

// MARK: - 页面状态信号（由注入脚本回传）

enum LiveSignalState: String {
    case live       // 正在直播
    case ended      // 已下播 / 已结束
    case idle       // 未开播（还没开始）
    case unknown    // 没读到明确信号（加载中、卡顿、风控页等）

    var label: String {
        switch self {
        case .live: return "直播中"
        case .ended: return "已下播"
        case .idle: return "未开播"
        case .unknown: return "无信号"
        }
    }
}

/// 注入脚本每秒回传一次的状态快照
struct LiveSignal {
    var state: LiveSignalState = .unknown
    var playing: Bool = false        // 主视频正在播放
    var mainVideo: Bool = false      // 页面存在足够大的主视频元素
    var login: Bool = false          // 页面要求登录
    var rule: String = ""            // 命中的规则，用于真机调参
    var url: String = ""
    var title: String = ""
    var timestamp: Date = Date()

    init(payload: [String: Any]) {
        if let raw = payload["state"] as? String, let s = LiveSignalState(rawValue: raw) {
            state = s
        }
        playing = payload["playing"] as? Bool ?? false
        mainVideo = payload["mainVideo"] as? Bool ?? false
        login = payload["login"] as? Bool ?? false
        rule = payload["rule"] as? String ?? ""
        url = payload["url"] as? String ?? ""
        title = payload["title"] as? String ?? ""
    }

    /// 是否算“下播票”（已下播 或 明确未开播——直播中突然变成未开播也说明本场结束了）
    var isEndVote: Bool { state == .ended || state == .idle }
}

// MARK: - 检测日志（真机调参面板用）

struct DetectorLogEntry: Identifiable {
    let id = UUID()
    let time: Date
    let state: LiveSignalState
    let text: String
}

// MARK: - 检测配置

struct DetectorConfig {
    var intervalMs: Int
    var endedKeywords: [String]
    var liveKeywords: [String]
    var idleKeywords: [String]
    var loginKeywords: [String]
    var ignoreSelectors: [String]
    var hideSelectors: [String]
    var scanPageData: Bool

    static func make(platform: LivePlatform, intervalMs: Int) -> DetectorConfig {
        let chatIgnore = [
            "[class*=\"chat\"]", "[class*=\"Chat\"]",
            "[class*=\"comment\"]", "[class*=\"Comment\"]",
            "[class*=\"danmaku\"]", "[class*=\"bullet\"]"
        ]
        let openAppHide = [
            "[class*=\"openApp\"]", "[class*=\"OpenApp\"]", "[class*=\"open-app\"]",
            "[id*=\"openApp\"]", "[class*=\"downloadApp\"]", "[class*=\"DownloadApp\"]",
            "[class*=\"openClient\"]", "[class*=\"OpenClient\"]"
        ]

        switch platform {
        case .douyin:
            return DetectorConfig(
                intervalMs: intervalMs,
                endedKeywords: platform.endedKeywords + ["主播暂时离开", "下次直播见", "回放"],
                liveKeywords: ["直播中", "正在直播", "在线人数", "进入直播间"],
                idleKeywords: ["暂未开播", "未开播", "还没开播", "直播未开始", "即将开播", "开播提醒"],
                loginKeywords: ["扫码登录", "登录后即可", "登录后可以", "请先登录", "手机号登录", "验证码登录"],
                ignoreSelectors: chatIgnore,
                hideSelectors: openAppHide,
                scanPageData: true
            )
        case .kuaishou:
            return DetectorConfig(
                intervalMs: intervalMs,
                endedKeywords: platform.endedKeywords + ["回放", "下次见"],
                liveKeywords: ["直播中", "正在直播", "在线观众"],
                idleKeywords: ["暂未开播", "未开播", "还没开播", "直播未开始"],
                loginKeywords: ["扫码登录", "登录后即可", "请先登录", "手机号登录"],
                ignoreSelectors: chatIgnore,
                hideSelectors: openAppHide,
                scanPageData: false
            )
        case .xiaohongshu:
            return DetectorConfig(
                intervalMs: intervalMs,
                endedKeywords: platform.endedKeywords + ["回放", "下次直播见"],
                liveKeywords: ["直播中", "正在直播", "观看人数"],
                idleKeywords: ["暂未开播", "未开播", "还没开播"],
                loginKeywords: ["扫码登录", "登录后即可", "请先登录", "手机号登录", "验证码登录"],
                ignoreSelectors: chatIgnore,
                hideSelectors: openAppHide,
                scanPageData: false
            )
        case .tmall:
            return DetectorConfig(
                intervalMs: intervalMs,
                endedKeywords: platform.endedKeywords + ["回放", "已下线"],
                liveKeywords: ["直播中", "正在直播", "进入直播间"],
                idleKeywords: ["暂未开播", "未开播", "还没开播", "直播未开始"],
                loginKeywords: ["扫码登录", "登录后即可", "请先登录", "密码登录", "短信登录"],
                ignoreSelectors: chatIgnore,
                hideSelectors: openAppHide + ["[class*=\"tbopen\"]"],
                scanPageData: false
            )
        case .wechatChannel:
            return DetectorConfig(
                intervalMs: intervalMs,
                endedKeywords: ["直播已结束"],
                liveKeywords: ["直播中"],
                idleKeywords: ["未开播"],
                loginKeywords: ["登录"],
                ignoreSelectors: chatIgnore,
                hideSelectors: [],
                scanPageData: false
            )
        }
    }
}

// MARK: - 注入脚本生成

/// 把检测脚本 + 平台配置拼成一段 `WKUserScript` 源码
enum DetectorScript {

    static func makeSource(platform: LivePlatform, intervalMs: Int) -> String {
        let cfg = DetectorConfig.make(platform: platform, intervalMs: max(800, intervalMs))
        let dict: [String: Any] = [
            "platform": platform.rawValue,
            "intervalMs": cfg.intervalMs,
            "endedKeywords": cfg.endedKeywords,
            "liveKeywords": cfg.liveKeywords,
            "idleKeywords": cfg.idleKeywords,
            "loginKeywords": cfg.loginKeywords,
            "ignoreSelectors": cfg.ignoreSelectors,
            "hideSelectors": cfg.hideSelectors,
            "scanPageData": cfg.scanPageData
        ]
        let json: String
        if let data = try? JSONSerialization.data(withJSONObject: dict),
           let s = String(data: data, encoding: .utf8) {
            json = s
        } else {
            json = "{}"
        }
        return detectorTemplate.replacingOccurrences(of: "__DINGBO_CONFIG__", with: json)
    }

    // 下面这段模板会被 JSON 配置替换后注入页面；改动时保持纯 ES5 写法，避免旧系统 WKWebView 解析失败。
    // #region JS
    static let detectorTemplate = #"""
(function () {
  if (window.__dingbo && window.__dingbo.ready) { return; }
  var CFG = __DINGBO_CONFIG__;

  var S = {
    ready: true,
    interval: Math.max(800, CFG.intervalMs || 2000),
    timer: null,
    lastKey: null,
    lastSentAt: 0,
    lastMeta: null
  };

  function channel() {
    try {
      return (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.dingbo) || null;
    } catch (e) { return null; }
  }

  function post(payload) {
    var ch = channel();
    if (!ch) { return; }
    try { ch.postMessage(payload); } catch (e) {}
  }

  function firstHit(text, keywords) {
    if (!text || !keywords) { return ''; }
    for (var i = 0; i < keywords.length; i++) {
      var k = keywords[i];
      if (k && text.indexOf(k) >= 0) { return k; }
    }
    return '';
  }

  function inIgnored(el) {
    var sels = CFG.ignoreSelectors || [];
    for (var i = 0; i < sels.length; i++) {
      try { if (el.closest && el.closest(sels[i])) { return true; } } catch (e) {}
    }
    return false;
  }

  // 收集可见文本：跳过脚本、不可见节点、聊天/弹幕区，避免观众刷“下播”误触发
  function collectText() {
    if (!document.body) { return ''; }
    var out = [];
    var total = 0;
    var steps = 0;
    var walker;
    try {
      walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null, false);
    } catch (e) { return document.body.innerText || ''; }
    var node;
    while ((node = walker.nextNode())) {
      steps++;
      if (steps > 6000 || total > 24000) { break; }
      var t = node.nodeValue;
      if (!t) { continue; }
      t = t.replace(/\s+/g, ' ').trim();
      if (!t) { continue; }
      var p = node.parentElement;
      if (!p) { continue; }
      var tag = p.tagName;
      if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'NOSCRIPT' || tag === 'TEMPLATE') { continue; }
      if (inIgnored(p)) { continue; }
      try { if (p.getClientRects().length === 0) { continue; } } catch (e2) {}
      out.push(t);
      total += t.length + 1;
    }
    return out.join(' ');
  }

  // 主视频判定：面积最大的 video 且占视口 22% 以上，避免把推荐位的小预览视频当直播
  function videoInfo() {
    var vw = window.innerWidth || 390;
    var vh = window.innerHeight || 844;
    var minArea = vw * vh * 0.22;
    var vids = document.querySelectorAll('video');
    var best = null;
    var bestArea = 0;
    for (var i = 0; i < vids.length; i++) {
      var v = vids[i];
      var r;
      try { r = v.getBoundingClientRect(); } catch (e) { continue; }
      var area = (r.width || 0) * (r.height || 0);
      if (area > bestArea) { bestArea = area; best = v; }
    }
    var exists = false;
    var playing = false;
    if (best && bestArea >= minArea) {
      exists = true;
      try {
        playing = !best.paused && !best.ended && best.readyState >= 2 && best.currentTime > 0.3;
      } catch (e3) {}
    }
    return { exists: exists, playing: playing, area: Math.round(bestArea) };
  }

  // 页面内嵌数据：抖音 live room 数据里 status 2=直播中、4=已结束
  function pageDataState() {
    var res = { live: false, ended: false, hit: '' };
    if (!CFG.scanPageData) { return res; }
    var blobs = [];
    var names = ['__INIT_PROPS__', '__RENDER_DATA__', 'RENDER_DATA', '__NEXT_DATA__', '__NUXT__', '__INITIAL_STATE__', '__pace_fallback__'];
    for (var i = 0; i < names.length; i++) {
      try {
        var v = window[names[i]];
        if (!v) { continue; }
        if (typeof v === 'string') {
          var decoded = v;
          try { decoded = decodeURIComponent(v); } catch (e0) {}
          blobs.push(decoded);
        } else {
          blobs.push(JSON.stringify(v));
        }
      } catch (e1) {}
    }
    try {
      var scripts = document.querySelectorAll('script[type="application/json"], script#RENDER_DATA');
      for (var j = 0; j < scripts.length && j < 6; j++) {
        var txt = scripts[j].textContent || '';
        if (txt.length && txt.length < 800000) {
          try { txt = decodeURIComponent(txt); } catch (e2) {}
          blobs.push(txt);
        }
      }
    } catch (e3) {}
    var blob = blobs.join('\n').slice(0, 1200000);
    if (!blob) { return res; }
    if (!/(roomId|room_id|web_rid|webRid|owner|anchor)/.test(blob)) { return res; }
    var liveCount = (blob.match(/"status"\s*:\s*2\b/g) || []).length;
    var endedCount = (blob.match(/"status"\s*:\s*4\b/g) || []).length;
    if (endedCount && !liveCount) { res.ended = true; res.hit = 'data:status4'; }
    else if (liveCount && !endedCount) { res.live = true; res.hit = 'data:status2'; }
    return res;
  }

  function injectStyle() {
    var sels = CFG.hideSelectors || [];
    if (!sels.length) { return; }
    if (document.getElementById('dingbo-hide-style')) { return; }
    var style = document.createElement('style');
    style.id = 'dingbo-hide-style';
    var css = '';
    for (var i = 0; i < sels.length; i++) { css += sels[i] + '{display:none !important;}\n'; }
    style.textContent = css;
    (document.head || document.documentElement).appendChild(style);
  }

  function detect() {
    var text = collectText();
    var vi = videoInfo();
    var data = pageDataState();
    var endedHit = firstHit(text, CFG.endedKeywords);
    var liveHit = firstHit(text, CFG.liveKeywords);
    var idleHit = firstHit(text, CFG.idleKeywords);
    var loginHit = firstHit(text, CFG.loginKeywords);
    var playing = vi.playing;
    var exists = vi.exists;

    var reasons = [];
    if (playing) { reasons.push('video:playing'); }
    else if (exists) { reasons.push('video:paused'); }
    if (endedHit) { reasons.push('text:' + endedHit); }
    if (liveHit) { reasons.push('text:' + liveHit); }
    if (idleHit) { reasons.push('text:' + idleHit); }
    if (data.hit) { reasons.push(data.hit); }

    var state = 'unknown';
    // 已下播：看到结束文案且主视频没在播；或结束文案 + 页面数据 status=4；或数据 status=4 且无主视频、无直播文案
    if ((endedHit && !playing) || (endedHit && data.ended) || (data.ended && !playing && !liveHit && !exists)) {
      state = 'ended';
    } else if (playing || ((liveHit || data.live) && exists)) {
      state = 'live';
    } else if (idleHit && !playing && !exists) {
      state = 'idle';
    }

    var login = !!(loginHit && !playing);
    if (login) { reasons.push('login:' + loginHit); }

    return {
      type: 'signal',
      state: state,
      playing: playing,
      mainVideo: exists,
      login: login,
      rule: reasons.join(' | '),
      url: location.href,
      title: document.title || '',
      ts: Date.now()
    };
  }

  function sendMeta(p) {
    var title = (p.title || '').replace(/\s+/g, ' ').trim();
    if (!title) { return; }
    if (title.length > 60) { title = title.slice(0, 60); }
    if (title === S.lastMeta) { return; }
    S.lastMeta = title;
    post({ type: 'meta', title: title, url: p.url || location.href });
  }

  function tick() {
    try { injectStyle(); } catch (e) {}
    var p;
    try {
      p = detect();
    } catch (e) {
      p = { type: 'signal', state: 'unknown', playing: false, mainVideo: false, login: false, rule: 'error:' + e, url: location.href, title: '', ts: Date.now() };
    }
    var now = Date.now();
    var key = p.state + '|' + p.playing + '|' + p.login + '|' + p.rule;
    if (key !== S.lastKey || now - S.lastSentAt > 5000) {
      S.lastKey = key;
      S.lastSentAt = now;
      post(p);
    }
    sendMeta(p);
  }

  function restart() {
    if (S.timer) { clearInterval(S.timer); }
    S.timer = setInterval(tick, S.interval);
  }

  S.probe = function () {
    try { return detect(); } catch (e) { return { type: 'signal', state: 'unknown', rule: 'error:' + e, ts: Date.now() }; }
  };

  window.__dingbo = S;
  window.__dingboSetInterval = function (ms) {
    var v = parseInt(ms, 10);
    if (!v || v < 800) { v = 800; }
    S.interval = v;
    restart();
    return S.interval;
  };

  document.addEventListener('visibilitychange', function () {
    if (!document.hidden) { tick(); }
  });

  injectStyle();
  restart();
  tick();
})();
"""#
    // #endregion JS
}

// MARK: - 页面标题 → 主播名

enum LiveMetaParser {
    /// 从 `<title>` 里尽量抠出主播名，抠不出来返回 nil（保留占位名）
    static func hostName(fromTitle title: String) -> String? {
        var t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }

        let cuts = ["的抖音直播间", "的抖音直播", "的直播间", "的淘宝直播", "的直播", "正在直播", "直播中"]
        for cut in cuts where t.contains(cut) {
            if let r = t.range(of: cut) {
                t = String(t[..<r.lowerBound])
                break
            }
        }
        for sep in [" - ", " | ", "_"] {
            if let r = t.range(of: sep) {
                let head = String(t[..<r.lowerBound])
                if head.count >= 2 { t = head; break }
            }
        }
        t = t.trimmingCharacters(in: CharacterSet(charactersIn: " ·-|_"))

        guard t.count >= 2, t.count <= 24 else { return nil }
        let generic: Set<String> = [
            "抖音", "抖音直播", "快手", "快手直播", "小红书", "小红书直播", "淘宝直播", "天猫",
            "直播", "直播间", "首页", "登录", "验证", "安全验证", "页面不存在"
        ]
        if generic.contains(t) { return nil }
        // 纯数字/纯符号不算名字
        if t.rangeOfCharacter(from: .letters.union(.alphanumerics)) == nil { return nil }
        return t
    }
}
