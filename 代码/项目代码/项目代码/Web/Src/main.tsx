import React from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import NativeVideoCall from "./NativeVideoCall";
import "./styles.css";
createRoot(document.getElementById("root")!).render(
  <React.StrictMode>
    {location.pathname === "/rtc-call/" || location.pathname === "/rtc-call" ? <NativeVideoCall /> : <App /> }
  </React.StrictMode>,
);
