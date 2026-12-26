# Barbar

A small, clean top bar for macOS. No dependencies, just a few Swift files.
**[Türkçe anlatım aşağıda](#türkçe)**

![Barbar](docs/barbar.png)

## Features

- Desktops as numbers and full-screen apps as icons; click one to go there
- Hold <kbd>Control</kbd> and press <kbd>←</kbd> <kbd>→</kbd> to move the marker, release to go, <kbd>Esc</kbd> to cancel
- Active app, volume, Wi-Fi, battery and clock; click one to open its settings or app
- Temperature and CPU as colors instead of jumping numbers
- Sits beside the notch, also in full-screen apps; set to hide during full-screen video and games
- Settings panel: add your own website and app shortcuts, hide pills you don't need

## Install

Needs macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Barocey/barbar.git
cd barbar
./build.sh && open build/Barbar.app
```

1. Click a desktop number and allow Barbar in **System Settings > Privacy & Security > Accessibility**. It is used to switch desktops and to catch Control + arrow keys.
2. In **System Settings > Control Center**, set **Automatically hide and show the menu bar** to **Always**. Barbar then moves to the very top. To see the old menu, rest the pointer at the top edge, on an empty spot between the pills.

## Settings

Right-click any pill and choose **Ayarlar…** (Settings), or open Barbar again while it is running.

![Settings](docs/settings.png)

- **Kısayollarım** (My shortcuts): add up to six websites or apps to the bar
- **Çubukta görünsün** (Show in bar): turn individual pills on or off
- **Genel** (General): start at login, permission status, quit

## Good to know

- Tested only on a MacBook Pro (M2 Pro, notch) with macOS 14.5. External displays, Intel Macs and newer macOS versions are untested.
- Reading the desktop list and hiding the old menu bar use undocumented macOS functions, so a macOS update may break them.
- macOS may ask for the Accessibility permission again after each build. To avoid that, create a self-signed code signing certificate and put its name in a file called `.signing`.
- Barbar makes no network requests and never records what you type.
- Labels and code comments are in Turkish. Colors and sizes are in `Style` in `Bar.swift`.

---

## Türkçe

macOS için küçük ve sade bir üst çubuk. Ek bir program gerektirmez.

- Masaüstleri numara, tam ekran uygulamalar simge olarak görünür; tıklayınca oraya gidersin
- <kbd>Control</kbd> basılıyken <kbd>←</kbd> <kbd>→</kbd> işareti gezdirir, bırakınca gidilir, <kbd>Esc</kbd> vazgeçirir
- Açık uygulama, ses, Wi-Fi, pil ve saat; tıklayınca ilgili ayar ya da uygulama açılır
- Sıcaklık ve işlemci, oynayan sayılar yerine renkle gösterilir
- Ayarlar paneli: kendi site ve uygulama kısayollarını ekle, istemediğin kutucukları gizle
- Çentiğin yanında durur, tam ekran uygulamalarda da görünür; tam ekran video ve oyunda gizlenecek şekilde ayarlıdır

**Kurulum:** Yukarıdaki üç komutu Terminal'de çalıştır (önce `xcode-select --install` gerekebilir). Bir masaüstü numarasına tıklayıp **Sistem Ayarları > Gizlilik ve Güvenlik > Erişilebilirlik** bölümünden Barbar'a izin ver. Sonra **Sistem Ayarları > Denetim Merkezi**'nde menü çubuğunu otomatik gizlemeyi **Her Zaman** yap. Eski menü gerekirse fareyi en üst kenarda, kutucukların arasındaki boş yerde beklet.

**Ayarlar:** Bir kutucuğa sağ tıklayıp **Ayarlar…**'ı seç.

**Bilmen gerekenler:** Yalnızca çentikli bir MacBook Pro'da (M2 Pro, macOS 14.5) denendi. Masaüstü listesi ve eski menünün gizlenmesi Apple'ın belgelemediği işlevlere dayanır, bir macOS güncellemesiyle bozulabilir. Barbar internete bağlanmaz, yazdıklarını kaydetmez.

## License

[MIT](LICENSE)
