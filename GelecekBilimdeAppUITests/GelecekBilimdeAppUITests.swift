//
//  GelecekBilimdeAppUITests.swift
//  GelecekBilimdeAppUITests
//
//  Her PR'da CI'da simülatörde çalışan uçtan uca testler. Gerçek internet içeriğini (site, YouTube,
//  podcast akışı) kullanır. Bir test hata verirse testi gevşetmek yerine uygulamadaki hata düzeltilmeli.
//  Her adımın ekran görüntüsü test sonucuna (TestResults.xcresult) eklenir.
//

import XCTest

final class GelecekBilimdeAppUITests: XCTestCase {

    private var app: XCUIApplication!
    private let networkTimeout: TimeInterval = 45

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: - Yardımcılar

    private func launch(skipOnboarding: Bool = true) {
        app.launchArguments = ["-ui-testing"] + (skipOnboarding ? ["-skip-onboarding"] : [])
        app.launch()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitFor(_ element: XCUIElement, timeout: TimeInterval = 15,
                         _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), message, file: file, line: line)
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openTab(_ title: String) {
        let tab = app.tabBars.buttons[title]
        waitFor(tab, "\(title) sekmesi yok")
        tab.tap()
    }

    /// Öğe görünene kadar listeyi kaydırır.
    private func scrollTo(_ element: XCUIElement, maxSwipes: Int = 10) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    // MARK: - Testler

