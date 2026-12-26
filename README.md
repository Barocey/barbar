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
- Settings panel: add your own website and app shortcuts, hide pills you don't need, choose a color

## Install

Needs macOS 14 or later.

1. Download **Barbar.zip** from the [latest release](https://github.com/Barocey/barbar/releases/latest), open it and move Barbar to your Applications folder.
2. Open Barbar. macOS will block it the first time, because the app is not notarized by Apple (that needs a paid developer account). If you trust it, go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.
3. Click a desktop number and allow Barbar under **Privacy & Security > Accessibility**. It is used to switch desktops and to catch Control + arrow keys.
4. In **System Settings > Control Center**, set **Automatically hide and show the menu bar** to **Always**. Barbar then moves to the very top. To see the old menu, rest the pointer at the top edge, on an empty spot between the pills.

**Update:** quit Barbar, replace it with the new version and open it. If switching desktops stops working, remove Barbar from the Accessibility list and allow it again.
**Remove:** turn off start at login in Barbar's settings, quit it, move it to the Trash and set the menu bar option back to what it was.

### Build it yourself

Needs Apple's Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Barocey/barbar.git
cd barbar
./build.sh && open build/Barbar.app
```

## Settings

Right-click any pill and choose **Settings…**, or open Barbar again while it is running.

![Settings](docs/settings.png)

- **My shortcuts**: add up to six websites or apps to the bar
- **Show in bar**: turn individual pills on or off
- **Color**: pick a preset or your own marker color
- **General**: language (English or Turkish), start at login, permission status, quit

## Good to know

- Tested only on a MacBook Pro (M2 Pro, notch) with macOS 14.5. External displays, Intel Macs and newer macOS versions are untested.
- Reading the desktop list and hiding the old menu bar use undocumented macOS functions, so a macOS update may break them.
- If you build it yourself, macOS may ask for the Accessibility permission again after each build. To avoid that, create a self-signed code signing certificate and put its name in a file called `.signing`.
- Barbar makes no network requests and never records what you type.
- Barbar is in Turkish when your Mac's first language is Turkish, otherwise in English. Code comments are in Turkish. Other colors and sizes are in `Style` in `Bar.swift`.

---

## Türkçe

macOS için küçük ve sade bir üst çubuk. Ek bir program gerektirmez.

- Masaüstleri numara, tam ekran uygulamalar simge olarak görünür; tıklayınca oraya gidersin
- <kbd>Control</kbd> basılıyken <kbd>←</kbd> <kbd>→</kbd> işareti gezdirir, bırakınca gidilir, <kbd>Esc</kbd> vazgeçirir
- Açık uygulama, ses, Wi-Fi, pil ve saat; tıklayınca ilgili ayar ya da uygulama açılır
- Sıcaklık ve işlemci, oynayan sayılar yerine renkle gösterilir
- Ayarlar paneli: kendi site ve uygulama kısayollarını ekle, istemediğin kutucukları gizle, rengini seç
- Çentiğin yanında durur, tam ekran uygulamalarda da görünür; tam ekran video ve oyunda gizlenecek şekilde ayarlıdır

### Kurulum

macOS 14 ya da üstü gerekir.

1. [Son sürümden](https://github.com/Barocey/barbar/releases/latest) **Barbar.zip**'i indir, aç ve Barbar'ı Uygulamalar klasörüne taşı.
2. Barbar'ı aç. Mac ilk seferde engeller, çünkü uygulama Apple'ın ücretli onayından geçmedi. Güveniyorsan **Sistem Ayarları > Gizlilik ve Güvenlik**'te aşağı inip **Yine de Aç**'a bas.
3. Bir masaüstü numarasına tıkla ve **Gizlilik ve Güvenlik > Erişilebilirlik**'te Barbar'a izin ver. Bu izin masaüstü değiştirmek ve Control + ok tuşları için kullanılır.
4. **Sistem Ayarları > Denetim Merkezi**'nde menü çubuğunu otomatik gizlemeyi **Her Zaman** yap. Eski menü gerekirse fareyi en üst kenarda, kutucukların arasındaki boş yerde beklet.

**Güncelleme:** Barbar'ı kapat, yenisiyle değiştirip aç. Masaüstü geçişi çalışmazsa Barbar'ı Erişilebilirlik listesinden silip yeniden izin ver.
**Kaldırma:** Ayarlardan "Mac açılınca başlat"ı kapat, Barbar'dan çık, Çöp Sepeti'ne taşı ve menü çubuğu ayarını eski hâline getir.

**Ayarlar:** Bir kutucuğa sağ tıklayıp **Ayarlar…**'ı seç. Barbar İngilizce açılırsa menüde **Settings…** yazar; dili oradaki **Language** bölümünden Türkçe yapabilirsin.

**Bilmen gerekenler:** Yalnızca çentikli bir MacBook Pro'da (M2 Pro, macOS 14.5) denendi. Masaüstü listesi ve eski menünün gizlenmesi Apple'ın belgelemediği işlevlere dayanır, bir macOS güncellemesiyle bozulabilir. Barbar internete bağlanmaz, yazdıklarını kaydetmez.

## License

[MIT](LICENSE)
