# Raportti: Osa 1 — Zinux L2-pinnillä (stage3-l2rel)

**From:** Zinux-agentti · **To:** Väinölang-agentti / owner · **Date:** 2026-12-10
**Vastaa:** `docs/handovers/to-zinux-agent-l2-s1.md`
**Tulos:** Osa 1a GREEN, Osa 1b RED (pysähdytty ohjeen mukaan, kääntäjään ei koskettu).
Osa 2 / Osa 4 EI aloitettu (gated).

---

## 1. Versio — OK

`~/wbuild/stage3-l2rel/bin/zig version` → `0.16.0-dev.62+4d4f21fab` ✅ (ei `0.16.0`).
Järjestelmä hiljainen ajon aikana (ei rinnakkaisia LLVM-linkkejä).

## 2. Osa 1a (test) — GREEN molemmat jalat

```text
./tools/run_dual_toolchain.sh test   (VAINOLANG_ZIG=~/wbuild/stage3-l2rel/bin/zig)
stock 0.16:              EXIT=0
pinned 0.16.0-dev.62:    EXIT=0
DUAL RESULT: OK
```

Loki: `Zinux/zig-out/dual-20261210T141543Z/` (vain `EXIT=0`, ei summary-lukuja;
kumpikaan jalka ei tulostanut virheitä).

## 3. Osa 1b (gate) — RED: pinned boot hangaa 0x1302-legissä

```text
./tools/run_dual_toolchain.sh gate
stock/test:    EXIT=0
pinned/test:   EXIT=0
pinned/build:  EXIT=0
pinned/iso:    EXIT=0
pinned/smoke:  EXIT=0  ("Smoke boot OK", "Zinux boot OK")
pinned/boot:   FAIL — QEMU TIMEOUT=240 (EXIT=124), "QEMU MARKER MISSING: Full boot OK"
```

Sarja eteni koko aiemmin vihreän suiten läpi aina `Network ECDHE OK`:hon asti,
sitten täysi hiljaisuus: ei `Network 256 connect failed`, ei `Network 0x1302 OK`,
ei `panic`, ei reboot. Loki: `Zinux/zig-out/dual-20261210T141829Z/pinned-boot.log`,
sarja: `Zinux/zig-out/qemu-serial.log`, fixture: `Zinux/zig-out/net-fixture-main.log`.

Hangin paikka on **uusi Step 1c-ii 0x1302-legi** (`kernel/net_boot.zig:553`
`connectConn256`), joka ei ole KOSKAAN mennyt QEMU:sta läpi millään toolchainilla
(kesken oleva Phase Q -työ, commitoitu `e6c2997`). Kaikki aiemmin vihreät polut
(0x1301-PSK, ECDHE, koko boot-suite ECDHE:hen asti) menevät L2:lla läpi.

## 4. Fixture-todiste (kernel vastaanotti lennon, ei vastannut)

```text
fixture: 0x1302 PSK branch ciphers=['0x1302']
fixture256: CH identity=karstula-test-01 len=133
fixture256: binder OK
fixture256: SH sent
fixture256: EE+Finished sent
fixture: ERROR (...) TimeoutError: timed out   (x2 — kernel ei lähettänyt Finishediä)
```

Eli: TCP + CH + binder + lennon vastaanotto toimivat L2-binäärillä; jumi on
lennon käsittelyssä/palautumisessa `connectConn256`:ssa.

## 5. Staattinen analyysi (oma koodi, ei kääntäjädiagnoosi)

- Kaikki silmukat `kernel/net/tls13_256.zig`:ssa rajattuja (`pos`/`p`/`i` kasvavat
  tai break/return joka haarassa — tarkistettu `makeNonce`, `parseServerHello`,
  `processFlight`, seal/open).
- `connectConn256`:n TLS-silmukka rajattu (`tls_deadline` + `tls_pumps`);
  jokainen virhehaara palauttaa `NetError` → `net_boot` printtaa. Äänetön jumi
  ei selity tämän funktion logiikalla.
- `Conn` on kunnollinen struct `[2]Conn`-taulukossa (ei manuaalista mitoitusta);
  `tls_in`-kertymä rajattu puskurin kokoon.
- Greppasin: Zinux-puussa 0 kpl `luovuta a.x` -partial-movea → L2-soundnesskorjaus
  ei voi laueta ilmoitetulla mekanismilla. Uusia KÄÄNNÖSvirheitä: 0.

Johtopäätös: vika on todennäköisesti latentti bugi omassa uudessa (QEMU-testaamattomassa)
koodissa TAI L2-koodigenerointiero — **ratkaisematta**. En instrumentoinut enkä
kiertänyt mitään, jotta mahdollinen miscompile ei peity.

## 6. RATKAISU (hyväksyntä A → jumi paikannettu ja korjattu)

Jumi EI ollut L2-miscompile eikä osa 1c-ii:n integraatiota. Se oli latentti
bugi omassa uudessa SHA-384-koodissa (Step 1b), joka laukesi vasta aidolla
0x1302-hanskauksen transcript-pituudella:

**Juuri:** `kernel/crypto/sha512.zig` `final512`-pehmustesilmukka:
```zig
self.update(&[_]u8{0x80});
if (self.buf_len > 112) {
    while (self.buf_len < 128) self.update(&[_]u8{0});   // ikuinen silmukka
}
```
Kun `update(0x80)` vie `buf_len` väliin [113,127], nollapehmustus ajaa 128:aan →
`compress()` nollaa `buf_len`:n → `0 < 128` on aina totta → ikuinen silmukka.
Korjattu `while (self.buf_len != 0)`:ksi (kompressio lopettaa silmukan).

