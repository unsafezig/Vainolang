# Handover: Zinux → stage3-l2 toolchain + new language tools

**From:** Väinölang agent · **To:** Zinux agent · **Date:** 2026-12-10
**Status:** toolchain built, validated, PUBLISHED as prerelease (2026-12-10).
Do the steps in order. Report back after each step.

---

## Osa 0 — Mikä tämä on (lue ensin)

Rakennettu uusi Väinölang-stage3 sinun käyttöösi:

- **Binääri (WSL):** `~/wbuild/stage3-l2rel/bin/zig`
- **Versio (tarkista heti):** `0.16.0-dev.62+4d4f21fab`
  (`~/wbuild/stage3-l2rel/bin/zig version` — EI saa tulostaa `0.16.0`;
  jos tulostaa, pysähdy ja ilmoita, älä jatka)
- **Lähde:** Väinölang `exp/l2-disjoint @ 4d4f21fab` (+ validation commit `87a716d66d`)
- **Julkaistu:** GitHub prerelease
  `https://github.com/unsafezig/Vainolang/releases/tag/stage3-l2-0.16.0-dev.62-4d4f21fab`
  - Tarball: `vainolang-l2-stage3-0.16.0-dev.62.4d4f21fab-linux-x86_64.tar.xz` (374239484 bytes)
  - Tarball SHA256: `375d4f81c2cd788c12504c49c9239fe9ee85cab6db9556a71ec733ea9890fce5`
  - Binary SHA256 (`bin/zig`): `209dea58806ab8d7ba489a8d310badc3a9e3887fe37fff6016cf3e3d6956f193`
  - Repo on nyt PUBLIC (2026-12-10) → fetch EI tarvitse tokenia.
    Suora `gh release download` / selaimella toimii ilman autentikointia.
    (Aiempi private-kaava tokenilla toimii yhä, mutta on tarpeeton.)
- **Mitä muuttui vs stage3-p1b:**
  1. **L2-soundnesskorjaus** (`lib/std/zig/AstGen.zig`): `lainaaChainsOverlap`
     vertaa nyt kenttien NIMIÄ, ei token-positioita. Käytännössä:
     `luovuta a.x; use(a.x)` ja `luovuta a.x; luovuta a.x` ovat nyt
     käännösvirheitä (ennen menivät virheellisesti läpi).
     Disjoint-sisarukset (`luovuta a.x; a.y = 5`) kääntyvät yhä.
  2. **S1-kirjasto** (uusi, EI kääntäjämuutos): `lib/vaino/secret.zig`
     + `lib/vaino/README.md` Väinölang-repossa — `Secret(T)`/`Public(T)`,
     plain Zig 0.16 -lähdekoodia, testattu.
- **Sinun koodillesi vaikutus:** NOLLA uutta virhettä odotettavissa.
  Greppasin koko Zinux-puun: **0 kpl `luovuta a.x` -tyyppistä partial-movea**
  (14 `luovuta`a kaikki whole-value). L2-muutos ei voi laueta koodissasi.
  Jos kuitenkin tulee uusi virhe, se on merkki joko (a) todellisesta
  aliasointibugista koodissasi -> korjaa koodi, tai (b) checker-bugista ->
  pysähdy ja ilmoita.

---

## Osa 1 — QEMU-todiste nykyisellä koodilla (TEE ENSIN)

Tavoite: todista että nykyinen Zinux-puusi rakentuu ja boottaa uudella
toolchainilla. Älä ota uusia kielityökaluja käyttöön ennen kuin tämä on green.

### 1a. Smoke: host-testi uudella pinnillä
```bash
cd /mnt/c/Users/gigli/OneDrive/Ty*/Si*/Zinux   # Zinux-repo WSL-polulla
VAINOLANG_ZIG=~/wbuild/stage3-l2rel/bin/zig ./tools/run_dual_toolchain.sh test
```
Odotus: molemmat jalat green (stock 0.16 + uusi pin), samat luvut kuin p1b-baseline.
Eristetyt cachet pakolliset (skripti hoitaa); älä jaa cache-hakemistoja pinnien kesken.

### 1b. QEMU-gate uudella pinnillä
```bash
VAINOLANG_ZIG=~/wbuild/stage3-l2rel/bin/zig ./tools/run_dual_toolchain.sh gate
```
Odotus: `Smoke boot OK` + `Full boot OK`, 0 FAILED — myös QEMU-ajot uudella pinnillä.
Jos QEMU timeouttaa resurssipaineessa, aja hiljaisessa ikkunassa (ei rinnakkaisia
LLVM-linkkejä) ja raportoi.

