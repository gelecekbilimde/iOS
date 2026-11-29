# Gelecek Bilimde iOS

Gelecek Bilimde'nin iOS uygulaması (SwiftUI, iOS 16+). Makaleleri gelecekbilimde.net'in WordPress API'sinden, videoları YouTube Data API'den çeker; bildirimler Firebase Cloud Messaging ile gelir.

## Kurulum

1. Gizli değerleri girin:

   ```bash
   cp GelecekBilimdeApp/secrets.xcconfig.example GelecekBilimdeApp/secrets.xcconfig
   ```

   `YOUTUBE_API_KEY`, `CHANNEL_ID` ve `PLAYLIST_ID` değerlerini doldurun. Bu dosya git'e eklenmez. Değerler `Config.xcconfig` üzerinden build ayarlarına, oradan `Info.plist`'e aktarılır. Dosya yoksa proje yine derlenir ama video listesi boş gelir.

2. `GelecekBilimdeApp.xcodeproj` dosyasını Xcode ile açın; Swift Package bağımlılıkları (Firebase, Nuke, Realm, Swift Collections) otomatik indirilir.

## Bildirimler

`Info.plist`'te `FirebaseAppDelegateProxyEnabled = NO` olduğundan APNs token'ı `AppDelegate` içinde Firebase'e elle verilir. Bu satırlar silinirse FCM bildirimleri cihaza ulaşmaz.

## CI

Her Pull Request'te GitHub Actions imzasız bir simülatör build'i alır (`.github/workflows/pull-request-checker.yml`).