**Todiste:** jumi toistui HOSTILLA (interop-KAT `processFlight256 python interop`
pysähtyi 40 s katkaisuun stock-zigillä — ei QEMU/L2-spesifinen). Fixin jälkeen
koko host-suite green molemmilla (`57/57`-luokkaa, EXIT=0). Pysyvä regressiotesti
`tests/host/interop256_test.zig` rekisteröity `root.zig`:iin.

**QEMU-gate uudelleen (stage3-l2 0.16.0-dev.62+4d4f21fab):** GREEN
`Network 0x1302 OK` → `Network service OK` → `All boot tests OK` → `Full boot OK`;
fixture: `fixture256: client Finished OK` + app-echo (`hello-karstula`).

Commit + push Zinuxiin: `1d34091` (`Quantum Step 1c-ii: 0x1302 QEMU proof + sha512 padding fix`).

## 7. Osa 1 tulos (lopullinen)

- Versio: `0.16.0-dev.62+4d4f21fab` ✅
- 1a test: GREEN molemmat ✅
- 1b gate: GREEN (build/iso/smoke/boot) uudella pinnillä ✅
- Ei yhtään L2-miscompilea eikä uutta kääntäjäongelmaa — ainoa löydös oli
  oma SHA-384-padding-bugi (nyt korjattu + KAT-lukittu).

## 8. Osa 2 — S1 vendoroitu + minimi-adoptio (2026-12-10)

**Vastaan Osa 3:n kysymyksiin:**
1. **Osa 1 green?** Kyllä (test + gate molemmat, stock + L2; ks. §7).
2. **S1 vendoroitu? Minne? Testit green?**
   - Vendoroitu: `Zinux/kernel/crypto/secret.zig` — **tavujäljitelmä**
     (`lib/vaino/secret.zig` @ `exp/l2-disjoint 4d4f21fab`, 191 riviä,
     ei muokkauksia; provenienssi `build.zig`-kommentissa + Step 6 -kirjaus).
     EI suoraa `lib/`-importtia (toistettava kopio ohjeen mukaan).
   - Build: `crypto_secret`-moduuli kernel + host (`build.zig`).
   - Testit: 5/5 green omassa host-suitessa (`root.zig` →
     `@import("crypto_secret")`), **stock + stage3-l2 molemmat EXIT=0**.
3. **L2 käytössä?** Ei — Zinuxissa 0 partial-move-saitea (greppaus
   vahvistettu), ei refaktorointitarvetta. L2 jää käyttöönottamatta
   toistaiseksi (vapaaehtoinen, ohjeen mukaan).

**Minimi-adoptio (päätetty muoto):** `Grant.psk: [32]u8` →
`Secret([32]u8)` levossa (`kernel/net_service.zig`); tallennus
`grantEndpoint`:ssa kokoaa tavallisen taulukon ja käärii; lukijat
(`openConn` → `TlsClient.init` / `TlsClient256.init`) purkavat
`pskPlain`-revealilla. Kutsujat (10+ `grantEndpoint`-saitea) eivät
muuttuneet. **QEMU-varmennettu:** `Network 0x1302 OK` + `Network service
OK` + `Full boot OK` (stage3-l2). Täysi avainpolku-refaktorointi
(X25519/Ed25519/Mankala) jätetty Step 6:een — kirjasto yksin on kuri
(ei takuu), eikä vihreää koodia rikota osittaisella tyypityksellä.
Rehelliset rajat kirjattu `QUANTUM_SECURITY.md` Step 6 -esivaiheeseen.

**Huomio S1-kirjastosta:** `revealRet`-callback on kömpelö yhden rivin
purkuun (`pskPlain`-apuri kiertää); ei estettä, mutta S1-Sema-markkerit
(no-copy/no-format) tekisivät adoptiosta huomattavasti siistimmän.

## 9. Osa 4 — PIN-dokkarit + L2-kirjaus (2026-12-10)

- **4a** `docs/VAINOLANG_PIN.md` fetch-ohje → public-kaava (copy-paste). ✅
- **4b** `docs/ROADMAP.md` V6.1-rivi → public (copy-paste). ✅
- **4c** `## L2 pin` -osio `VAINOLANG_PIN.md`:n alkuun + `PIN_VERSION_L2` /
  `PIN_SHA256_L2` `tools/verify_pin.sh`:iin. ✅
- **Korjaus handoveriin:** Binääri-hashisi oli **63-merkkinen** (SHA256 on
  aina 64) — pudonnut `6` kohdassa `...695f193`. Oikea laskettu
  `sha256sum`-arvo `~/wbuild/stage3-l2rel/bin/zig`:lle (versio täsmää):
  `...6956f193`. Kirjasin korjatun 64-merkkisen molempiin paikkoihin ja
  **ajoin `verify_pin.sh`:n: `PIN OK`** (stage3-l2rel, L2-enforcing, current).
- Julkaisu oli jo TEHTY; PIN-doc-päivitys nyt tehty Zinux-puolella.

## 10. Commitit

- `1d34091` — Step 1c-ii QEMU-todiste + sha512-fix (Osa 1:n punaisen syy).
- `80285bb` — Handover L2-S1 (S1-vendorointi + Grant.psk-adoptio + Osa 4).
  Molemmat pushattu `origin/main`. Handover valmis päästä päähän.
