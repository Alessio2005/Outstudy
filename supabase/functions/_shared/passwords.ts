// Wachtwoordregels (NIST SP 800-63B): 12-128 tekens, geen samenstellingseisen, maar wel weigeren wat makkelijk te
// raden is: toetsenbord- en cijferreeksen, herhalingen, en bekende woorden met alleen cijfers/tekens eromheen.
// Kortere wachtwoorden weigert de lengte-eis al, dus een lange lijst uitgelekte wachtwoorden is niet nodig.

const SEQUENCES = [
  "01234567890", "09876543210", "abcdefghijklmnopqrstuvwxyz", "zyxwvutsrqponmlkjihgfedcba",
  "qwertyuiop", "poiuytrewq", "asdfghjkl", "lkjhgfdsa", "zxcvbnm", "mnbvcxz", "azertyuiop", "qwertzuiop",
  "1q2w3e4r5t6y7u8i9o0p", "1qaz2wsx3edc4rfv5tgb6yhn", "qazwsxedcrfvtgbyhn", "zaq1xsw2cde3vfr4", "qweasdzxc",
];

const COMMON_WORDS = [
  "password", "passw0rd", "wachtwoord", "welkom", "welcome", "iloveyou", "ikhouvanjou", "letmein", "admin",
  "administrator", "qwerty", "azerty", "monkey", "dragon", "football", "voetbal", "soccer", "baseball",
  "basketball", "princess", "sunshine", "superman", "batman", "spiderman", "starwars", "pokemon", "minecraft",
  "fortnite", "roblox", "playstation", "xbox", "nintendo", "liverpool", "manchester", "barcelona", "realmadrid",
  "ajax", "feyenoord", "psv", "chelsea", "arsenal", "juventus", "trustno1", "whatever", "freedom", "shadow",
  "master", "hello", "hallo", "secret", "geheim", "changeme", "default", "computer", "internet", "google",
  "focusblok", "focus", "schermtijd", "studeren", "school", "huiswerk", "linkedin", "facebook", "instagram",
  "tiktok", "snapchat", "harrypotter", "lordoftherings", "summer", "winter", "zomer", "lente", "herfst",
  "love", "liefde", "lovely", "loveyou", "jesus", "christ", "god", "amsterdam", "rotterdam", "nederland",
];

function isRepetition(s: string): boolean {
  for (let unit = 1; unit <= 6 && unit <= s.length / 2; unit++) {
    if (s.length % unit === 0 && s.slice(0, unit).repeat(s.length / unit) === s) return true;
  }
  return false;
}

/** Haalt stukken van 3+ tekens weg die in een toetsenbord- of alfabetreeks voorkomen. */
function stripSequences(s: string): string {
  let rest = s;
  for (let len = Math.min(rest.length, 26); len >= 3; len--) {
    for (let i = 0; i + len <= rest.length; ) {
      const part = rest.slice(i, i + len);
      if (SEQUENCES.some((seq) => seq.includes(part))) {
        rest = rest.slice(0, i) + rest.slice(i + len);
      } else {
        i++;
      }
    }
  }
  return rest;
}

export function isEasyToGuess(password: string): boolean {
  const lowered = password.toLowerCase();
  if (new Set(lowered).size < 4 || isRepetition(lowered)) return true;
  if (stripSequences(lowered).length < 4) return true;
  // Alleen letters overhouden: "Password2026!!" -> "password"
  const letters = lowered.replace(/[^a-z]/g, "");
  if (letters.length === 0) return stripSequences(lowered.replace(/[^0-9]/g, "")).length < 6;
  if (isRepetition(letters)) return true;
  for (const word of COMMON_WORDS) {
    let rest = letters;
    while (rest.includes(word)) rest = rest.replace(word, "");
    if (rest.length < 3) return true; // alleen bekende woorden + cijfers/tekens
  }
  return false;
}

export function passwordProblem(password: unknown, username?: string): string | null {
  if (typeof password !== "string") return "Kies een wachtwoord van minimaal 12 tekens.";
  const length = [...password].length;
  if (length < 12) return "Kies een wachtwoord van minimaal 12 tekens.";
  if (length > 128) return "Een wachtwoord mag maximaal 128 tekens zijn.";
  if (isEasyToGuess(password)) return "Dit wachtwoord is te makkelijk te raden. Kies iets anders.";
  if (username && password.toLowerCase().includes(username.toLowerCase())) {
    return "Je wachtwoord mag je gebruikersnaam niet bevatten.";
  }
  return null;
}
