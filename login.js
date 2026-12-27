/* Поведение формы и связь с персонажами. */

/* ДЕМО. Здесь подключается настоящий вход: замените checkLogin на запрос к своему серверу. */
const DEMO = { email: 'anna@gmail.com', password: 'runaway' };
async function checkLogin(email, password) {
  await new Promise((r) => setTimeout(r, 180));
  return email.trim().toLowerCase() === DEMO.email && password === DEMO.password;
}

const form = $('form'), email = $('email'), password = $('password');
const emailField = $('emailField'), passwordField = $('passwordField');
const suggest = $('suggest'), reveal = $('reveal'), submit = $('submit'), remember = $('remember'), message = $('message');
$('greeting').textContent = greeting();

const validEmail = (v) => /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(v.trim());

/* ---------- «Запомнить на 30 дней»: хранится только e-mail ---------- */
const STORE = 'login.email';
function savedEmail() {
  try {
    const s = JSON.parse(localStorage.getItem(STORE));
    return s && s.until > Date.now() ? s.email : null;
  } catch { return null; }
}
function storeEmail(value) {
  try {
    if (remember.checked) localStorage.setItem(STORE, JSON.stringify({ email: value, until: Date.now() + 30 * 864e5 }));
    else localStorage.removeItem(STORE);
  } catch { /* хранилище недоступно — вход работает и без него */ }
}
suggest.textContent = savedEmail() || DEMO.email;

/* ---------- куда смотрят персонажи, пока идёт ввод ---------- */
const ruler = document.createElement('canvas').getContext('2d');
function trackCaret() {
  const input = document.activeElement;
  if (input !== email && input !== password) { mood.watch = false; mood.caret = null; return; }
  const css = getComputedStyle(input), box = input.getBoundingClientRect();
  ruler.font = css.font;
  const shown = input.type === 'password' ? '•'.repeat(input.value.length) : input.value;
  const left = parseFloat(css.paddingLeft), width = Math.min(ruler.measureText(shown).width, box.width - left - parseFloat(css.paddingRight));
  mood.watch = true;
  mood.caret = toScene(box.left + left + width, box.top + box.height / 2);
}

const refresh = () => {
  const typed = email.value.trim().toLowerCase(), hint = suggest.textContent.toLowerCase();
  const open = document.activeElement === email && typed !== hint && hint.startsWith(typed);
  suggest.classList.toggle('open', open);
  if (!open) mood.peek = false;
  trackCaret();
};

function setError(on, text = '') {
  mood.error = on;
  if (on) mood.errorAt = performance.now();
  passwordField.classList.toggle('error', on);
  password.setAttribute('aria-invalid', on);
  message.textContent = text;
  form.classList.toggle('failed', on);
}
/* почта не похожа на адрес: рамка на поле почты и текст там же, где ошибка пароля */
function setEmailError(on) {
  mood.mail = on;
  if (on) mood.mailAt = performance.now();   // нажали «Войти» ещё раз — снова мотают головой
  if (on === emailField.classList.contains('error')) return;
  emailField.classList.toggle('error', on);
  email.setAttribute('aria-invalid', on);
  if (on) { setError(false, 'Введите правильный адрес почты'); email.setAttribute('aria-describedby', 'message'); }
  else { message.textContent = ''; email.removeAttribute('aria-describedby'); }
  form.classList.toggle('failed', on);
}
function leaveSuccess() {
  if (!mood.success) return;
  mood.success = false;
  submit.firstElementChild.textContent = 'Войти';
}

[email, password].forEach((input) => {
  input.addEventListener('focus', () => { mood.gossipUntil = 0; refresh(); });
  input.addEventListener('blur', refresh);
});

/* e-mail готов — фиолетовый с чёрным переглядываются */
const gossip = () => { mood.gossipUntil = performance.now() + 2200; };
let wasValid = false;
email.addEventListener('input', () => {
  leaveSuccess();
  setEmailError(false);
  const ok = validEmail(email.value);
  if (ok && !wasValid) gossip();
  else if (!ok) mood.gossipUntil = 0;
  wasValid = ok;
  refresh();
});

/* ошибка держится, пока пароль стирают, и снимается, когда набирают новый */
let lastLength = 0;
password.addEventListener('input', () => {
  leaveSuccess();
  if (mood.error && (password.value.length > lastLength || !password.value)) setError(false);
  lastLength = password.value.length;
  refresh();
});

