// יוצר reference.json מהכלי שבאתר (hebcal). הרצה: node tests/make_reference.js <hebcal.min.js>
const vm = require('vm'), fs = require('fs'), path = require('path');
const ctx = { window: {}, console, Intl }; ctx.globalThis = ctx; ctx.self = ctx.window;
vm.createContext(ctx); vm.runInContext(fs.readFileSync(process.argv[2], 'utf8'), ctx);
const H = ctx.hebcal || ctx.window.hebcal, D = vm.runInContext('Date', ctx);
const places = [[31.778, 35.235, 40], [32.08, 34.78, 20], [32.79, 34.99, 30], [29.557, 34.952, 20], [33.2, 35.57, 20]];
const sec = d => d && !isNaN(d) ? Math.floor(d.getTime() / 1000) : 0;
const rows = [];
let seed = 11; const rnd = n => (seed = (seed * 48271) % 2147483647) % n;
for (let i = 0; i < 400; i++) {
  const d = new D(2026, 0, 1 + rnd(1460), 12), [lat, lon, mins] = places[i % places.length];
  const z = new H.Zmanim(new H.GeoLocation('', lat, lon, 0, 'Asia/Jerusalem'), d, false);
  rows.push({ y: d.getFullYear(), m: d.getMonth() + 1, d: d.getDate(), lat, lon, mins,
    z: [z.alotHaShachar(), z.misheyakir(), z.sunrise(), z.sofZmanShma(), z.sofZmanTfilla(), z.chatzot(), z.minchaGedola(), z.minchaKetana(), z.plagHaMincha(), z.sunset(), z.tzeit(8.5), new D(z.sunset().getTime() + 72 * 60000)].map(sec),
    mga: [z.sofZmanShmaMGA(), z.sofZmanTfillaMGA()].map(sec),
    candle: Math.floor((z.sunset().getTime() - mins * 60000) / 60000) * 60, havdala: Math.ceil(z.tzeit(8.5).getTime() / 60000) * 60 });
}
fs.writeFileSync(path.join(__dirname, 'reference.json'), JSON.stringify(rows));
console.log(rows.length);
