<div align="center">

<img src="logo.png" width="140" alt="Uppersist logosu">

# Uppersist

**Mac'inin çentiğini işe yarar bir panele çevir.**

Müzik · Zamanlayıcı · Dosya rafı · Claude · Temalar

![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-F05138?logo=swift&logoColor=white)
![Xcode gerekmez](https://img.shields.io/badge/Xcode-gerekmez-8A2BE2)
[![MIT](https://img.shields.io/badge/lisans-MIT-d92e82)](LICENSE)

<img src="docs/hero.png" width="420" alt="Açık çentik: saat, müzik, zamanlayıcı, dosya rafı ve Claude">

</div>

## 🚀 Kurulum

**1.** Terminal'i aç, bunu yapıştır. Bu **Xcode değil**, Apple'ın çok daha küçük olan "Command Line Tools" paketi (zaten kuruluysa "already installed" der, sorun değil):

```bash
xcode-select --install
```

**2.** O kurulum bitince bunu yapıştır:

```bash
git clone https://github.com/denizscodes/uppersist.git && cd uppersist && ./build.sh && mkdir -p ~/Applications && cp -R Uppersist.app ~/Applications/ && open ~/Applications/Uppersist.app
```

Bu kadar, Uppersist açıldı.

Fareyi çentiğe götür, açılsın. Çek, kapansın.

Çentiksiz bir ekranda kapalıyken hiçbir şey görünmez; fareyi ekranın üst ortasına götürünce açılır.

## 🔄 Güncelleme

İndirdiğin klasörde tek komut (klasörü başka yere koyduysa yolunu değiştir):

```bash
cd ~/uppersist && git pull && ./update.sh
```

Ayarların ve raftaki dosyaların korunur. macOS mikrofon gibi izinleri yeniden sorabilir.

## ✨ Neler yapıyor?

| | |
| --- | --- |
| 🕒 **Bir bakışta** | Saat, tarih, gerçek pil seviyesi ve kendi notun |
| 🎵 **Müzik** | Tarayıcı, Spotify ya da Apple Music'te çalanı gösterir, kontrol eder |
| ⏱️ **Zamanlayıcı** | 5 dk, 15 dk ve Pomodoro; kalan süre kapalı çentikte |
| 📂 **Dosya rafı** | Dosyayı bırak, sonra istediğin yere geri sürükle |
| 🤖 **Claude** | Claude Code durumu, yazarak ya da sesle soru |
| 🪟 **Buzlu cam** | Matlık, renk, parlama ve kenarı ayarlanabilir |
| 🎨 **Kişiselleştirme** | Hareketli temalar, desenler, renkler, kendi fotoğrafın |
| ⏻ **Aç / kapat** | Çentiğin üstünden kapat, menü çubuğundan geri aç |

## 🎨 Temalar

| Neon Gün Batımı | Yıldızlı Gece |
| :---: | :---: |
| <img src="docs/theme-sunset.png" width="380"> | <img src="docs/theme-stars.png" width="380"> |
| **Kutup Işıkları** | **Dijital Yağmur** |
| <img src="docs/theme-aurora.png" width="380"> | <img src="docs/theme-rain.png" width="380"> |
| **Kar** | **Yılbaşı Işıkları** |
| <img src="docs/theme-snow.png" width="380"> | <img src="docs/theme-lights.png" width="380"> |

<sub>Görseller uygulamanın kendisinden, örnek verilerle üretildi.</sub>

## 🤖 Claude (isteğe bağlı)

İlk açılışta Claude kullanıp kullanmadığın sorulur. Hayır dersen Claude bölümü görünmez; Ayarlar → Araçlar'dan sonradan açabilirsin.
Soru kutusu için [Claude Code](https://claude.com/claude-code) kurulu ve giriş yapılmış olmalı. Herkes kendi hesabını kullanır; uygulamada API anahtarı yoktur.

Durum göstergesi için `~/.claude/settings.json` dosyasındaki `hooks` bölümüne aşağıdaki olayları ekle:

| Olay | Komutun sonundaki değer |
| --- | --- |
| `UserPromptSubmit`, `PostToolUse` | `working` |
| `PermissionRequest` | `waiting` |
| `Stop` | `done` |
| `SessionEnd` | `end` |

Örnek:

```json
{
  "hooks": {
    "Stop": [
      { "hooks": [ { "type": "command",
        "command": "\"$HOME/Applications/Uppersist.app/Contents/Resources/claude-hook.sh\" done" } ] }
    ]
  }
}
```

## 📱 iPad (deneysel)

`ipad/Uppersist.swiftpm` klasörü Swift Playgrounds ile açılır. Sınırlı bir sürümdür ve henüz sorunsuz çalıştığı doğrulanmadı. iPadOS başka uygulamaların üstüne çizime izin vermediği için çentik yalnızca uygulamanın içinde görünür.

## 🔒 Gizlilik

Sorduğun sorular Anthropic'e gider. Sesle sorarsan konuşma tanıma için sesin Apple'a gönderilebilir. Hook betiği yalnızca oturumun durumunu kaydeder.

## ⚠️ Not

Çalan müzik bilgisi Apple'ın özel MediaRemote arayüzünden `osascript` ile okunur; bir macOS güncellemesiyle çalışmayı bırakabilir.

## 📄 Lisans

[MIT](LICENSE)
