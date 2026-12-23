// יוצר Sources/shabbat.json: שם השבת והערות, מאותו קוד כמו בדפי השבת באתר. הרצה: node tests/make_parsha.js <hebcal.min.js> <kodesh-shabat.js>
const vm = require('vm'), fs = require('fs'), path = require('path');
const ctx = { window: {}, console, Intl, module: { exports: {} } }; ctx.globalThis = ctx; ctx.self = ctx.window;
vm.createContext(ctx); vm.runInContext(fs.readFileSync(process.argv[2], 'utf8'), ctx);
const H = ctx.hebcal || ctx.window.hebcal, D = vm.runInContext('Date', ctx);
ctx.module = { exports: {} }; vm.runInContext(fs.readFileSync(process.argv[3], 'utf8'), ctx);
const core = ctx.module.exports.core(H), out = {};
for (let f = new D(2026, 0, 2, 12); f.getFullYear() < 2046; f.setDate(f.getDate() + 7)) {
  const w = core.week(31.778, 35.235, new D(f), 40);
  out[w.sat.getFullYear() * 10000 + (w.sat.getMonth() + 1) * 100 + w.sat.getDate()] = [w.title, ...w.notes];
}
fs.writeFileSync(path.join(__dirname, '..', 'Sources', 'shabbat.json'), JSON.stringify(out));
console.log(Object.keys(out).length, JSON.stringify(Object.values(out).slice(0, 4)));
