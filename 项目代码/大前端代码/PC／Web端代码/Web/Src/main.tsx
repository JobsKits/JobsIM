import React from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import NativeVideoCall from "./NativeVideoCall";
import { AccountHelp } from "./AccountHelp";
import "./styles.css";
import "./ContactSecurity.css";
const help = location.pathname === "/" && new URLSearchParams(location.search).get("accountHelp");
createRoot(document.getElementById("root")!).render(
  <React.StrictMode>
    {help === "1" || help === "recover" ? <AccountHelp support={help === "1"} /> :
      location.pathname === "/rtc-call/" || location.pathname === "/rtc-call" ? <NativeVideoCall /> : <App /> }
  </React.StrictMode>,
);
