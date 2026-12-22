package extension Phrase {
    static let newInstallation = Phrase(
        zh: "偵測到新安裝的項目",
        en: "New installation",
        es: "Nueva instalación",
        de: "Neue Installation",
        fr: "Nouvelle installation",
        ja: "新しいインストール",
        ko: "새로 설치된 항목"
    )

    static func monitorQuestion(_ name: String) -> Phrase {
        Phrase(
            zh: "是否要監控 \(name)？",
            en: "Monitor \(name)?",
            es: "¿Supervisar \(name)?",
            de: "\(name) überwachen?",
            fr: "Surveiller \(name) ?",
            ja: "\(name) を監視しますか？",
            ko: "\(name) 항목의 업데이트를 모니터링하시겠습니까?"
        )
    }

    static let dontMonitor = Phrase(
        zh: "不監控",
        en: "Don’t Monitor",
        es: "No supervisar",
        de: "Nicht überwachen",
        fr: "Ne pas surveiller",
        ja: "監視しない",
        ko: "모니터링 안 함"
    )

    static let monitor = Phrase(
        zh: "監控",
        en: "Monitor",
        es: "Supervisar",
        de: "Überwachen",
        fr: "Surveiller",
        ja: "監視する",
        ko: "모니터링"
    )

    static let about = Phrase(
        zh: "關於 Stein",
        en: "About Stein",
        es: "Acerca de Stein",
        de: "Über Stein",
        fr: "À propos de Stein",
        ja: "Stein について",
        ko: "Stein에 관하여"
    )

    static let frequency = Phrase(
        zh: "檢查更新頻率",
        en: "Update Check Frequency",
        es: "Frecuencia de búsqueda de actualizaciones",
        de: "Häufigkeit der Update-Suche",
        fr: "Fréquence de recherche des mises à jour",
        ja: "アップデートの確認頻度",
        ko: "업데이트 확인 주기"
    )

    static let language = Phrase(
        zh: "語言",
        en: "Language",
        es: "Idioma",
        de: "Sprache",
        fr: "Langue",
        ja: "言語",
        ko: "언어"
    )

    static let closeWindow = Phrase(
        zh: "關閉視窗",
        en: "Close Window",
        es: "Cerrar ventana",
        de: "Fenster schließen",
        fr: "Fermer la fenêtre",
        ja: "ウインドウを閉じる",
        ko: "윈도우 닫기"
    )

    static let quit = Phrase(
        zh: "結束 Stein",
        en: "Quit Stein",
        es: "Salir de Stein",
        de: "Stein beenden",
        fr: "Quitter Stein",
        ja: "Stein を終了",
        ko: "Stein 종료"
    )
}
