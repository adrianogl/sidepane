const reduceMotion = matchMedia("(prefers-reduced-motion: reduce)").matches;
const clock = document.querySelector("[data-clock]");
const cursor = document.querySelector("[data-cursor]");
const ipad = document.querySelector("[data-ipad]");
const startedAt = performance.now();

const formatClock = elapsed => {
  const ms = Math.floor(elapsed);
  const minutes = String(Math.floor(ms / 60000)).padStart(2, "0");
  const seconds = String(Math.floor(ms / 1000) % 60).padStart(2, "0");
  return `${minutes}:${seconds}.${String(ms % 1000).padStart(3, "0")}`;
};

const ease = t => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);

const cycle = 3600;
const from = { left: 24, top: 44 };
const to = { left: 82, top: 50 };

const frame = now => {
  const elapsed = now - startedAt;
  clock.textContent = formatClock(elapsed);

  const phase = (elapsed % cycle) / cycle;
  const travel = Math.min(1, Math.max(0, (phase - 0.15) / 0.5));
  const eased = ease(travel);
  cursor.style.left = `${from.left + (to.left - from.left) * eased}%`;
  cursor.style.top = `${from.top + (to.top - from.top) * eased}%`;
  ipad.classList.toggle("lit", travel > 0.75);

  requestAnimationFrame(frame);
};

if (reduceMotion) {
  cursor.style.left = `${to.left}%`;
  cursor.style.top = `${to.top}%`;
  ipad.classList.add("lit");
} else {
  requestAnimationFrame(frame);
}
