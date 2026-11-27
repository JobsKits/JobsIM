(() => {
  "use strict";
  if (globalThis.JobsIMHostChat) return;

  const style = `
    :host { --im-accent: #175b4d; --im-bg: #fff; --im-ink: #172a25; --im-line: #dce6e0; color: var(--im-ink); font: 14px/1.5 system-ui, sans-serif; }
    button, input, textarea { font: inherit; }
    button { cursor: pointer; }
    button:disabled { cursor: wait; opacity: .64; }
    button:focus-visible, textarea:focus-visible { outline: 2px solid var(--im-accent); outline-offset: 3px; }
    .launcher, .panel { box-sizing: border-box; z-index: 2147483000; }
    .launcher { position: fixed; inset: auto max(16px, env(safe-area-inset-right)) max(16px, env(safe-area-inset-bottom)) auto; max-width: calc(100vw - 24px); border: 0; border-radius: 999px; padding: 12px 17px; color: white; background: var(--im-accent); box-shadow: 0 5px 20px #11252040; touch-action: none; user-select: none; }
    .panel { position: fixed; inset: auto max(12px, env(safe-area-inset-right)) max(12px, env(safe-area-inset-bottom)) auto; width: min(392px, calc(100vw - 24px)); height: min(584px, calc(100dvh - 24px)); max-height: calc(var(--im-viewport-height, 100dvh) - 24px); display: flex; flex-direction: column; overflow: hidden; background: var(--im-bg); border: 1px solid var(--im-line); border-radius: 18px; box-shadow: 0 18px 55px #11252038; }
    .panel.page { position: static; width: 100%; height: min(800px, calc(100dvh - 32px)); max-height: none; box-shadow: none; }
    [hidden] { display: none !important; }
    header { min-height: 54px; display: flex; align-items: center; justify-content: space-between; padding: 0 15px; border-bottom: 1px solid var(--im-line); }
    h2 { margin: 0; overflow-wrap: anywhere; font-size: 16px; }
    .close, .attach { border: 0; border-radius: 9px; min-width: 38px; min-height: 38px; color: inherit; background: transparent; }
    .close { font-size: 24px; }
    section { min-height: 0; overflow: auto; }
    .actions { border-bottom: 1px solid var(--im-line); padding: 8px 12px; max-height: 40%; overflow: auto; }
    .history { flex: 1; padding: 12px; }
    .history p { margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; }
    .message { width: fit-content; max-width: 86%; border-radius: 12px; background: #edf1ef; margin: 0 0 9px; padding: 7px 10px; }
    .own { margin-left: auto; background: #dfeee7; }
    .caption, .status { color: #4a6057; font-size: 12px; }
    .message img { display: block; max-width: 100%; max-height: 210px; object-fit: contain; border-radius: 6px; }
    .composer { display: flex; flex-wrap: wrap; align-items: center; gap: 7px; padding: 9px 11px; border-top: 1px solid var(--im-line); }
    textarea { box-sizing: border-box; flex: 1; min-width: 0; resize: vertical; min-height: 40px; max-height: 96px; padding: 6px 9px; border: 1px solid #9aada4; border-radius: 8px; color: inherit; background: white; }
    .send { color: white; background: var(--im-accent); border: 0; border-radius: 8px; padding: 9px 12px; }
    .status, .file { box-sizing: border-box; margin: 0; padding: 4px 11px; overflow-wrap: anywhere; }
    .file { width: 100%; font-size: 12px; }
  `;
  const imageTypes = new Set(["image/jpeg", "image/png", "image/gif", "image/webp"]);

  function newClientId() {
    if (typeof crypto.randomUUID === "function") return crypto.randomUUID();
    const bytes = crypto.getRandomValues(new Uint8Array(16));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    const hex = Array.from(bytes, (value) => value.toString(16).padStart(2, "0")).join("");
    return [hex.slice(0, 8), hex.slice(8, 12), hex.slice(12, 16), hex.slice(16, 20), hex.slice(20)].join("-");
  }

  function element(tag, cls, title) {
    const node = document.createElement(tag);
    if (cls) node.className = cls;
    if (title !== undefined) node.textContent = title;
    return node;
  }

  function surface(root) {
    const host = element("div");
    root.append(host);
    const shadow = host.attachShadow({ mode: "open" });
    shadow.append(element("style", "", style));
    return { host, shadow };
  }

  function conversationPanel(host, options, close) {
    const panel = element("div", close ? "panel" : "panel page");
    panel.setAttribute("role", "region");
    panel.setAttribute("aria-label", "JobsIM 聊天");
    const header = element("header");
    const title = element("h2", "", "沟通");
    header.append(title);
    let closeButton;
    if (close) {
      closeButton = element("button", "close", "×");
      closeButton.type = "button";
      closeButton.setAttribute("aria-label", "关闭聊天");
      closeButton.addEventListener("click", close);
      panel.addEventListener("keydown", (event) => {
        if (event.key === "Escape" && !event.defaultPrevented) close();
      });
      header.append(closeButton);
    }
    const actions = element("div", "actions");
    actions.hidden = true;
    const actionsSlot = element("slot");
    actionsSlot.name = "jobsim-actions";
    actions.append(actionsSlot);
    const actionsContent = element("div");
    actionsContent.slot = actionsSlot.name;
    let cleanupActions;
    function clearActions() {
      try {
        cleanupActions?.();
      } catch {
        // Keep disposing the chat if a host cleanup fails.
      } finally {
        cleanupActions = undefined;
        actionsContent.replaceChildren();
        actionsContent.remove();
        actions.hidden = true;
      }
    }
    const history = element("section", "history");
    history.setAttribute("aria-label", "聊天记录");
    const notice = element("p", "status");
    notice.setAttribute("role", "status");
    const retry = element("button", "attach", "重试");
    retry.type = "button";
    retry.hidden = true;
    const form = element("form", "composer");
    const text = element("textarea");
    text.rows = 1;
    text.maxLength = 4096;
    text.placeholder = "输入消息";
    text.setAttribute("aria-label", "消息内容");
    const input = element("input");
    input.type = "file";
    input.accept = [...imageTypes].join(",");
    input.hidden = true;
    const attach = element("button", "attach", "图片");
    attach.type = "button";
    attach.setAttribute("aria-label", "选择要发送的图片");
    const send = element("button", "send", "发送");
    send.type = "submit";
    const fileLabel = element("p", "file");
    fileLabel.hidden = true;
    const clearFile = element("button", "", "移除");
    clearFile.type = "button";
    const fileName = element("span");
    fileLabel.append(fileName, document.createTextNode(" "), clearFile);
    form.append(fileLabel, attach, input, text, send);
    form.hidden = true;
    panel.append(header, actions, history, notice, retry, form);

    const controller = new AbortController();
    const signal = controller.signal;
    const rendered = new Map();
    let target;
    let polling;
    let reading = false;
    let sending = false;
    let pending;
    let file;

    function clearImage(row) {
      if (row?.imageURL) URL.revokeObjectURL(row.imageURL);
    }

    function showMessages(messages) {
      const nearBottom = history.scrollHeight - history.scrollTop - history.clientHeight < 72;
      const seen = new Set();
      for (const msg of messages) {
        if (!msg || typeof msg.id !== "string" || seen.has(msg.id)) continue;
        seen.add(msg.id);
        const fingerprint = JSON.stringify([msg.own, msg.text, msg.createdAt, msg.image, msg.senderName]);
        let row = rendered.get(msg.id);
        if (row?.fingerprint !== fingerprint) {
          clearImage(row);
          row?.node.remove();
          const node = element("article", msg.own ? "message own" : "message");
          row = { fingerprint, node };
          rendered.set(msg.id, row);
          const stamp = msg.createdAt ? new Date(msg.createdAt) : null;
          const time = stamp && Number.isFinite(stamp.getTime()) ? stamp.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "";
          node.append(element("div", "caption", [msg.own ? "我" : msg.senderName || target.title || "对方", time].filter(Boolean).join(" · ")));
          if (msg.text) node.append(element("p", "", msg.text));
          if (msg.image) {
            const load = element("button", "attach", "查看图片");
            load.type = "button";
            load.addEventListener("click", async () => {
              load.disabled = true;
              try {
                const blob = await target.loadImage({ messageId: msg.id, signal });
                if (signal.aborted || rendered.get(msg.id) !== row) return;
                if (!(blob instanceof Blob) || !imageTypes.has(blob.type)) throw Error("Invalid image response");
                const image = element("img");
                image.alt = "聊天图片";
                row.imageURL = URL.createObjectURL(blob);
                image.src = row.imageURL;
                load.replaceWith(image);
              } catch {
                if (!signal.aborted) load.textContent = "重新查看图片";
              } finally {
                load.disabled = false;
              }
            });
            node.append(load);
          }
        }
        const at = history.children[seen.size - 1];
        if (at !== row.node) history.insertBefore(row.node, at || null);
      }
      for (const [id, row] of rendered) {
        if (seen.has(id)) continue;
        clearImage(row);
        row.node.remove();
        rendered.delete(id);
      }
      if (nearBottom) history.scrollTop = history.scrollHeight;
    }

    async function refresh() {
      if (!target || reading || signal.aborted) return;
      reading = true;
      try {
        const messages = await target.listMessages({ signal });
        if (signal.aborted) return;
        if (!Array.isArray(messages)) throw Error("Invalid message list");
        showMessages(messages);
        retry.hidden = true;
        if (!pending) notice.textContent = messages.length ? "" : "开始发送消息或图片。";
      } catch (error) {
        if (!signal.aborted) {
          if (isDenied(error)) {
            showMessages([]);
            form.hidden = true;
            clearActions();
            target = undefined;
            clearInterval(polling);
          }
          notice.textContent = "聊天记录暂时无法加载。";
          retry.hidden = false;
        }
      } finally {
        reading = false;
      }
    }

    async function connect() {
      if (signal.aborted || retry.disabled) return;
      retry.disabled = true;
      retry.hidden = true;
      notice.textContent = "正在连接 JobsIM…";
      try {
        const result = await options.resolveTarget({ signal });
        if (signal.aborted) return;
        if (!result?.conversationId) throw Error("Conversation unavailable");
        target = result;
        title.textContent = target.title || "沟通";
        if (options.renderActions) {
          host.append(actionsContent);
          actions.hidden = false;
          try {
            cleanupActions = options.renderActions(actionsContent, { conversationId: target.conversationId });
          } catch {
            actionsContent.textContent = "业务操作暂时不可用。";
          }
        }
        form.hidden = false;
        await refresh();
        if (!signal.aborted && target) {
          polling = window.setInterval(() => {
            if (document.visibilityState === "visible") void refresh();
          }, 5000);
        }
      } catch {
        if (!signal.aborted) {
          notice.textContent = "暂时无法打开聊天。";
          retry.hidden = false;
        }
      } finally {
        retry.disabled = false;
      }
    }

    retry.addEventListener("click", () => void (target ? refresh() : connect()));
    attach.addEventListener("click", () => input.click());
    input.addEventListener("change", () => {
      const candidate = input.files?.[0];
      input.value = "";
      if (!candidate) return;
      if (!imageTypes.has(candidate.type) || candidate.size === 0 || candidate.size > 20 * 1024 * 1024) {
        notice.textContent = "请选择不超过 20 MB 的 PNG、JPEG、GIF 或 WebP 图片。";
        return;
      }
      file = candidate;
      pending = undefined;
      fileName.textContent = candidate.name;
      fileLabel.hidden = false;
    });
    clearFile.addEventListener("click", () => {
      file = undefined;
      pending = undefined;
      fileLabel.hidden = true;
    });
    text.addEventListener("input", () => {
      if (!file) pending = undefined;
    });

    form.addEventListener("submit", async (event) => {
      event.preventDefault();
      if (!target || sending) return;
      const value = text.value.trim();
      if (!file && !value) return;
      if (!pending) pending = { clientId: newClientId(), file, value };
      const sendingIntent = pending;
      sending = true;
      text.disabled = attach.disabled = clearFile.disabled = send.disabled = true;
      notice.textContent = "正在发送…";
      try {
        const result = sendingIntent.file
          ? await target.sendImage({ file: sendingIntent.file, clientId: sendingIntent.clientId, signal })
          : await target.sendText({ text: sendingIntent.value, clientId: sendingIntent.clientId, signal });
        if (signal.aborted) return;
        if (!result?.id) throw Error("Message commit unavailable");
        if (sendingIntent.file) {
          file = undefined;
          fileLabel.hidden = true;
          try {
            options.onImageSent?.({ conversationId: target.conversationId, messageId: result.id });
          } catch {
            // A host callback does not change the message result.
          }
        } else {
          text.value = "";
        }
        pending = undefined;
        notice.textContent = "已发送。";
        void refresh();
      } catch (error) {
        if (!signal.aborted) {
          notice.textContent = "发送结果未确认。点击发送可重试这条消息。";
          if (isDenied(error)) void refresh();
        }
      } finally {
        sending = false;
        text.disabled = attach.disabled = clearFile.disabled = send.disabled = false;
      }
    });

    function fitViewport() {
      const viewport = window.visualViewport;
      if (!viewport) return;
      panel.style.setProperty("--im-viewport-height", viewport.height + "px");
      if (close) panel.style.bottom = Math.max(12, innerHeight - viewport.height - viewport.offsetTop + 12) + "px";
    }
    fitViewport();
    window.visualViewport?.addEventListener("resize", fitViewport);
    window.visualViewport?.addEventListener("scroll", fitViewport);
    void connect();
    return {
      element: panel,
      focus: () => closeButton?.focus(),
      dispose() {
        controller.abort();
        clearInterval(polling);
        clearActions();
        window.visualViewport?.removeEventListener("resize", fitViewport);
        window.visualViewport?.removeEventListener("scroll", fitViewport);
        for (const row of rendered.values()) clearImage(row);
        panel.remove();
      }
    };
  }

  function isDenied(error) {
    return error?.status === 401 || error?.status === 403 || error?.status === 404;
  }

  function mountPanel(root, options) {
    const { host, shadow } = surface(root);
    const panel = conversationPanel(host, options);
    shadow.append(panel.element);
    return {
      dispose() {
        panel.dispose();
        host.remove();
      }
    };
  }

  function mount(root, options) {
    const { host, shadow } = surface(root);
    const trigger = element("button", "launcher", options.label || "联系中间人");
    trigger.type = "button";
    trigger.setAttribute("aria-expanded", "false");
    shadow.append(trigger);
    let panel;
    let navigation;
    let drag;
    let position;
    let ignorePointerClick = false;
    let disposed = false;

    const close = () => {
      navigation?.abort();
      panel?.dispose();
      panel = undefined;
      trigger.hidden = false;
      trigger.setAttribute("aria-expanded", "false");
      if (!disposed) trigger.focus();
    };
    const open = async () => {
      if (disposed || panel || navigation) return;
      if (options.openingMode === "new-page") {
        if (typeof options.onNavigate !== "function") throw Error("JobsIM requires host navigation for new-page");
        navigation = new AbortController();
        trigger.disabled = true;
        try {
          const target = await options.resolveTarget({ signal: navigation.signal });
          if (!navigation.signal.aborted && target?.conversationId) await options.onNavigate(target);
        } finally {
          trigger.disabled = false;
          navigation = undefined;
        }
        return;
      }
      panel = conversationPanel(host, options, close);
      shadow.append(panel.element);
      trigger.setAttribute("aria-expanded", "true");
      trigger.hidden = true;
      panel.focus();
    };

    const moveTo = (x, y) => {
      position = {
        x: Math.min(Math.max(8, x), Math.max(8, innerWidth - trigger.offsetWidth - 8)),
        y: Math.min(Math.max(8, y), Math.max(8, innerHeight - trigger.offsetHeight - 8)),
      };
      Object.assign(trigger.style, { left: position.x + "px", top: position.y + "px", right: "auto", bottom: "auto" });
    };
    const resize = () => {
      if (position && !trigger.hidden) moveTo(position.x, position.y);
    };
    window.addEventListener("resize", resize);
    trigger.addEventListener("pointerdown", (event) => {
      if (!event.isPrimary || event.button !== 0) return;
      ignorePointerClick = false;
      const bounds = trigger.getBoundingClientRect();
      drag = { pointer: event.pointerId, x: event.clientX, y: event.clientY, left: bounds.left, top: bounds.top };
      trigger.setPointerCapture(event.pointerId);
    });
    trigger.addEventListener("pointermove", (event) => {
      if (drag?.pointer !== event.pointerId) return;
      const x = event.clientX - drag.x;
      const y = event.clientY - drag.y;
      if (!ignorePointerClick && Math.hypot(x, y) < 6) return;
      ignorePointerClick = true;
      moveTo(drag.left + x, drag.top + y);
    });
    const endDrag = (event) => {
      if (drag?.pointer === event.pointerId) drag = undefined;
    };
    trigger.addEventListener("pointerup", endDrag);
    trigger.addEventListener("pointercancel", endDrag);
    trigger.addEventListener("click", (event) => {
      if (event.detail && ignorePointerClick) return;
      void open().catch(() => {
        if (disposed) return;
        trigger.textContent = "打开失败，点此重试";
        trigger.focus();
      });
    });

    return {
      open,
      close,
      dispose() {
        if (disposed) return;
        disposed = true;
        close();
        window.removeEventListener("resize", resize);
        host.remove();
      }
    };
  }

  globalThis.JobsIMHostChat = Object.freeze({ mount, mountPanel });
})();