    func testOnboardingAppearsOnFirstLaunchAndCanBeSkipped() {
        launch(skipOnboarding: false)
        let skip = app.buttons["Şimdi değil"]
        waitFor(skip, "İlk açılışta bildirim tercihi ekranı çıkmadı")
        screenshot("01 İlk açılış")
        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 10), "İlk açılış ekranı kapanmadı")
        waitFor(app.tabBars.buttons["Makaleler"], "Sekmeler görünmedi")
    }

    func testTabsShowTheirScreens() {
        launch()
        let tabs: [(tab: String, title: String)] = [
            ("Makaleler", "Makaleler"),
            ("Akış", "Bilim Akışı"),
            ("Videolar", "Videolar"),
            ("Podcast", "Podcast"),
            ("Kaydedilenler", "Kaydedilenler")
        ]
        for (tab, title) in tabs {
            openTab(tab)
            waitFor(app.navigationBars[title], "\(tab) sekmesinde '\(title)' başlığı yok")
            XCTAssertTrue(app.tabBars.buttons[tab].isSelected, "\(tab) sekmesi seçili değil")
            screenshot("Sekme: \(tab)")
        }
    }

    func testArticleOpensInReader() {
        launch()
        let row = element("article_row")
        waitFor(row, timeout: networkTimeout, "Makale listesi yüklenmedi")
        sleep(2) // yükleniyor görünümü bitsin
        screenshot("Makaleler")
        row.tap()
        waitFor(app.webViews.firstMatch, timeout: networkTimeout, "Makale okuyucuda açılmadı")
        screenshot("Makale")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(app.navigationBars["Makaleler"], "Makaleden geri dönülemedi")
    }

    func testFeedShowsCardsFromSources() {
        launch()
        openTab("Akış")
        waitFor(app.navigationBars["Bilim Akışı"], "Bilim Akışı açılmadı")
        let title = element("feed_title")
        waitFor(title, timeout: 60, "Akış kartları yüklenmedi (backend yokken RSS kaynaklarından gelmeli)")
        waitFor(element("feed_meta"), "Akış kartında konu satırı yok")
        waitFor(element("feed_share"), "Akış kartında paylaş düğmesi yok")
        let summaries = app.descendants(matching: .any).matching(identifier: "feed_summary").allElementsBoundByIndex
            .prefix(10).map(\.label)
        XCTAssertFalse(summaries.contains { $0.contains("Published online:") }, "Özette dergi künyesi kaldı: \(summaries)")
        screenshot("Bilim Akışı")
    }

    func testFeedSourceFilterAndDownloads() {
        launch()
        openTab("Akış")
        waitFor(app.navigationBars["Bilim Akışı"], "Bilim Akışı açılmadı")
        let filters = app.navigationBars["Bilim Akışı"].buttons["Filtreler"]
        waitFor(filters, "Filtreler düğmesi yok")
        filters.tap()
        let sources = app.buttons["Kaynaklar: Tümü"]
        waitFor(sources, timeout: 30, "Filtre menüsünde Kaynaklar yok")
        sources.tap()
        waitFor(app.navigationBars["Kaynaklar"], "Kaynak listesi açılmadı")
        waitFor(app.switches["Evrim Ağacı"], "Kaynak listesinde Evrim Ağacı yok")
        screenshot("Kaynaklar")
        app.buttons["Vazgeç"].tap()

        // İndirilmiş yayın yokken İndirilenler boş durum gösterir (çökmez).
        let downloads = app.buttons["İndirilenler"]
        scrollChipsTo(downloads)
        downloads.tap()
        waitFor(app.staticTexts["İçerik bulunamadı"], "İndirilenler boş durumu görünmedi")
        screenshot("İndirilenler")
    }

    private func scrollChipsTo(_ element: XCUIElement) {
        var swipes = 0
        let chip = app.buttons["Haber"]
        while !(element.exists && element.isHittable) && swipes < 5 {
            chip.swipeLeft()
            swipes += 1
        }
    }

    func testFeedItemOpensInReader() {
        launch()
        openTab("Akış")
        // Haberler okuma sayfasında açılır (videolar doğrudan).
        let news = app.buttons["Haber"]
        waitFor(news, "Haber filtresi yok")
        news.tap()
        let title = element("feed_title")
        waitFor(title, timeout: 60, "Akış kartları yüklenmedi")
        let text = title.label
        title.tap()
        let detailTitle = element("feed_detail_title")
        waitFor(detailTitle, "Okuma sayfası açılmadı")
        XCTAssertEqual(detailTitle.label, text, "Okuma sayfasında başlık farklı")
        let read = element("feed_read_button")
        scrollTo(read)
        waitFor(read, "Kaynağında oku düğmesi yok")
        screenshot("Okuma sayfası")
        read.tap()
        waitFor(app.buttons["Kapat"], "Kaynak açılmadı")
        app.buttons["Kapat"].tap()
    }

    func testVideoOpensWithDescription() {
        launch()
        openTab("Videolar")
        let row = element("video_row")
        waitFor(row, timeout: networkTimeout, "Video listesi yüklenmedi")
        screenshot("Videolar")
        row.tap()
        waitFor(element("video_title"), timeout: 20, "Video sayfasında başlık yok")
        waitFor(app.webViews.firstMatch, "Video oynatıcı yok")
        let toggle = element("description_toggle")
        if toggle.exists {
            scrollTo(toggle)
            toggle.tap()
            waitFor(app.buttons["Daha az"], "Açıklama genişlemedi")
        }
        screenshot("Video")
    }

    func testPodcastEpisodeOpensPlayerAndMiniPlayer() {
        launch()
        openTab("Podcast")
        waitFor(element("podcast_title"), timeout: networkTimeout, "Podcast akışı yüklenmedi")
        let episode = element("episode_row")
        waitFor(episode, "Podcast bölümü yok")
        screenshot("Podcast")
        episode.tap()
        waitFor(element("player_title"), "Oynatıcı açılmadı")
        let playPause = element("player_play_pause")
        waitFor(playPause, "Oynat düğmesi yok")
        waitFor(element("sleep_timer"), "Uyku zamanlayıcısı yok")
        playPause.tap()
        screenshot("Oynatıcı")
        app.buttons["Bitti"].tap()
        waitFor(element("mini_player"), "Mini oynatıcı görünmedi")
        screenshot("Mini oynatıcı")
    }

    func testAboutSheetAndAppInfo() {
        launch()
        let about = element("about_button")
        waitFor(about, "Hakkında düğmesi yok")
        about.tap()
        waitFor(app.navigationBars["Hakkında"], "Hakkında açılmadı")
        waitFor(element("donate_button"), "Bizi destekle düğmesi yok")
        waitFor(element("volunteer_button"), "Gönüllü ol düğmesi yok")
        screenshot("Hakkında")

        let appInfo = element("app_info_row")
        scrollTo(appInfo)
        waitFor(element("made_with_love"), timeout: 5, "Sevgiyle satırı yok")
        screenshot("Hakkında alt kısım")
        appInfo.tap()
        waitFor(app.navigationBars["Uygulama hakkında"], "Uygulama hakkında açılmadı")
        screenshot("Uygulama hakkında")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Bitti"].firstMatch.tap()
        waitFor(app.tabBars.buttons["Makaleler"], "Hakkında kapanmadı")
    }

    /// Filtre satırını sona kadar kaydırır ("Sana göre" en sonda). Ekran koordinatıyla sürüklenir;
    /// çiplerden birini tutmak, çip ekrandan çıkınca çalışmaz.
    private func revealLastChip(toEnd: Bool = true) {
        let first = app.buttons["Tümü"]
        waitFor(first, "Tümü çipi yok")
        let window = app.windows.firstMatch.frame
        let y = (first.frame.midY - window.minY) / window.height
        for _ in 0..<3 {
            let (from, to): (CGFloat, CGFloat) = toEnd ? (0.9, 0.1) : (0.1, 0.9)
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: y))
            start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: y)))
        }
    }

    func testSettingsScreen() {
        launch()
        let gear = element("settings_button")
        waitFor(gear, "Ayarlar (dişli) düğmesi yok")
        gear.tap()
        waitFor(app.navigationBars["Ayarlar"], "Ayarlar açılmadı")
        waitFor(element("setting_theme"), "Tema ayarı yok")
        waitFor(element("setting_sources"), "Kaynaklar ayarı yok")
        screenshot("Ayarlar")

        element("setting_dergipark").tap()
        waitFor(app.navigationBars["DergiPark dergileri"], "DergiPark dergileri açılmadı")
        waitFor(app.switches["Turkish Journal of Astronomy and Astrophysics"], "DergiPark listesinde TJAA yok")
        waitFor(element("dergipark_input"), "Dergi ekleme alanı yok")
        screenshot("DergiPark")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        element("setting_arxiv").tap()
        waitFor(app.navigationBars["arXiv alanları"], "arXiv alanları açılmadı")
        waitFor(app.buttons["Gök adaları · astro-ph.GA"], "arXiv alanlarında Gök adaları yok")
        screenshot("arXiv alanları")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let personal = element("setting_personal")
        scrollTo(personal)
        personal.tap()
        waitFor(app.navigationBars["Kişisel akış"], "Kişisel akış açılmadı")
        waitFor(element("personal_model_stats"), "Model durumu yok")
        waitFor(element("personal_import"), "Zotero içe aktarma düğmesi yok")
        screenshot("Kişisel akış")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let paperNotify = element("setting_paper_notify")
        scrollTo(paperNotify)
        waitFor(paperNotify, "Yeni bilimsel yayın bildirimi ayarı yok")
        let backup = element("setting_backup")
        scrollTo(backup)
        waitFor(backup, "Yedekle yok")
        waitFor(element("setting_restore"), "Geri yükle yok")
        // Hata günlüğü: kayıt yokken açıklama gösterilir.
        let crashLog = element("setting_crash_log")
        scrollTo(crashLog)
        crashLog.tap()
        waitFor(element("crash_log_empty"), "Hata günlüğü açılmadı")
        app.buttons["Kapat"].tap()
        let about = element("setting_about")
        scrollTo(about)
        screenshot("Ayarlar alt kısım")
        about.tap()
        waitFor(app.navigationBars["Uygulama hakkında"], "Uygulama hakkında açılmadı")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Bitti"].firstMatch.tap()
        waitFor(app.tabBars.buttons["Makaleler"], "Ayarlar kapanmadı")
    }

    func testAutoBackupSetting() {
        // Otomatik yedekle (Android 3.4.0 ile aynı): başta kapalı; klasör seçilmeden "Şimdi yedekle" görünmez.
        launch()
        let gear = element("settings_button")
        waitFor(gear, "Ayarlar (dişli) düğmesi yok")
        gear.tap()
        waitFor(app.navigationBars["Ayarlar"], "Ayarlar açılmadı")
        let autoBackup = element("setting_auto_backup")
        scrollTo(autoBackup)
        waitFor(autoBackup, "Otomatik yedekle ayarı yok")
        XCTAssertEqual(autoBackup.value as? String, "0", "Otomatik yedekle başta açık")
        XCTAssertFalse(element("setting_auto_backup_now").exists, "Klasör seçilmeden Şimdi yedekle görünüyor")
        screenshot("Otomatik yedekle")

        // Açınca klasör seçicisi açılır; vazgeçilirse kapalı kalır.
        // CI simülatöründe sistem dosya seçicisinin (DocumentManager) ilk soğuk açılışı 15 sn'yi aşabilir.
        autoBackup.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "Vazgeç", "İptal"])).firstMatch
        if !cancel.waitForExistence(timeout: 45) {
            screenshot("Klasör seçicisi yok")
            XCTFail("Klasör seçicisi açılmadı (düğme: \(app.buttons.count), çubuk: \(app.navigationBars.count))")
            return
        }
        screenshot("Yedek klasörü seçicisi")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 15), "Klasör seçicisi kapanmadı")
        waitFor(app.navigationBars["Ayarlar"], "Ayarlar görünmedi")
        XCTAssertEqual(element("setting_auto_backup").value as? String, "0", "Klasör seçilmeden otomatik yedek açıldı")

        // Geri yükle'nin dosya seçicisi de hâlâ açılmalı (iki dosya seçici aynı ekranda).
        let restore = element("setting_restore")
        scrollTo(restore)
        restore.tap()
        waitFor(cancel, timeout: 30, "Geri yükle dosya seçicisi açılmadı")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 15), "Dosya seçicisi kapanmadı")
        waitFor(app.navigationBars["Ayarlar"], "Dosya seçicisi kapanmadı")
    }

    func testAboutHasNoSettingsRows() {
        launch()
        element("about_button").tap()
        waitFor(app.navigationBars["Hakkında"], "Hakkında açılmadı")
        // Bildirim ve tema ayarları Ayarlar'a taşındı.
        XCTAssertFalse(app.switches["Yeni yazılar"].exists, "Hakkında'da bildirim ayarı kaldı")
        XCTAssertFalse(app.buttons["Tema"].exists, "Hakkında'da tema ayarı kaldı")
    }

    func testForYouLearnsFromReactions() {
        launch()
        openTab("Akış")
        let forYou = app.buttons["Sana göre"]
        waitFor(forYou, "Sana göre sekmesi yok")
        revealLastChip()
        forYou.tap()
        waitFor(element("for_you_empty"), timeout: 60, "Model boşken Sana göre boş durumu görünmedi")
        screenshot("Sana göre boş")

        revealLastChip(toEnd: false)
        let news = app.buttons["Haber"]
        news.tap()
        let title = element("feed_title")
        waitFor(title, timeout: 60, "Akış kartları yüklenmedi")
        title.tap()
        let more = element("feed_more")
        scrollTo(more)
        waitFor(more, "Daha fazla böyle düğmesi yok")
        waitFor(element("feed_less"), "Daha az böyle düğmesi yok")
        more.tap()
        XCTAssertTrue(more.isSelected, "Tepki seçili görünmüyor")
        screenshot("Tepki")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        revealLastChip()
        forYou.tap()
        waitFor(element("feed_title"), timeout: 60, "Tepkiden sonra Sana göre dolmadı")
        waitFor(element("feed_reason"), "Sana göre kartında eşleşen satırı yok")
        screenshot("Sana göre")
    }

    func testPapersShowTags() {
        launch()
        openTab("Akış")
        waitFor(app.navigationBars["Bilim Akışı"], "Bilim Akışı açılmadı")
        // Yalnız arXiv: her kaydın alan kodları (ör. astro-ph.GA) etiket olarak görünmeli.
        let filters = app.navigationBars["Bilim Akışı"].buttons["Filtreler"]
        waitFor(filters, "Filtreler düğmesi yok")
        filters.tap()
        let sources = app.buttons["Kaynaklar: Tümü"]
        waitFor(sources, timeout: 30, "Filtre menüsünde Kaynaklar yok")
        sources.tap()
        waitFor(app.navigationBars["Kaynaklar"], "Kaynak listesi açılmadı")
        app.buttons["Tümünü kaldır"].tap()
        let arxiv = app.switches["arXiv"]
        scrollTo(arxiv, maxSwipes: 15)
        waitFor(arxiv, "Kaynak listesinde arXiv yok")
        // Anahtarın kendisine dokun (satırın ortası yazıya denk gelir ve anahtarı değiştirmez).
        arxiv.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(arxiv.value as? String, "1", "arXiv seçilemedi")
        app.buttons["Uygula"].tap()
        waitFor(element("feed_title"), timeout: 90, "arXiv kartları yüklenmedi")
        let tags = element("feed_tags")
        waitFor(tags, timeout: 60, "arXiv kartlarında etiket yok")
        XCTAssertTrue(tags.label.hasPrefix("Etiketler: "), "Etiket satırı okunmuyor: \(tags.label)")
        screenshot("arXiv etiketleri")
    }

    func testFeedItemCanBeSavedForLater() {
        // Sonra oku (Android 3.4.1 ile aynı): okuma sayfasında kaydedilen içerik Kaydedilenler > Akış'ta görünür.
        launch()
        openTab("Akış")
        let news = app.buttons["Haber"]
        waitFor(news, "Haber filtresi yok")
        news.tap()
        let title = element("feed_title")
        waitFor(title, timeout: 60, "Akış kartları yüklenmedi")
        let text = title.label
        title.tap()
        waitFor(element("feed_detail_title"), "Okuma sayfası açılmadı")
        let save = element("feed_save_button")
        waitFor(save, "Sonra oku düğmesi yok")
        XCTAssertEqual(save.label, "Sonra oku", "İçerik baştan kayıtlı görünüyor")
        save.tap()
        XCTAssertEqual(save.label, "Kaydedilenlerden çıkar", "Kaydet düğmesi durumu değişmedi")
        screenshot("Sonra oku")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTab("Kaydedilenler")
        let feedPart = app.segmentedControls.buttons["Akış"]
        waitFor(feedPart, "Kaydedilenler'de Akış bölümü yok")
        feedPart.tap()
        let saved = element("saved_feed_title")
        waitFor(saved, "Kaydedilen içerik Kaydedilenler > Akış'ta görünmedi")
        XCTAssertEqual(saved.label, text, "Kaydedilenler'deki başlık farklı")
        screenshot("Kaydedilenler > Akış")
        saved.tap()
        let detailTitle = element("feed_detail_title")
        waitFor(detailTitle, "Kaydedilen içerik açılmadı")
        XCTAssertEqual(detailTitle.label, text, "Okuma sayfasında başlık farklı")
        element("feed_save_button").tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(element("saved_feed_empty"), "Kaydedilenlerden çıkarılan içerik listede kaldı")
    }

    func testArxivFieldsGroupedAndSearchable() {
        launch()
        let gear = element("settings_button")
        waitFor(gear, "Ayarlar (dişli) düğmesi yok")
        gear.tap()
        element("setting_arxiv").tap()
        waitFor(app.navigationBars["arXiv alanları"], "arXiv alanları açılmadı")
        waitFor(element("arxiv_group_Fizik"), "Fizik grubu yok")
        let galaxies = app.buttons["Gök adaları · astro-ph.GA"]
        waitFor(galaxies, "Astronomi alanları Fizik grubunda değil")
        screenshot("arXiv alanları gruplu")

        // Konu adıyla arama: "Astronomi" Fizik içindeki astro-ph alanlarını bulur, diğerlerini gizler.
        let search = app.searchFields.firstMatch
        waitFor(search, "Arama alanı yok")
        search.tap()
        search.typeText("Astronomi")
        waitFor(galaxies, "Aramada Gök adaları çıkmadı")
        XCTAssertFalse(app.buttons["Yapay zekâ · cs.AI"].exists, "Arama eşleşmeyen alanları gizlemedi")
        // Kodla arama.
        search.buttons.firstMatch.tap()
        search.typeText("cs.AI")
        waitFor(app.buttons["Yapay zekâ · cs.AI"], "Kodla aramada cs.AI çıkmadı")
        app.buttons["Yapay zekâ · cs.AI"].tap()
        waitFor(element("arxiv_selected"), "Seçilen alan üstte görünmedi")
        let group = element("arxiv_group_Bilgisayar bilimi")
        waitFor(group, "Bilgisayar bilimi grubu yok")
        XCTAssertTrue(group.label.contains("1 seçili"), "Grup özeti seçimi göstermiyor: \(group.label)")
        screenshot("arXiv arama ve seçim")
        app.buttons["Tümünü kaldır"].tap()
        XCTAssertFalse(element("arxiv_selected").exists, "Tümünü kaldır seçimi temizlemedi")
    }
}
