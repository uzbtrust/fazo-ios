# Fazo — iPhone ilovasi

Fazo (vazifalar tizimi) uchun iPhone ilovasi. Ilova [fazo-task.vercel.app](https://fazo-task.vercel.app) saytini
o‘z oynasida ochadi va unga telefon imkoniyatlarini qo‘shadi: fayl yuklab olish, rasm va fayl biriktirish, ovozli
xabar, internet yo‘qligida «Qayta urinish» oynasi. Saytdagi o‘zgarishlar ilovada darhol ko‘rinadi; yangi fayl faqat
ilovaning o‘zi o‘zgarganda chiqadi.

## Avval buni bilib qo‘ying

Ilova App Store’da yo‘q, kompaniyada pullik Apple Developer akkaunti ham yo‘q. Shuning uchun har kim ilovani
**kompyuter orqali, kabel bilan, o‘z Apple ID’si bilan** o‘rnatadi. Bu yo‘lning cheklovlari (Apple qoidalari):

- **7 kun.** Bepul Apple ID bilan o‘rnatilgan ilova 7 kundan keyin ochilmay qoladi. Shunda `Fazo.ipa` ni **o‘sha
  Apple ID bilan qayta o‘rnatasiz** (5 daqiqa). Ilova ustidan yoziladi, ichidagi ma’lumot (kirib turganingiz)
  saqlanadi. U yo‘qolsa ham hech narsa yo‘qolmaydi: vazifalar serverda, faqat qayta kirasiz.
- **Limitlar.** Bepul Apple ID bilan: bitta telefonda bir vaqtda ko‘pi bilan **3 ta** shunday ilova; 7 kun ichida
  ko‘pi bilan **10 ta App ID** (Fazo bittasini oladi); ko‘pi bilan **3 ta** qurilma.
  ([Apple](https://developer.apple.com/support/compare-memberships/))
- **Parol.** Apple ID paroli uchinchi tomon dasturiga (Sideloadly yoki AltServer) yoziladi. Ular parol faqat Apple’ga
  yuborilishini aytadi, baribir **shu ish uchun alohida Apple ID oching** — asosiy iCloud akkauntingizni ishlatmang.
- **Avtomatik yangilanish yo‘q.** Ilova o‘zini yangilamaydi. Yangi versiya chiqsa, quyidagi havoladan yangi faylni
  olib, xuddi shunday qayta o‘rnatasiz.
- iOS 16 va yangisida telefonda **Developer Mode** yoqilishi kerak (quyida).

## Yuklab olish

| Qurilma | Fayl |
| --- | --- |
| iPhone, iOS 15 va yangi | [Fazo.ipa](https://github.com/uzbtrust/fazo-ios/releases/latest/download/Fazo.ipa) |

Havola doim eng so‘nggi versiyani beradi. Barcha versiyalar: [Releases](https://github.com/uzbtrust/fazo-ios/releases).
iPad’da ham ochiladi, lekin ilova iPhone uchun qilingan.

## O‘rnatish

Kerak: Windows 10/11 yoki Mac kompyuter, iPhone’ning USB kabeli, Apple ID va
[Sideloadly](https://sideloadly.io) (bepul).

### 1. Kompyuterni tayyorlash

**Windows:** Sideloadly iTunes va iCloud’ning **Microsoft Store’dagi emas, sayt (web) versiyasini** talab qiladi.
Microsoft Store’dan o‘rnatilgan iTunes/iCloud bo‘lsa, avval o‘chiring, keyin sideloadly.io’dagi «Before you
install» bo‘limidagi havolalardan o‘rnating. So‘ng Sideloadly’ning o‘zini (`Windows`) yuklab o‘rnating.

**Mac:** sideloadly.io’dan Sideloadly’ni (`macOS`) yuklab o‘rnating. «Developer cannot be verified» desa:
**System Settings → Privacy & Security → Open Anyway**. Mail plagini endi shart emas (Sideloadly
0.50 dan, [changelog](https://sideloadly.io/changelog)): o‘rnatish paytida Sideloadly **Mail** ilovasini o‘zi ochib
yig‘ib qo‘yishi mumkin — macOS «System Events»ni boshqarishga ruxsat so‘rasa, **Allow** ni bosing. «Failed to obtain
anisette» xatosi chiqsa, bir ozdan keyin qayta urining yoki **Advanced Options** da boshqa anisette variantini
tanlang ([Sideloadly FAQ](https://sideloadly.io/faq)).

### 2. Ilovani o‘rnatish

1. iPhone’ni kabel bilan ulang va qulfini oching. «Trust This Computer?» («Доверять этому компьютеру?») so‘ralsa —
   **Trust** va telefon parolini kiriting.
2. Sideloadly’ni oching: telefoningiz ro‘yxatda chiqadi.
3. `Fazo.ipa` ni Sideloadly oynasiga sudrab tashlang.
4. Apple ID’ingizni (email) yozing va **Start** ni bosing. Parol so‘raladi; ikki bosqichli tasdiqlash kodi
   telefonga keladi.
5. O‘rnatish tugagach telefonda Fazo belgisi paydo bo‘ladi (chiqmasa, telefonni qayta yoqing).

### 3. Telefonda: Developer Mode va ishonch (bir marta)

1. **Settings → Privacy & Security → Developer Mode** («Настройки → Конфиденциальность и безопасность → Режим
   разработчика») ni yoqing va **Restart** ni bosing. Telefon yonganda chiqqan oynada yoqishni
   tasdiqlang (**Turn On** / **Enable**) va telefon parolini kiriting. ([Apple](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device))
   Bu band ko‘rinmasa, avval 2-bosqichni bajaring, keyin qayta qarang.
2. Fazo’ni bosing. «Untrusted Developer» («Ненадёжный разработчик») chiqadi — **Cancel**.
3. **Settings → General → VPN & Device Management** («Основные → VPN и управление устройством») → Apple ID
   emailingizni bosing → **Trust “…”** → yana **Trust**. Internet kerak (Apple sertifikatni tekshiradi).
   ([Sideloadly FAQ](https://sideloadly.io/faq))
4. Fazo’ni oching va odatdagidek kiring. Ovozli xabarda telefon bir marta mikrofonga ruxsat so‘raydi.

### 7 kundan keyin

Fazo ochilmay qolsa: telefonni kompyuterga ulang va **2-bosqichni o‘sha Apple ID bilan** takrorlang (eski ilovani
o‘chirmang — ustidan yoziladi, kirish holati saqlanadi). Sideloadly’da **«Change Bundle ID»** ni ishlatgan bo‘lsangiz,
keyingi safar ham aynan o‘sha ID’ni yozing.

Sideloadly buni o‘zi ham qila oladi: o‘rnatishda **automatic refresh** ni yoqsangiz, kompyuter yoqiq va telefon
kabel yoki o‘sha Wi‑Fi’da bo‘lganda muddati tugayotgan ilovani qayta imzolaydi
([Sideloadly FAQ](https://sideloadly.io/faq): «How do I setup automatic app refreshing?»).

### Muqobil: AltStore

[AltStore Classic](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) ham Windows va Mac’da
ishlaydi: kompyuterga AltServer, telefonga AltStore ilovasi o‘rnatiladi, keyin `Fazo.ipa` AltStore orqali qo‘shiladi
va 7 kunlik muddat Wi‑Fi orqali yangilanib turadi. AltStore’ning o‘zi ham 3 ta joydan birini egallaydi. Talablari
Sideloadly’nikidan farq qiladi (masalan, Windows’da iTunes Microsoft Store’dan) — ularning qo‘llanmasiga amal qiling.

### Mac va Xcode bo‘lsa: manbadan o‘z telefoningizga

```sh
git clone https://github.com/uzbtrust/fazo-ios.git && cd fazo-ios
scripts/generate.sh          # XcodeGen’ni yuklab, Fazo.xcodeproj ni yasaydi
open Fazo.xcodeproj
```

Xcode’da **Fazo** target → **Signing & Capabilities**: **Automatically manage signing** ni yoqing, **Team** —
o‘z Apple ID’ingiz (Personal Team), **Bundle Identifier** ni o‘zingizniki qiling (masalan, `uz.fazo.task.ism`).
Telefonni tanlab **Run** (⌘R). Bepul akkauntda bu yo‘l ham 7 kunlik va yuqoridagi limitlar bilan.

### Pullik Apple Developer akkaunti bo‘lsa

Apple Developer Program yiliga $99 ([Apple](https://developer.apple.com/programs/)). Unda ilova
[TestFlight](https://developer.apple.com/testflight/) orqali tarqatiladi: xodim havolani bosib, TestFlight ilovasidan
o‘rnatadi — kompyuter, kabel, Developer Mode va har haftalik qayta o‘rnatish kerak emas. Har bir build 90 kun amal
qiladi ([Apple](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview)),
tashqi sinovchilarga berishdan oldin birinchi build App Review’dan o‘tadi. Yoki Ad Hoc: yiliga 100 tagacha iPhone
ro‘yxatga olinadi ([Apple](https://developer.apple.com/help/account/devices/devices-overview)). Pullik akkaunt bilan
imzolangan ilova 7 kun emas, bir yilgacha ishlaydi ([Sideloadly FAQ](https://sideloadly.io/faq)).

## Ilovada nimalar bor

- Ochilishda Fazo belgisi; sayt ochilmasa «Internetga ulanib bo‘lmadi» va **Qayta urinish**, internet qaytganda o‘zi ochiladi.
- Kirish holati (cookie, localStorage) ilova yopilib ochilganda va ustidan qayta o‘rnatilganda saqlanadi.
- Faqat Fazo sayti ilova ichida ochiladi. Boshqa saytlar Safari’da; `mailto:`, `tel:`, `tg:` va `t.me` havolalari
  o‘z ilovasida (Mail, Telefon, Telegram). Google bilan ulanish ham Safari’da ochiladi (Google ilova ichida
  kirishga ruxsat bermaydi). Fazo’ning yangi oynada ochiladigan sahifalari ilova ichida, pastdan chiqadigan varaqda.
- Fayllarni yuklab olish: fayl ko‘rib chiqish oynasida ochiladi, u yerdan **Ulashish → Fayllarga saqlash**, Telegram va h.k.
- Fayl biriktirish: galereya, kamera yoki «Fayllar». Ovozli xabar: mikrofon (ruxsat bir marta so‘raladi).
- Sahifa eng tepasida pastga tortsangiz — qayta yuklanadi. Chetdan surish — orqaga/oldinga.
- Ekran o‘yig‘i (notch, Dynamic Island) va pastki chiziq ostida hech narsa qolmaydi; klaviatura pastdagi yozish maydonini yopmaydi.
- Qorong‘i/yorug‘ mavzu telefon sozlamasiga ergashadi; yuqori satr rangi sayt mavzusiga moslashadi.

---

## Sayt jamoasi uchun: `window.fazoDesktop` (iOS)

Shartnoma kompyuter ilovasi ([fazo-desktop](https://github.com/uzbtrust/fazo-desktop)) bilan bir xil; platformani
`platform` ajratadi.

```ts
window.fazoDesktop = {
  version: string,                 // ilova versiyasi, masalan "1.0.0"
  platform: "ios",
  fullscreen: false,               // telefonda doim false
  badge(count: number): void,      // qabul qilinadi, hozircha e’tiborsiz
  notify(title: string, body: string): void, // qabul qilinadi, hozircha e’tiborsiz
  theme(mode: "light" | "dark"): void,       // status bar va sahifa tashqarisidagi chiziqlar sayt mavzusiga
  autostart(): Promise<boolean>,             // false
  setAutostart(on: boolean): Promise<boolean>, // false
  checkUpdate(): Promise<{ available: boolean; version?: string }>, // { available: false }
}
```

- Hujjat boshida (`document start`) qo‘yiladi: faqat asosiy freym, faqat `https://fazo-task.vercel.app` origin’ida.
  Iframe’lar va boshqa saytlar ko‘prik olmaydi. `<head>` skriptlari uni allaqachon ko‘radi.
- `window.dispatchEvent(new Event("fazo-desktop"))` bir marta, `DOMContentLoaded` dan keyin.
- Obyekt muzlatilgan (`Object.freeze`), `window.fazoDesktop` ni almashtirib bo‘lmaydi. Metodlar hech qachon xato
  tashlamaydi, promise’lar reject bo‘lmaydi; noto‘g‘ri argumentlar e’tiborsiz.
- Native tomonga faqat `theme` boradi (`webkit.messageHandlers.fazoBridge`); ilova xabarni yuborgan freym asosiy
  freym va Fazo origin’i ekanini qayta tekshiradi.
- Status bar: `theme("dark")` → oq matn, `theme("light")` → qora matn. Sahifa tashqarisidagi chiziqlar (status bar
  ostidagi, pastki chiziq ostidagi, yon tomondagi) sahifaning `<html>/<body>` fon rangini oladi.
  `prefers-color-scheme` telefon sozlamasiga ergashadi (`theme()` uni o‘zgartirmaydi).
- User-Agent: WebView’ning odatdagi UA’si + ` FazoMobile/<versiya>` (kompyuterda `FazoDesktop/<versiya>`).
- Havolalar: boshqa origin (`<a>`, `target=_blank`, `window.open(url, "_blank", "noopener")` — `await` dan keyin ham)
  Safari’da yoki tegishli ilovada ochiladi, ilovadagi sahifa joyida qoladi. `window.open("")` + `tab.location = url`
  ham ishlaydi. Fazo origin’idagi yangi oyna ilova ichida varaqda ochiladi (`window.close()` uni yopadi).
- Yuklab olish: `Content-Disposition: attachment`, `<a download>` yoki blob — sessiya cookie’lari bilan.
- Sahifa xavfsiz hudud ichida joylashadi (`env(safe-area-inset-*)` = 0, `viewport-fit=cover` kerak emas);
  klaviatura chiqqanda sahifa balandligi qisqaradi.

## Reliz chiqarish

```sh
scripts/bump.sh 1.0.1             # project.yml: versiya va build raqami; commit va v1.0.1 tegi
git push && git push origin v1.0.1
```

Teg GitHub Actions’dagi `release` jarayonini ishga tushiradi: imzosiz arm64 build → `Payload/Fazo.app` →
`Fazo.ipa` (doimiy nom) va `Fazo-1.0.1.ipa`, IPA tekshiruvi (tuzilma, Info.plist, imzo yo‘qligi, qayta imzolash
sinovi), GitHub Release va `releases/latest/download/Fazo.ipa` havolasi tekshiriladi.

Har bir push’da `ci` jarayoni simulyatorda sinov o‘tkazadi va skrinshotlarni artefakt sifatida saqlaydi
(production’ning kirish sahifasi yorug‘/qorong‘i, `test/` dagi ko‘prik sinov sahifasi).

Ilova belgisi `assets/icon-source.svg` (sayt belgisi) dan `scripts/icons.swift` bilan yasaladi
(`swift scripts/icons.swift`, macOS).

## Ishlab chiqish

Kerak: Xcode 26+ (CI: Xcode 27.2). Loyiha `project.yml` da, `Fazo.xcodeproj` gitda emas (`scripts/generate.sh`).

Sinov sahifasi: `python3 test/serve.py --port 3400` (bridge tugmalari, havolalar, yuklab olish, fayl tanlash,
mikrofon, uzun ro‘yxat, pastki yozish maydoni). Faqat **Debug** build’da `-FazoDevURL http://localhost:3400/` ishga
tushirish argumenti saytni almashtiradi va shu origin ko‘prik oladi; Release build bu argumentni bilmaydi.
UI sinovlari: `FazoUITests/` (CI ularni `scripts/simulator.sh` dagi yangi simulyatorda yurgizadi).

---

## English summary

Fazo for iPhone is a thin native shell (Swift, UIKit, one `WKWebView`) around https://fazo-task.vercel.app.
It is distributed as an **unsigned** `Fazo.ipa` —
`https://github.com/uzbtrust/fazo-ios/releases/latest/download/Fazo.ipa` — that each person installs over a cable
with a sideloading tool ([Sideloadly](https://sideloadly.io), or [AltStore Classic](https://faq.altstore.io)) and
their own free Apple ID. Per [Apple](https://developer.apple.com/support/compare-memberships/), free provisioning
profiles expire after 7 days (re-install over the app with the same Apple ID; data stays), at most 3 such apps per
device, 10 App IDs per 7 days, 3 devices. iOS 16+ needs Developer Mode, and the developer profile must be trusted in
Settings → General → VPN & Device Management. Use a separate Apple ID: its password goes into a third-party tool.
There is no auto-update. With Xcode you can build from source to your own phone (Personal Team, unique bundle ID).
A paid Apple Developer Program membership ($99/year) would allow TestFlight (link install, builds valid 90 days) or
Ad Hoc (up to 100 iPhones per year).

Bridge: `window.fazoDesktop` with `platform: "ios"`, `fullscreen: false`; `badge`/`notify` accepted and ignored;
`theme` drives the status bar and the colour outside the page; `autostart`/`setAutostart` resolve `false`,
`checkUpdate` resolves `{ available: false }`; injected at document start into main-frame pages of the Fazo origin
only; `fazo-desktop` fires once after `DOMContentLoaded`. User agent: default + ` FazoMobile/<version>`.

Release: `scripts/bump.sh X.Y.Z && git push && git push origin vX.Y.Z` → GitHub Actions builds the unsigned arm64
app (`CODE_SIGNING_ALLOWED=NO`), packs `Payload/Fazo.app`, checks it (structure, Info.plist, no signature or
entitlements, ad-hoc re-sign with free-profile entitlements) and publishes `Fazo.ipa` + `Fazo-X.Y.Z.ipa`.
Deployment target: iOS 15.0. Project generated by XcodeGen from `project.yml`.