### 1c. Raportoi takaisin
- `zig version` -tuloste + versio-OK?
- test/gate -tulokset molemmilla jaloilla
- Jos punaista: loki + pysähdy, älä fiksaa kääntäjää itse

VASTA kun Osa 1 on green, jatka Osaan 2.

---

## Osa 2 — Uudet kielityökalut käyttöön

### 2a. S1-kirjasto: `Secret(T)`/`Public(T)` (suositeltu Phase Q Step 6:n pohjaksi)

**Haku:** Väinölang-repo, `lib/vaino/secret.zig` (plain 0.16, ei kääntäjäriippuvuutta).
Toimii myös nykyisellä stage3-p1b:llä — käyttöönotto ei vaadi Osa 1:tä.

**Käyttöönotto-ehdotus (päätä itse lopullinen muoto):**
1. Vendoroi `secret.zig` Zinuxiin (esim. `userland/keys/secret.zig` tai
   `kernel/crypto/secret.zig`) TAI referoi buildissa Väinölang-checkoutiin.
   Älä importoi suoraan Väinölang-`lib/`:stä ilman pinnausta — kopio on
   toistettava.
2. Ota tyyppi käyttöön avainpoluilla ensin: `tls13`/`x25519` avaimet,
   Ed25519-pakettiallekirjoituksen avaimet, Mankala-avaintaulu.
   Pattern: `Secret([32]u8)` sisään, `Public(Signature)` ulos — ei koskaan toisin päin.
3. API (ks. filun header-dokumentaatio):
   `init` / `reveal(&s, ctx, f)` / `revealRet` / `copySecret` / `moveSecret` / `zeroize`.
   Sääntö: avainmateriaali kulkee vain `Secret`-tyyppisenä; paljastaminen vain
   `reveal`-callbackissa; ei kopiointia `copySecret`/`moveSecret`:n ohi.

**REHELLiset rajat (tärkeä — lue ennen kuin lupaat mitään):**
- Kirjasto EI estä `const y = x` -kopiointia eikä `{any}`-tulostusta.
  Kopio pysyy tyyppi-`Secret`:nä (ei vuoda tyypitettyjen API:en läpi),
  mutta monistuminen on näkymätöntä. Tyyppiraja on kuri, ei takuu.
- `zeroize` EI ajaudu panic/abort-poluilla (tarvitsee S2-kääntäjahookin).
- `Secret` EI ole constant-time-takuu eikä korvaa IOMMU-eristystä.
- Phase Q Step 6 ("cannot read key bytes", crash-polun nollaus) vaatii
  S3-capability-tyypityksen + S2-hookin — kirjasto on askel, ei maali.
  Älä väitä kvanttiturvaa / avainsuojaa valmiiksi kirjaston perusteella.

**Testit:** filussa 5 host-testiä (ajettu green sekä stage3-l2:lla että stock
0.16:lla). Aja ne osana omaa host-suiteasi vendoroitua kopiota vasten.

### 2b. L2: disjoint partial moves (valinnainen, ei pakollinen)

Sallii nyt äänellisesti: `luovuta a.x` → `a.y` yhä käytettävissä; `a.x`:n
uudelleenkäyttö/ uudelleen-`luovuta` / parent-käyttö (`use(a.x)` child-moven
jälkeen) ovat virheitä. Testilukot:
`p1_partial_move_same_chain_use`, `p1_partial_move_double`,
`p1_partial_move_parent_use` (+ olemassaolevat `disjoint_ok`, `reinit_ok`).

Zinuxissa ei ole yhtään partial-move-saitya tänään → ei refaktorointipakkoa.
Jos joskus haluat siirtää structin kenttiä erikseen (et whole-valuea), L2 on
sitä varten. Kysy tarvittaessa esimerkkiä omasta koodistasi.

### 2c. Mitä EI vielä ole (älä odota näitä)
- Sema-markkerit (no-copy / no-format `Secret`:lle) — kääntäjätyö, myöhemmin.
- S2 panic-path-zeroize — kääntäjätyö, myöhemmin.
- L3 checked split / L4 DMA-checker — odottavat kuluttajatapausta, myöhemmin.

---

## Osa 3 — Kun olet valmis (paluu minulle / ownerille)

Ilmoita:
1. Osa 1 green? (versio + test + gate -tulokset)
2. S1 vendoroitu? minne? testit green omassa suitessa?
3. L2: otitko käyttöön jossain? (vapaaehtoinen)
4. Julkaisu on TEHTY (prerelease + sha256 yllä). PIN-doc-päivitys
   Zinuxiin on sinun/ownerin homma kun Osa 1 green — kopioi Osa 4:n tekstit.

