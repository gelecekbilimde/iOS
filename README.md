# Gelecek Bilimde iOS

<p align="center">
  <a href="https://apps.apple.com/tr/app/gelecek-bilimde/id1499955244"><img alt="App Store'dan indirin" src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" width="168" height="56" align="middle"></a>
  <a href="#altstore"><img alt="AltStore'dan edinin" src="altstore/badge.svg" width="180" height="56" align="middle"></a>
</p>

<p align="center"><small>AltStore sürümünde App Store kurallarının izin vermediği YouTube ses kipi de var. Kaynak adresi: <code>https://raw.githubusercontent.com/gelecekbilimde/ios/altstore-source/source.json</code></small></p>

Gelecek Bilimde'nin iOS uygulaması (SwiftUI, iOS 16+). Makaleleri gelecekbilimde.net'in WordPress API'sinden, videoları YouTube Data API'den çeker; bildirimler Firebase Cloud Messaging ile gelir.

## Kurulum

1. Gizli değerleri girin:

   ```bash
   cp GelecekBilimdeApp/secrets.xcconfig.example GelecekBilimdeApp/secrets.xcconfig
   ```

   `YOUTUBE_API_KEY`, `CHANNEL_ID` ve `PLAYLIST_ID` değerlerini doldurun. Bu dosya git'e eklenmez. Değerler `Config.xcconfig` üzerinden build ayarlarına, oradan `Info.plist`'e aktarılır. Dosya yoksa proje yine derlenir ama video listesi boş gelir.

2. `GelecekBilimdeApp.xcodeproj` dosyasını Xcode ile açın; Swift Package bağımlılıkları (Firebase, Nuke, Swift Collections) otomatik indirilir.

## Bildirimler

`Info.plist`'te `FirebaseAppDelegateProxyEnabled = NO` olduğundan APNs token'ı `AppDelegate` içinde Firebase'e elle verilir. Bu satırlar silinirse FCM bildirimleri cihaza ulaşmaz.

## CI

Her Pull Request'te GitHub Actions imzasız bir simülatör build'i alır (`.github/workflows/pull-request-checker.yml`).

## AltStore

AltStore sürümü App Store sürümüyle aynı uygulamadır; ek olarak YouTube videolarını ekran kapalıyken de dinlemek için **ses kipi** vardır. App Store kuralları ve YouTube API koşulları buna izin vermediği için bu kip yalnız AltStore derlemesine girer (`ALTSTORE` derleme koşulu); App Store ikilisinde bu kod hiç yoktur. AltStore sürümünde anlık bildirimler (Firebase) çalışmaz; yeni bilimsel yayın bildirimleri cihazda üretildiği için çalışır.

Kurulum (AltStore Classic, ücretsiz Apple Kimliği yeterli):

1. Bilgisayara [AltServer](https://altstore.io)'ı, iPhone'a AltStore'u kurun.
2. AltStore → **Browse** → **Sources** → **+** ile şu kaynağı ekleyin:

   ```
   https://raw.githubusercontent.com/gelecekbilimde/ios/altstore-source/source.json
   ```

3. Gelecek Bilimde'yi kaynaktan kurun. Ücretsiz Apple Kimliğiyle uygulama 7 günde bir yenilenmelidir; AltServer aynı ağdayken AltStore bunu kendisi yapar.

Her GitHub sürümünde (release) `.github/workflows/altstore.yml` imzasız bir IPA derleyip sürüme ekler ve kaynak dosyasını `altstore-source` dalında günceller.

## Lisans

Copyright (C) 2023–2026 Gelecek Bilimde ve katkıda bulunanlar

Bu program özgür yazılımdır: Özgür Yazılım Vakfı tarafından yayımlanan GNU Genel Kamu Lisansı'nın 3. sürümü ya da (tercihinize bağlı olarak) daha sonraki herhangi bir sürümünün koşulları altında yeniden dağıtabilir ve/veya değiştirebilirsiniz.

Bu program faydalı olması umuduyla dağıtılmaktadır, ancak HİÇBİR GARANTİ VERİLMEMEKTEDİR; SATILABİLİRLİK veya BELİRLİ BİR AMACA UYGUNLUK zımni garantisi dahi yoktur. Ayrıntılar için GNU Genel Kamu Lisansı'na bakın. Lisansın tam metni [LICENSE](LICENSE) dosyasındadır.

> This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.
>
> This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.
>
> You should have received a copy of the GNU General Public License along with this program. If not, see <https://www.gnu.org/licenses/>.

SPDX-License-Identifier: GPL-3.0-or-later
