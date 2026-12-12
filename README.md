<p align="center"><img src="logo.png" width="160" alt="Uppersist logosu"></p>

# Uppersist

macOS için özelleştirilebilir çentik uygulaması. Fareyi çentiğin üzerine getirince açılır.

## Özellikler
- Saat, tarih, pil ve kendi notun
- Şu an çalan müzik: tarayıcı, Spotify, Apple Music
- Zamanlayıcı ve Pomodoro
- Dosya rafı (sürükle bırak)
- Hareketli temalar, desenler, renkler, arka plan fotoğrafı
- Açılışta otomatik başlatma

## Kurulum
Xcode gerekmez, Command Line Tools yeterli (`xcode-select --install`).

```bash
./build.sh
```

```bash
open Uppersist.app
```

Kalıcı kullanım için `Uppersist.app` dosyasını `Applications` klasörüne taşı.

## Not
Çalan müzik bilgisi Apple'ın özel MediaRemote arayüzünden `osascript` ile okunur; bir macOS güncellemesiyle çalışmayı bırakabilir.