/* ---------- подсказка e-mail ---------- */
suggest.addEventListener('pointerenter', () => { mood.peek = true; });
suggest.addEventListener('pointerleave', () => { mood.peek = false; });
suggest.addEventListener('pointerdown', (e) => e.preventDefault());   // поле не теряет фокус
suggest.addEventListener('click', () => {
  email.value = suggest.textContent;
  setEmailError(false);
  wasValid = true;
  emailField.classList.add('pour');
  gossip();
  refresh();
});
email.addEventListener('animationend', () => emailField.classList.remove('pour'));

/* ---------- показать / скрыть пароль ---------- */
reveal.addEventListener('pointerdown', (e) => e.preventDefault());
reveal.addEventListener('click', () => {
  mood.revealed = !mood.revealed;
  const { selectionStart: a, selectionEnd: b } = password;
  password.type = mood.revealed ? 'text' : 'password';
  if (document.activeElement === password) password.setSelectionRange(a, b);
  reveal.setAttribute('aria-pressed', mood.revealed);
  reveal.setAttribute('aria-label', mood.revealed ? 'Скрыть пароль' : 'Показать пароль');
  trackCaret();
});

/* глаз в поле: зрачок следит за мышью, при ошибке округляется, при показе пароля закрывается */
const lid = { top: new Spring(-5.4, 26, 0.8), bottom: new Spring(5.4, 26, 0.8), lash: new Spring(0, 26, 0.8), x: new Spring(0, 24, 1), y: new Spring(0, 24, 1) };
const iris = $('iris'), lids = $('lids'), lidShape = $('lidShape'), lashes = $('lashes');
onFrame.push((now, dt) => {
  const shut = mood.revealed, wide = mood.error;
  lid.top.to = shut ? 4.6 : wide ? -8 : -5.4;
  lid.bottom.to = shut ? 5 : wide ? 8 : 5.4;
  lid.lash.to = shut ? 1 : 0;
  const box = reveal.getBoundingClientRect(), c = toScene(box.left + box.width / 2, box.top + box.height / 2);
  lid.x.to = pointer.seen ? 2.7 * Math.tanh((pointer.x - c.x) / 30) : 0;
  lid.y.to = pointer.seen ? (wide ? 2.2 : 1.2) * Math.tanh((pointer.y - c.y) / 30) : 0;
  Object.values(lid).forEach((s) => { for (let i = 0; i < 4; i++) s.step(dt / 4); });
  const almond = `M-6.4,0C-3.5,${n(lid.top.v)} 3.5,${n(lid.top.v)} 6.4,0C3.5,${n(lid.bottom.v)} -3.5,${n(lid.bottom.v)} -6.4,0Z`;
  lids.setAttribute('d', almond);
  lidShape.setAttribute('d', almond);
  iris.setAttribute('transform', `translate(${n(lid.x.v)} ${n(lid.y.v)})`);
  iris.style.display = lid.top.v > 2.5 ? 'none' : '';
  const k = clamp(lid.lash.v, 0, 1.3);
  lashes.style.display = k < 0.1 ? 'none' : '';
  lashes.setAttribute('d', [[-4.6, 1.8, -1.6, 2.1], [-1.7, 3.3, -0.6, 2.6], [1.7, 3.3, 0.6, 2.6], [4.6, 1.8, 1.6, 2.1]]
    .map(([x, y, dx, dy]) => `M${x},${y}l${n(dx * k)},${n(dy * k)}`).join(''));
});

/* ---------- отправка ---------- */
form.addEventListener('submit', async (e) => {
  e.preventDefault();
  if (submit.classList.contains('busy') || mood.success) return;
  if (!validEmail(email.value)) { setEmailError(true); email.focus(); return; }
  mood.gossipUntil = 0;
  submit.classList.add('busy');
  let ok = false, text = 'Неверный пароль';
  try { ok = await checkLogin(email.value, password.value); } catch { text = 'Не удалось войти, попробуйте ещё раз'; }
  submit.classList.remove('busy');
  if (!ok) { setError(true, text); password.focus(); return; }
  setError(false, 'Вы вошли');
  storeEmail(email.value.trim());
  if (mood.revealed) reveal.click();
  document.activeElement.blur();
  mood.success = true;
  submit.firstElementChild.textContent = 'Добро пожаловать!';
  celebrate();
  fireworks();
  /* здесь переход на главную: location.href = '/' */
});

/* ДЕМО: эти две ссылки пока никуда не ведут */
['forgot', 'signup'].forEach((id) => $(id).addEventListener('click', (e) => e.preventDefault()));

refresh();