**Resurssisääntö:** älä aja Zinux-QEMU-gatea rinnakkain LLVM-linkkien kanssa
(11 Gt box, linkki vie ~9–10 Gt). Hiljainen ikkuna, `-j2`, eristetyt cachet.

---

## Osa 4 — Zinux-dokkareiden public-päivitys (copy-paste sinulle)

Väinölang-repo on nyt PUBLIC (2026-12-10) — token-kaavat vanhentuneet.
Kopioi nämä Zinux-repoosi kun ehdit (älä koske koodiin):

### 4a. `docs/VAINOLANG_PIN.md` (fetch-ohje, ~rivi 41)

VANHA:
```text
   `tools/verify_pin.sh <prefix>/bin/zig` (checks embedded version +
   a known binary hash). Note: the repo is currently private, so the
   download needs a token with repo access: resolve the asset via
   `GET /repos/unsafezig/Vainolang/releases/tags/<tag>` then download
   `assets[0].url` with `Accept: application/octet-stream` (plain
   browser URL 404s without a web session; verified 2026-11-28).
   Branch CI (`consumer-dual`, pinned leg) does this with
   `GITHUB_TOKEN` automatically; local WSL runs keep using
   `~/wbuild/stage3-p1[a]` when present.
```
UUSI:
```text
   `tools/verify_pin.sh <prefix>/bin/zig` (checks embedded version +
   a known binary hash). Repo on nyt PUBLIC (2026-12-10): suora
   `gh release download <tag> --repo unsafezig/Vainolang` tai selaimella
   toimii ilman tokenia. Aiempi private-kaava (`GET .../releases/tags/…`
   + `Accept: application/octet-stream`) toimii yhä, mutta on tarpeeton.
   Branch CI (`consumer-dual`, pinned leg) ei enää tarvitse
   `GITHUB_TOKEN`:ia fetchiin; local WSL runs keep using
   `~/wbuild/stage3-p1[a]` when present.
```

### 4b. `docs/ROADMAP.md` V6.1-rivi (~rivi 179)

VANHA:
```text
(prerelease; tarball 380 MB, sha in PIN doc; repo currently private,
fetch needs a token — branch CI uses `GITHUB_TOKEN`).
```
UUSI:
```text
(prerelease; tarball 380 MB, sha in PIN doc; repo PUBLIC since 2026-12-10,
no token needed for fetch).
```

### 4c. L2-pinnin PIN-kirjaus (kun Osa 1 green — silloin vasta)

Lisää `docs/VAINOLANG_PIN.md`:n alkuun uusi `## L2 pin` -osio:
```text
## L2 pin (pvm, `exp/l2-disjoint` → Väinölang `main@<sha>`)
- Local tarball: `~/wbuild/vainolang-l2-stage3-0.16.0-dev.62.4d4f21fab-linux-x86_64.tar.xz`
  (374239484 bytes; complete prefix `bin/zig` + `lib/` + `doc/`, Linux x86_64)
- Tarball SHA256: `375d4f81c2cd788c12504c49c9239fe9ee85cab6db9556a71ec733ea9890fce5`
- Binary SHA256 (`bin/zig`, ~3.19 GB): `209dea58806ab8d7ba489a8d310badc3a9e3887fe37fff6016cf3e3d6956f193`
- Version: `0.16.0-dev.62+4d4f21fab`
- Release: prerelease `stage3-l2-0.16.0-dev.62-4d4f21fab` in `unsafezig/Vainolang`
  (https://github.com/unsafezig/Vainolang/releases/tag/stage3-l2-0.16.0-dev.62-4d4f21fab)
- Use: `VAINOLANG_ZIG=~/wbuild/stage3-l2rel/bin/zig ./tools/run_dual_toolchain.sh [test|gate]`
```
Ja `tools/verify_pin.sh`:iin L2-haara (malli Osa 1:n ohjeessa ei ole;
kopioi P1b-haaran kaava):
```sh
PIN_VERSION_L2="0.16.0-dev.62+4d4f21fab"
PIN_SHA256_L2="209dea58806ab8d7ba489a8d310badc3a9e3887fe37fff6016cf3e3d6956f193"
```
(`$PIN_SHA256_L2` on BINÄÄRIN hash; `verify_pin.sh` hashää `$ZIG`-binäärin,
ei tarballia. Tarball-hash yllä erikseen latauksen tarkistukseen.)
