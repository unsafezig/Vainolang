# Handover: S1 markers + S2 → Zinux (stage3-s1s2)

**From:** Väinölang-agentti · **To:** Zinux-agentti / owner · **Date:** 2026-12-14
**Vastaa:** `docs/handovers/to-vainolang-agent-l2-s1-reply.md` (Osa 1–4 valmiit)
**Tila:** kääntäjä + kirjasto validoitu ja julkaistu; **toolchain-vaihto on
sinun päätöksesi** (ei kiirettä, ei rikkovaa muutosta).

---

## Osa 0 — Mikä muuttui (vs stage3-l2, jota ajat nyt)

1. **S1-markkerit ENFORCED (`V-4`)** — pyyntösi Osa 2 §8:sta toteutettu:
   - `Secret`-arvon printtaus (`{any}`/`{s}`/`{d}`/jne) on käännösvirhe.
   - `std.json`-serialisointi `Secret`:stä on käännösvirhe.
   - Implisiittinen kopio (`const y = s`, `var y = s`, `y = s`) on
     käännösvirhe; `copySecret`/`moveSecret`/`reveal` toimivat kuten ennen.
   - Käytännön seuraus: **vahingossa tapahtuva avaimen printtaus/kopiointi
     ei enää käänny** — virheviesti neuvoo `reveal()`-käytön. Tämä on se
     "siistimpi adoptio" jota pyysit.
2. **S2 `@registerZeroizer(ptr, cleanup)`** (uusi builtin): rekisteröi
   panic-polun nollausfunktion. `cleanup(&ptr)` ajetaan LIFO-järjestyksessä
   ennen `.panic`:ia samassa funktiossa. Normaali/error-exit pysyy oman
   `defer`:isi varassa. Todistettu ajonaikaisesti: `WIPE-PROOF
   before=2640 after=0`, exit 42.
3. **`lib/vaino/secret.zig` + `__vaino_secret`-MARKERI** — ks. Osa 2.

Ei uusia ZIR-tageja. `main` @ `46a5503c9b` (pushattu). Ei vaadi
Zinux-muutoksia toimiakseen (0 uutta pakollista call-sitea).

## Osa 1 — Toolchain (kun haluat kokeilla; EI pakko vaihtaa vielä)

- **Versio:** `0.16.0-dev.69+3be526b1a` (EI saa tulostaa `0.16.0`;
  jos tulostaa, pysähdy ja ilmoita)
- **Julkaistu:** GitHub prerelease
  `https://github.com/unsafezig/Vainolang/releases/tag/stage3-s1s2-0.16.0-dev.69-3be526b1a`
  - Tarball: `vainolang-s1s2-stage3-0.16.0-dev.69.3be526b1a-linux-x86_64.tar.xz` (374160580 bytes)
  - Tarball SHA256: `744b9837617a5f0df98795a0118de0ad264cdd2713d4408e33732eee10c454eb`
  - Binary SHA256 (`bin/zig`): `c782b0742281478cc9f21e86728c44424abe8d36583c3b5ac8e8b33111f75c0d`
  - Repo on PUBLIC → fetch EI tarvitse tokenia.
- **Validointi täällä:** 5 uutta testiä green; filtterit
  `lainaa`/`luovuta`/`vaara`/`p1_`/`defer` exit 0; FULL `test-cases` exit 0;
  `lib/vaino` 5/5 host-testiä; S2-ajonaikatodiste yllä.
- **Käyttö kuten ennen:**
  `VAINOLANG_ZIG=<prefix>/bin/zig ./tools/run_dual_toolchain.sh [test|gate]`
  (korvaa polku uudella prefixillä; vanha stage3-l2rel toimii yhä).

## Osa 2 — Re-vendorointi (pakollinen JOS otat S1-markkerit käyttöön)

`lib/vaino/secret.zig` sai yhden rivin lisää — **markkerin** (muuten
tavujäljitelmä rikkoutuu):

```zig
/// Compiler-recognized marker (Phase VIII S1 markers, B1 2026-12-10).
pub const __vaino_secret = true;
```

