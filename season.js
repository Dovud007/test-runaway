/* Время года по месяцу: зима — с декабря, весна — с марта, лето — с июня, осень — с сентября.
   Выбор в переключателе запоминается до следующего времени года по календарю, потом окно снова меняется само.
   Посмотреть любое без запоминания: index.html?season=winter, spring, summer или autumn. Подключается до отрисовки, чтобы страница не мигала. */
const SEASONS = ['winter', 'spring', 'summer', 'autumn'];
const seasonNow = () => SEASONS[Math.floor(((new Date().getMonth() + 1) % 12) / 3)];
let SEASON, SPRING, SUMMER, AUTUMN;
function setSeason(name) {
  SEASON = name; SPRING = name === 'spring'; SUMMER = name === 'summer'; AUTUMN = name === 'autumn';
  document.documentElement.dataset.season = name;
}
function rememberSeason(name) {
  try {
    if (name === seasonNow()) localStorage.removeItem('login.season');
    else localStorage.setItem('login.season', JSON.stringify({ season: name, during: seasonNow() }));
  } catch { /* не запомнится, но переключится */ }
}
setSeason((() => {
  const asked = new URLSearchParams(location.search).get('season'); if (SEASONS.includes(asked)) return asked;
  try { const saved = JSON.parse(localStorage.getItem('login.season')); if (saved?.during === seasonNow() && SEASONS.includes(saved.season)) return saved.season; } catch { /* хранилище недоступно */ }
  return seasonNow();
})());
/* землю и холмы нужной темы начинаем загружать сразу, не дожидаясь остальной страницы */
for (const part of ['ground', 'hills']) document.head.append(Object.assign(document.createElement('link'), { rel: 'preload', as: 'image', fetchPriority: 'high', href: `img/${SEASON}/${part}-${document.documentElement.dataset.theme}.webp` }));

const greeting = () => (SPRING ? 'С весной!' : SUMMER ? 'Привет, лето!' : AUTUMN ? 'Привет, осень!' : 'С зимой!');
