// Draaien: npx tsx supabase/tests/passwords.test.ts
import { isEasyToGuess } from "../functions/_shared/passwords.ts";
const weak = ["password1234", "Password2026!", "qwertyuiop12", "123456789012", "aaaaaaaaaaaa", "abcabcabcabc",
  "1q2w3e4r5t6y", "iloveyou1234", "Welkom123456", "focusblok2026", "zxcvbnm12345", "liverpool123", "11111111111111"];
const strong = ["lange zin met paard 42", "een ander goed wachtwoord", "nieuwe lange zin 77", "demo wachtwoord 2026",
  "Tr0mbone-Fiets-Kaas", "correct horse battery staple", "mijnhondheetbobbie"];
let fails = 0;
for (const w of weak) if (!isEasyToGuess(w)) { console.log("NIET GEWEIGERD:", w); fails++; }
for (const s of strong) if (isEasyToGuess(s)) { console.log("TEN ONRECHTE GEWEIGERD:", s); fails++; }
console.log("fouten:", fails);