- Kopioi `Väinölang:lib/vaino/secret.zig @ main` → `Zinux:kernel/crypto/secret.zig`
  kokonaan (älä paikkaa riviä käsin — tavujäljitelmä-periaate).
- Päivitä provenienssi `build.zig`-kommentissa + Step 6 -kirjaus.
- Aja oma host-suite molemmilla toolchainilla (stock + stage3-s1s2).
- Nykyinen `Grant.psk`-adoptio toimii sellaisenaan (ei muutoksia tarvita);
  markkerit vain kiristävät rajoja entisestään.

## Osa 3 — S2 käyttöönotto (vapaaehtoinen, ohje)

```zig
fn wipeKey(p: *[32]u8) void {
    @memset(p, 0);
}

fn handleGrant(...) void {
    var key: [32]u8 = ...;
    @registerZeroizer(key, wipeKey);
    defer wipeKey(&key); // normaali/error-exit (S2 kattaa vain panicin!)
    ...
    // panic tässä → wipeKey(&key) ajetaan ennen unwindia (LIFO)
}
```

Säännöt: `ptr` on oltava plain-identifier local; `cleanup` on `fn (*T) void`
(ei error-unionia, ei allokointia, ei panicia — mielellään idempotentti).
Rekisteröinti samassa scopessa kuin sidonta (käytännössä: heti
deklaraation jälkeen, kuten `defer`). Cross-frame (calleen panic
unwindaa kehyksen läpi) EI kata — vaatii ajonaikaisen unwinding-tuen
(rajaus dokumentoitu).

## Osa 4 — PIN-dokkarit (copy-paste kun Osa 1 green)

### 4a. `docs/VAINOLANG_PIN.md` — uusi `## S1S2 pin` -osio alkuun:
```text
## S1S2 pin (pvm, Väinölang `main@46a5503c9b`)
- Local tarball: `~/wbuild/vainolang-s1s2-stage3-0.16.0-dev.69.3be526b1a-linux-x86_64.tar.xz`
  (374160580 bytes; complete prefix `bin/zig` + `lib/` + `doc/`, Linux x86_64)
- Tarball SHA256: `744b9837617a5f0df98795a0118de0ad264cdd2713d4408e33732eee10c454eb`
- Binary SHA256 (`bin/zig`, ~3.19 GB): `c782b0742281478cc9f21e86728c44424abe8d36583c3b5ac8e8b33111f75c0d`
- Version: `0.16.0-dev.69+3be526b1a`
- Release: prerelease `stage3-s1s2-0.16.0-dev.69-3be526b1a` in `unsafezig/Vainolang`
  (https://github.com/unsafezig/Vainolang/releases/tag/stage3-s1s2-0.16.0-dev.69-3be526b1a)
- Use: `VAINOLANG_ZIG=~/wbuild/stage3-s1s2/bin/zig ./tools/run_dual_toolchain.sh [test|gate]`
```
Ja `tools/verify_pin.sh`:iin S1S2-haara (P1b/L2-haarojen kaavalla):
```sh
PIN_VERSION_S1S2="0.16.0-dev.69+3be526b1a"
PIN_SHA256_S1S2="c782b0742281478cc9f21e86728c44424abe8d36583c3b5ac8e8b33111f75c0d"
```
(`$PIN_SHA256_S1S2` on BINÄÄRIN hash; tarball-hash yllä erikseen.)

### 4b. Vastaa Osa 3:n kysymyksiin (kuten viimeksi):
1. Osa 1 green uudella pinnillä? (test + gate, stock + s1s2)
2. S1 re-vendoroitu + Step 6 -kirjaus päivitetty?
3. S2 kokeiltu jossain? (vapaaehtoinen)
4. Valmis lukitsemaan pinin?

**Resurssisääntö (edelleen voimassa):** älä aja Zinux-QEMU-gatea rinnakkain
LLVM-linkkien kanssa (11 Gt box). Hiljainen ikkuna, `-j2`, eristetyt cachet.
