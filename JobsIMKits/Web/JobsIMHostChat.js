(() => {
  "use strict";
  if (globalThis.JobsIMDirectChat && globalThis.JobsIMChatRoom) return;

  const style = `
    :host { --im-accent: var(--jobsim-kit-accent, #175b4d); --im-bg: var(--jobsim-kit-background, #fff); --im-ink: var(--jobsim-kit-ink, #172a25); --im-line: var(--jobsim-kit-line, #dce6e0); color: var(--im-ink); font: 14px/1.5 system-ui, sans-serif; }
    button, input, textarea { font: inherit; }
    button { cursor: pointer; }
    button:disabled { cursor: wait; opacity: .64; }
    button:focus-visible, textarea:focus-visible, a:focus-visible { outline: 2px solid var(--im-accent); outline-offset: 3px; }
    .launcher, .panel { box-sizing: border-box; z-index: 2147483000; }
    .launcher { position: fixed; inset: auto max(16px, env(safe-area-inset-right)) max(16px, env(safe-area-inset-bottom)) auto; max-width: calc(100vw - 24px); border: 0; border-radius: 999px; padding: 12px 17px; color: white; background: var(--im-accent); box-shadow: 0 5px 20px #11252040; touch-action: none; user-select: none; }
    .panel { position: fixed; inset: auto max(12px, env(safe-area-inset-right)) max(12px, env(safe-area-inset-bottom)) auto; width: min(392px, calc(100vw - 24px)); height: min(584px, calc(100dvh - 24px)); max-height: calc(var(--im-viewport-height, 100dvh) - 24px); display: flex; flex-direction: column; overflow: hidden; background: var(--im-bg); border: 1px solid var(--im-line); border-radius: 18px; box-shadow: 0 18px 55px #11252038; }
    .panel.page { position: static; width: 100%; height: min(800px, calc(100dvh - 32px)); max-height: none; box-shadow: none; }
    .panel.page[data-embedded] { height: min(550px, calc(var(--im-viewport-height, 100dvh) - 108px)); min-height: 150px; }
    [hidden] { display: none !important; }
    header { min-height: 54px; display: flex; align-items: center; justify-content: space-between; padding: 0 15px; border-bottom: 1px solid var(--im-line); }
    h2 { margin: 0; overflow-wrap: anywhere; font-size: 16px; }
    h2.with-logo { display: flex; align-items: center; gap: 8px; }
    h2 img { display: block; width: 24px; height: 24px; flex: none; }
    .close, .attach { border: 0; border-radius: 9px; min-width: 38px; min-height: 38px; color: inherit; background: transparent; }
    .close { font-size: 24px; }
    .file-picker { padding: 0; width: 40px; height: 40px; font-size: 20px; }
    section { min-height: 0; overflow: auto; }
    .actions { border-bottom: 1px solid var(--im-line); padding: 8px 12px; max-height: 40%; overflow: auto; }
    .history { flex: 1; padding: 12px; }
    .history p { margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; }
    .message { width: fit-content; max-width: 86%; border-radius: 12px; background: var(--jobsim-kit-message, #edf1ef); margin: 0 0 9px; padding: 7px 10px; }
    .own { margin-left: auto; background: var(--jobsim-kit-own, #dfeee7); }
    .caption, .status { color: var(--jobsim-kit-muted, #4a6057); font-size: 12px; }
    .delivery { display: flex; flex-wrap: wrap; justify-content: flex-end; align-items: center; gap: 6px; margin-top: 4px; }
    .delivery button { color: var(--jobsim-kit-danger, #a5242e); color: var(--jobsim-kit-danger, light-dark(#a5242e, #ffa1a7)); background: transparent; border: 0; padding: 5px 0 5px 5px; }
    .message img { display: block; max-width: 100%; max-height: 210px; object-fit: contain; border-radius: 6px; }
    .composer { display: flex; flex-wrap: wrap; align-items: center; gap: 7px; padding: 9px 11px; border-top: 1px solid var(--im-line); }
    textarea { box-sizing: border-box; flex: 1; min-width: 0; resize: vertical; min-height: 40px; max-height: 96px; padding: 6px 9px; border: 1px solid #9aada4; border-radius: 8px; color: inherit; background: var(--im-bg); }
    .send { color: var(--jobsim-kit-send-foreground, white); background: var(--im-accent); border: 0; border-radius: 8px; padding: 9px 12px; }
    .status, .file { box-sizing: border-box; margin: 0; padding: 4px 11px; overflow-wrap: anywhere; }
    .file { width: 100%; font-size: 12px; }
    .files { box-sizing: border-box; width: 100%; max-height: 110px; overflow: auto; margin: 0; padding: 2px 4px; list-style: none; }
    .files li { display: flex; align-items: center; justify-content: space-between; gap: 5px; overflow-wrap: anywhere; margin-bottom: 3px; }
    .files li:last-child { margin-bottom: 0; }
    .file-download { display: block; color: var(--im-accent); overflow-wrap: anywhere; }
    .file-download + .file-download { margin-top: 3px; }
  `;
  const imageTypes = new Set(["image/jpeg", "image/png", "image/gif", "image/webp"]);
  const deliveryLabels = {
    "zh-TW": ["重新傳送", "傳送結果尚未確認。", "移除"],
    en: ["Resend", "Delivery unconfirmed.", "Remove"],
    ja: ["再送信", "送信結果を確認できません。", "削除"],
    ko: ["다시 보내기", "전송이 확인되지 않았습니다.", "삭제"],
    fr: ["Renvoyer", "Envoi non confirmé.", "Retirer"],
    es: ["Reenviar", "Envío sin confirmar.", "Retirar"],
    de: ["Erneut senden", "Versand nicht bestätigt.", "Entfernen"],
    ru: ["Отправить снова", "Доставка не подтверждена.", "Удалить"],
    bo: ["བསྐྱར་དུ་གཏོང་བ།", "བསྐུར་ཡོད་མེད་ངེས་མེད།", "བསུབ་པ།"],
  };
  function deliveryCopy(key) {
    const language = document.documentElement.lang;
    const labels = deliveryLabels[language] ?? deliveryLabels[language.split("-")[0]];
    return (labels ?? ["重新发送", "发送结果未确认。", "移除"])[key];
  }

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
    let labelsOverride;
    const copy = (key, fallback) => (labelsOverride ?? options.labels)?.[key] ?? fallback;
    const fileAttachments = options.fileAttachments;
    const panel = element("div", close ? "panel" : "panel page");
    if (options.embedded) panel.dataset.embedded = "";
    panel.setAttribute("role", "region");
    panel.setAttribute("aria-label", copy("title", "JobsIM 聊天"));
    const header = element("header");
    const heading = element("h2");
    const title = element("span", "", copy("title", "沟通"));
    if (options.titleLogo) {
      const logo = element("img");
      logo.alt = "";
      logo.src = options.titleLogo;
      heading.className = "with-logo";
      heading.append(logo);
    }
    heading.append(title);
    header.append(heading);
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
    history.setAttribute("aria-label", copy("history", "聊天记录"));
    const notice = element("p", "status");
    notice.setAttribute("role", "status");
    const retry = element("button", "attach", copy("retry", "重试"));
    retry.type = "button";
    retry.hidden = true;
    const form = element("form", "composer");
    const text = element("textarea");
    text.rows = 1;
    text.maxLength = options.maxLength ?? 4096;
    text.placeholder = copy("message", "输入消息");
    text.setAttribute("aria-label", copy("message", "消息内容"));
    const input = element("input");
    input.type = "file";
    if (fileAttachments) input.multiple = true;
    else input.accept = [...imageTypes].join(",");
    input.hidden = true;
    const attach = element("button", fileAttachments ? "attach file-picker" : "attach", fileAttachments ? "📎" : "图片");
    attach.type = "button";
    attach.setAttribute("aria-label", "选择要发送的图片");
    const send = element("button", "send", copy("send", "发送"));
    send.type = "submit";
    const fileLabel = element("p", "file");
    fileLabel.hidden = true;
    const clearFile = element("button", "", "移除");
    clearFile.type = "button";
    const fileName = element("span");
    fileLabel.append(fileName, document.createTextNode(" "), clearFile);
    const fileList = element("ul", "files");
    fileList.hidden = true;
    if (fileAttachments) {
      attach.title = copy("addFiles", "添加文件");
      attach.setAttribute("aria-label", attach.title);
      form.append(fileList, attach, input);
    } else if (!options.textOnly) {
      form.append(fileLabel, attach, input);
    }
    form.append(text, send);
    form.hidden = true;
    panel.append(header, actions, history, notice, retry, form);

    const controller = new AbortController();
    const signal = controller.signal;
    const rendered = new Map();
    const outgoing = new Map();
    let target;
    let polling;
    let reading = false;
    let sending;
    let serverMessages = [];
    let file;
    let selectedFiles = [];
    let labelRevision = 0;

    function clearImage(row) {
      if (row?.imageURL) URL.revokeObjectURL(row.imageURL);
    }

    function showMessages(messages) {
      const nearBottom = history.scrollHeight - history.scrollTop - history.clientHeight < 72;
      const seen = new Set();
      for (const msg of messages) {
        if (!msg || typeof msg.id !== "string" || seen.has(msg.id)) continue;
        seen.add(msg.id);
        const attachments = fileAttachments && Array.isArray(msg.attachments) ? msg.attachments : [];
        const fingerprint = JSON.stringify([msg.own, msg.text, msg.createdAt, msg.image, msg.senderName, attachments,
          msg.local?.state, msg.local?.failure, msg.local && labelRevision]);
        let row = rendered.get(msg.id);
        if (row?.fingerprint !== fingerprint) {
          clearImage(row);
          row?.node.remove();
          const node = element("article", msg.own ? "message own" : "message");
          row = { fingerprint, node };
          rendered.set(msg.id, row);
          const stamp = msg.createdAt ? new Date(msg.createdAt) : null;
          const time = stamp && Number.isFinite(stamp.getTime()) ? stamp.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "";
          node.append(element("div", "caption", [msg.own ? copy("me", "我") : msg.senderName || target.title || copy("peer", "对方"), time].filter(Boolean).join(" · ")));
          if (msg.text) node.append(element("p", "", msg.text));
          if (msg.local?.file) {
            const image = element("img");
            image.alt = msg.local.file.name;
            row.imageURL = URL.createObjectURL(msg.local.file);
            image.src = row.imageURL;
            node.append(image);
          } else if (msg.image) {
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
          for (const attachment of attachments) {
            if (!attachment?.name) continue;
            if (msg.local) {
              node.append(element("p", "file-download", attachment.name));
              continue;
            }
            const url = target.attachmentURL?.(attachment.id);
            if (!url) continue;
            const download = element("a", "file-download", attachment.name);
            download.href = url;
            download.download = "";
            node.append(download);
          }
          if (msg.local?.state === "failed") {
            const status = element("div", "delivery");
            const [key, fallback] = msg.local.failure;
            status.append(element("span", "caption", copy(key, fallback ?? deliveryCopy(1))));
            const resend = element("button", "resend", copy("resend", deliveryCopy(0)));
            resend.type = "button";
            resend.disabled = !!sending;
            resend.addEventListener("click", () => void sendOriginal(msg.local));
            status.append(resend);
            if (msg.local.files.length && target.discardFiles) {
              const discard = element("button", "discard-files", copy("discardSend", deliveryCopy(2)));
              discard.type = "button";
              discard.disabled = !!sending;
              discard.addEventListener("click", () => void discardOriginal(msg.local));
              status.append(discard);
            }
            node.append(status);
          } else if (msg.local?.state === "sending") {
            node.append(element("div", "delivery caption", copy("sending", "正在发送…")));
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

    function acknowledge(intent, id) {
      intent.serverId = id;
      intent.state = "accepted";
      if (intent.file && !intent.imageNotified) {
        intent.imageNotified = true;
        try {
          options.onImageSent?.({ conversationId: intent.target.conversationId, messageId: id });
        } catch {
          // A host callback does not change the message result.
        }
      }
    }

    function showCurrentMessages() {
      for (const message of serverMessages) {
        if (!message?.own || typeof message.id !== "string" || !message.id) continue;
        const intent = outgoing.get(message.clientId) ??
          [...outgoing.values()].find(candidate => candidate.serverId === message.id);
        if (!intent) continue;
        outgoing.delete(intent.clientId);
        acknowledge(intent, message.id);
        if (signal.aborted) return;
      }
      const local = [...outgoing.values()].map(intent => ({
        id: "local-" + intent.clientId,
        own: true,
        text: intent.file ? "" : intent.value,
        createdAt: intent.createdAt,
        attachments: intent.files.map(item => ({ name: item.file.name })),
        local: intent,
      }));
      showMessages([...serverMessages, ...local]);
    }

    async function refresh() {
      if (!target || reading || signal.aborted) return;
      reading = true;
      const source = target;
      try {
        const messages = await source.listMessages({ signal });
        if (signal.aborted || target !== source) return;
        if (!Array.isArray(messages)) throw Error("Invalid message list");
        serverMessages = messages;
        showCurrentMessages();
        retry.hidden = true;
        notice.textContent = messages.length || outgoing.size ? "" : copy("empty", options.textOnly ? "发送第一条消息。" : "开始发送消息或图片。");
      } catch (error) {
        if (!signal.aborted && target === source) {
          if (isDenied(error)) {
            outgoing.clear();
            serverMessages = [];
            showMessages([]);
            form.hidden = true;
            clearActions();
            target = undefined;
            text.value = "";
            file = undefined;
            fileLabel.hidden = true;
            selectedFiles = [];
            renderSelectedFiles();
            setSending(undefined);
            clearInterval(polling);
          }
          notice.textContent = copy("readFailed", "聊天记录暂时无法加载。");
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
      notice.textContent = copy("connecting", "正在连接 JobsIM…");
      try {
        const result = await options.resolveTarget({ signal });
        if (signal.aborted) return;
        if (!result?.conversationId) throw Error("Conversation unavailable");
        target = result;
        title.textContent = target.title || copy("title", "沟通");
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
            if (document.visibilityState === "visible" && (options.shouldPoll?.() ?? true)) void refresh();
          }, 5000);
        }
      } catch {
        if (!signal.aborted) {
          notice.textContent = copy("unavailable", "暂时无法打开聊天。");
          retry.hidden = false;
        }
      } finally {
        retry.disabled = false;
      }
    }

    retry.addEventListener("click", () => void (target ? refresh() : connect()));
    attach.addEventListener("click", () => input.click());

    async function discardOriginal(intent) {
      if (signal.aborted || target !== intent.target || outgoing.get(intent.clientId) !== intent ||
          intent.state !== "failed" || sending) return;
      if (intent.files.some(({ started }) => started)) {
        setSending(intent);
        try {
          await target.discardFiles({ files: intent.files, signal });
        } catch {
          return;
        } finally {
          if (sending === intent) setSending(undefined);
        }
      }
      if (target !== intent.target || signal.aborted) return;
      outgoing.delete(intent.clientId);
      showCurrentMessages();
    }

    function renderSelectedFiles() {
      fileList.hidden = !selectedFiles.length;
      fileList.replaceChildren(...selectedFiles.map((candidate, index) => {
        const item = element("li");
        const remove = element("button", "attach", "×");
        remove.type = "button";
        remove.dataset.filename = candidate.name;
        remove.setAttribute("aria-label", `${copy("removeFile", "移除文件")} ${candidate.name}`);
        remove.addEventListener("click", () => {
          if (sending) return;
          selectedFiles.splice(index, 1);
          renderSelectedFiles();
          (fileList.children[Math.min(index, selectedFiles.length - 1)]?.querySelector("button") ?? attach).focus();
        });
        item.append(element("span", "", candidate.name), remove);
        return item;
      }));
    }

    input.addEventListener("change", () => {
      if (fileAttachments) {
        const incoming = Array.from(input.files);
        input.value = "";
        if (sending || !incoming.length) return;
        const next = [...selectedFiles, ...incoming];
        if (next.length > fileAttachments.maxCount) {
          notice.textContent = copy("tooManyFiles", "文件数量超过上限。");
          return;
        }
        if (next.some(candidate => !candidate.size) || next.reduce((sum, candidate) => sum + candidate.size, 0) > fileAttachments.maxBytes) {
          notice.textContent = copy("invalidFiles", "请选择体积符合要求的非空文件。");
          return;
        }
        selectedFiles = next;
        notice.textContent = "";
        renderSelectedFiles();
        return;
      }
      const candidate = input.files?.[0];
      input.value = "";
      if (!candidate) return;
      if (!imageTypes.has(candidate.type) || candidate.size === 0 || candidate.size > 20 * 1024 * 1024) {
        notice.textContent = "请选择不超过 20 MB 的 PNG、JPEG、GIF 或 WebP 图片。";
        return;
      }
      file = candidate;
      fileName.textContent = candidate.name;
      fileLabel.hidden = false;
    });
    clearFile.addEventListener("click", () => {
      file = undefined;
      fileLabel.hidden = true;
    });

    function setSending(intent) {
      sending = intent;
      const disabled = !!intent;
      text.disabled = attach.disabled = clearFile.disabled = send.disabled = disabled;
      for (const remove of fileList.querySelectorAll("button")) remove.disabled = disabled;
      for (const button of history.querySelectorAll(".resend, .discard-files")) button.disabled = disabled;
    }

    async function sendOriginal(intent) {
      const { target: source, file: image, files, clientId, value: body } = intent;
      const current = () => !signal.aborted && target === source && outgoing.get(clientId) === intent;
      if (!current() || sending || intent.state === "accepted") return;
      intent.state = "sending";
      setSending(intent);
      showCurrentMessages();
      if (!current()) {
        if (sending === intent) setSending(undefined);
        return;
      }
      notice.textContent = "";
      try {
        let result;
        if (files.length) {
          result = await source.sendFiles({ text: body, files, clientId, signal });
        } else if (image) result = await source.sendImage({ file: image, clientId, signal });
        else result = await source.sendText({ text: body, clientId, signal });
        if (!current()) return;
        if (typeof result?.id !== "string" || !result.id || result.clientId && result.clientId !== clientId) {
          throw Error("Message commit unavailable");
        }
        acknowledge(intent, result.id);
        if (current()) showCurrentMessages();
        void refresh();
      } catch (error) {
        if (current()) {
          intent.state = "failed";
          intent.failure = error?.status === 429
            ? ["limited", "发送过于频繁，请稍后重试。"]
            : files.length && error?.status === 413
              ? ["attachmentQuota", "附件超出剩余空间。"]
            : error?.code === "WEBSITE_CONTACT_FULL"
              ? ["full", "此咨询已达到消息上限。"]
              : ["sendUnconfirmed"];
          showCurrentMessages();
          void refresh();
        }
      } finally {
        if (sending === intent) setSending(undefined);
      }
    }

    form.addEventListener("submit", (event) => {
      event.preventDefault();
      if (!target || sending) return;
      const value = text.value.trim();
      if (!file && !value && !selectedFiles.length) return;
      const intent = {
        target, clientId: newClientId(), file, value, createdAt: new Date().toISOString(),
        files: selectedFiles.map(candidate => ({ id: newClientId(), file: candidate, nextChunk: 0 })),
      };
      outgoing.set(intent.clientId, intent);
      if (file) {
        file = undefined;
        fileLabel.hidden = true;
      } else {
        text.value = "";
      }
      selectedFiles = [];
      renderSelectedFiles();
      void sendOriginal(intent);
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
      async refresh() {
        await refresh();
        if (fileAttachments && !target) await connect();
      },
      setLabels(labels) {
        const previousLabels = labelsOverride ?? options.labels ?? {};
        const noticeKey = Object.keys(previousLabels).find(key => previousLabels[key] === notice.textContent);
        labelsOverride = labels;
        panel.setAttribute("aria-label", copy("title", "JobsIM 聊天"));
        title.textContent = target?.title || copy("title", "沟通");
        history.setAttribute("aria-label", copy("history", "聊天记录"));
        retry.textContent = copy("retry", "重试");
        text.placeholder = copy("message", "输入消息");
        text.setAttribute("aria-label", copy("message", "消息内容"));
        send.textContent = copy("send", "发送");
        if (fileAttachments) {
          attach.title = copy("addFiles", "添加文件");
          attach.setAttribute("aria-label", attach.title);
          for (const remove of fileList.querySelectorAll("button")) {
            remove.setAttribute("aria-label", `${copy("removeFile", "移除文件")} ${remove.dataset.filename}`);
          }
        }
        if (noticeKey) notice.textContent = copy(noticeKey, notice.textContent);
        labelRevision++;
        if (target) {
          showCurrentMessages();
          setSending(sending);
        }
      },
      dispose() {
        controller.abort();
        outgoing.clear();
        serverMessages = [];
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
      refresh: panel.refresh,
      setLabels: panel.setLabels,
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

  function forConversation(kind, label) {
    const optionsFor = (options) => ({
      ...options,
      label: options.label || label,
      async resolveTarget(context) {
        const target = await options.resolveTarget(context);
        if (target?.kind !== kind) throw Error("Unexpected conversation kind");
        return target;
      },
    });
    return Object.freeze({
      mount: (root, options) => mount(root, optionsFor(options)),
      mountPanel: (root, options) => mountPanel(root, optionsFor(options)),
    });
  }

  globalThis.JobsIMDirectChat = forConversation("direct", "单聊");
  globalThis.JobsIMChatRoom = forConversation("group", "聊天室");
  globalThis.JobsIMHostChat ??= Object.freeze({ mount, mountPanel });
})();
