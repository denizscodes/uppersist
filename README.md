<p align="center"><img src="logo.png" width="160" alt="Uppersist logosu"></p>

# Uppersist

macOS için özelleştirilebilir çentik uygulaması. Fareyi çentiğin üzerine getirince açılır.

## Özellikler
- Saat, tarih, pil ve kendi notun
- Şu an çalan müzik: tarayıcı, Spotify, Apple Music
- Zamanlayıcı ve Pomodoro
- Dosya rafı (sürükle bırak)
- Hareketli temalar, desenler, renkler, arka plan fotoğrafı
- Claude Code durumu, yazarak veya sesle Claude'a soru sorma
- Çentiğin üstündeki düğmeyle kapatma, menü çubuğundan geri açma, açılışta otomatik başlatma

## Claude (isteğe bağlı)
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

## Gizlilik
Sorduğun sorular Anthropic'e gider. Sesle sorarsan konuşma tanıma için sesin Apple'a gönderilebilir. Hook betiği yalnızca oturumun durumunu kaydeder.

## Kurulum
Xcode gerekmez, Command Line Tools yeterli (`xcode-select --install`).

```bash
./build.sh
```

```bash
open Uppersist.app
```

Kalıcı kullanım için `Uppersist.app` dosyasını ev klasöründeki `Applications` klasörüne taşı.

## iPad (deneysel)
`ipad/Uppersist.swiftpm` klasörünü iPad'e gönder (AirDrop) ve Swift Playgrounds ile aç. iPadOS başka uygulamaların üstüne çizime izin vermediği için çentik yalnızca uygulamanın içinde görünür.

## Not
Çalan müzik bilgisi Apple'ın özel MediaRemote arayüzünden `osascript` ile okunur; bir macOS güncellemesiyle çalışmayı bırakabilir.

## Lisans
[MIT](LICENSE)
