const reduceMotion = matchMedia("(prefers-reduced-motion: reduce)").matches;
const msLabel = document.querySelector("[data-ms]");
const frameLabel = document.querySelector("[data-frame]");
const sweep = document.querySelector("[data-sweep]");

const baseMs = 12348;
const baseFrame = 495;
const framesPerSecond = 60;
const sweepCycleMs = 2000;

const clock = totalMs => {
  const minutes = String(Math.floor(totalMs / 60000)).padStart(2, "0");
  const seconds = String(Math.floor(totalMs / 1000) % 60).padStart(2, "0");
  const millis = String(totalMs % 1000).padStart(3, "0");
  return `${minutes}:${seconds}.${millis}`;
};

const render = elapsed => {
  msLabel.textContent = clock(baseMs + Math.floor(elapsed));
  frameLabel.textContent = `frame ${baseFrame + Math.floor((elapsed * framesPerSecond) / 1000)}`;
  sweep.style.setProperty("--x", ((elapsed % sweepCycleMs) / sweepCycleMs).toFixed(4));
};

if (msLabel && frameLabel && sweep) {
  if (reduceMotion) {
    render(0);
  } else {
    const startedAt = performance.now();
    const tick = now => {
      render(now - startedAt);
      requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  }
}
