// Läuft mit node hinter Treffer.js, Runden.js, Rechnen.js und Programmierer.js (siehe rechner_test.sh).
const f = [];
const gleich = (name, ist, soll) => { if (ist !== soll) f.push(name + ": " + JSON.stringify(ist) + " ≠ " + JSON.stringify(soll)); };
// Wissenschaftlich, ohne eval
gleich("Klammer ergänzt", rechne("2*(3+4", true, 0), 14);
gleich("Klammer zu viel", rechne("3)", true, 0), null);
gleich("schöne Zeichen", rechne("8×3−2÷4", true, 0), 23.5);
gleich("sin Grad", rechne("sin(30", true, 0), 0.5);
gleich("Fakultät", rechne("5!", true, 0), 120);
gleich("ans", rechne("ans*2", true, 21), 42);
gleich("kein Code", rechne("alert(1)", true, 0), null);
gleich("kein Code 2", rechne("this.constructor", true, 0), null);
gleich("warum null", warum("5/0"), "null");
gleich("warum klammer", warum("(1))"), "klammer");
gleich("warum offen", warum("5+"), "offen");
gleich("warum gut", warum("5/0,5"), "");
gleich("zeige de", zeige(1234567.5, true, true, -1), "1.234.567,5");
gleich("zeige en ohne Trenner", zeige(1234567.5, false, false, -1), "1234567.5");
gleich("zeige fest 2", zeige(2 / 3, true, true, 2), "0,67");
gleich("zeige negativ", zeige(-1500, true, true, -1), "−1.500");
gleich("zeige klein", zeige(4.956186e-8, true, true, -1), "4,956186 × 10⁻⁸");
gleich("kurz", kurz(39.37007874015748, true, true), "39,3701");
gleich("schoen", schoen("8*3-2/asin(1e-3)"), "8×3−2÷sin⁻¹(1e-3)");
// Programmierer gegen BigInt
const P = (e, b, w, v) => { const r = prechne(e, b, w, v); return r.fehler ? "!" + r.fehler : ptext(r.wert, b, w, v, false); };
for (const [e, b, w, v, soll] of [["0xff+1", 10, 8, false, "0"], ["255", 10, 8, true, "-1"], ["-1", 16, 64, false, "FFFFFFFFFFFFFFFF"], ["-7/2", 10, 32, true, "-3"], ["-7%3", 10, 32, true, "-1"], ["1<<63", 10, 64, true, "-9223372036854775808"], ["FF&0F", 16, 16, false, "F"], ["~0", 10, 16, false, "65535"], ["-8>>1", 10, 32, true, "-4"], ["0b1010^0b0110", 10, 8, false, "12"], ["(3+4", 10, 32, true, "7"], ["5/0", 10, 32, true, "!null"], ["256", 10, 8, false, "!gross"], ["18446744073709551615", 10, 64, false, "18446744073709551615"], ["12", 2, 8, false, "!zeichen"], ["2×3−1", 10, 8, false, "5"], ["-128", 10, 8, true, "-128"]])
    gleich("P " + e + " b" + b + " w" + w, P(e, b, w, v), soll);
const M = 1n << 64n; let x = 7;
const rnd = () => { x = (x * 1103515245 + 12345) % 2147483648; return x; };
const big = () => (BigInt(rnd()) << 33n) ^ (BigInt(rnd()) << 11n) ^ BigInt(rnd());
for (let k = 0; k < 200; k++) {
    const a = big() % M, b = (big() % M) || 1n, sa = a.toString(16), sb = b.toString(16);
    for (const [op, fn] of [["+", (p, q) => (p + q) % M], ["-", (p, q) => ((p - q) % M + M) % M], ["*", (p, q) => (p * q) % M], ["/", (p, q) => p / q], ["%", (p, q) => p % q], ["&", (p, q) => p & q], ["|", (p, q) => p | q], ["^", (p, q) => p ^ q]])
        gleich(sa + op + sb, P(sa + op + sb, 16, 64, false), fn(a, b).toString(16).toUpperCase());
}
gleich("gruppiert bin", ptext(prechne("255", 10, 16, false).wert, 2, 16, false, true), "0000 0000 1111 1111".replace(/^0000 0000 /, ""));
gleich("bit kippen", ptext(pkippe(prechne("0", 10, 8, false).wert, 7), 10, 8, true, false), "-128");
console.log(f.length ? f.slice(0, 10).join("\n") : "gut");
