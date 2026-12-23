import "./style.css";
import { ArcApp } from "./ui/app";

const canvas = document.querySelector<HTMLCanvasElement>("#game");
const ui = document.querySelector<HTMLDivElement>("#ui");
if (!canvas || !ui) throw new Error("Arc failed to mount");
const app = new ArcApp(canvas, ui);
app.start();

declare global {
  interface Window {
    __ARC__?: ArcApp;
  }
}
window.__ARC__ = app;
