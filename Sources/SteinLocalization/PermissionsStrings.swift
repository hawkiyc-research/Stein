package extension Phrase {
    static let allowBackground = Phrase(
        zh: "請在「系統設定」允許 Stein 於背景執行。",
        en: "Allow Stein to run in the background in System Settings.",
        es: "Permite que Stein se ejecute en segundo plano en Ajustes del Sistema.",
        de: "Erlaube Stein in den Systemeinstellungen, im Hintergrund zu laufen.",
        fr: "Autorisez Stein à s’exécuter en arrière-plan dans Réglages Système.",
        ja: "「システム設定」で Stein のバックグラウンド実行を許可してください。"
    )

    static let invalidLoginFiles = Phrase(
        zh: "Stein 的登入服務檔案不完整，請重新安裝 Stein。",
        en: "Login service files are missing or invalid. Reinstall Stein.",
        es: "Faltan archivos del servicio de inicio de sesión o no son válidos. Vuelve a instalar Stein.",
        de: "Die Dateien des Anmeldedienstes fehlen oder sind ungültig. Installiere Stein erneut.",
        fr: "Les fichiers du service d’ouverture de session sont absents ou invalides. Réinstallez Stein.",
        ja: "ログインサービスのファイルが見つからないか無効です。Stein を再インストールしてください。"
    )

    static func loginNotVerified(_ reason: String) -> Phrase {
        Phrase(
            zh: "無法確認登入服務已註冊\(reason)。按此重試。",
            en: "Could not verify login registration\(reason). Click to retry.",
            es: "No se pudo verificar el registro al iniciar sesión\(reason). Haz clic para reintentar.",
            de: "Die Registrierung für die Anmeldung konnte nicht geprüft werden\(reason). Klicke zum Wiederholen.",
            fr: "Impossible de vérifier l’inscription à l’ouverture de session\(reason). Cliquez pour réessayer.",
            ja: "ログイン項目の登録を確認できません\(reason)。クリックして再試行してください。"
        )
    }

    static let verifyPermissions = Phrase(
        zh: "請確認 SteinUpdater 的 App 管理與 Stein 的背景執行權限，再重試。",
        en: "Check SteinUpdater App Management and Stein background activity, then retry.",
        es: "Comprueba «Gestión de las apps» para SteinUpdater y la actividad en segundo plano de Stein. Vuelve a intentarlo.",
        de: "Prüfe die App-Verwaltung für SteinUpdater und die Hintergrundaktivität von Stein. Versuche es dann erneut.",
        fr: "Vérifiez « Gestion des apps » pour SteinUpdater et l’activité en arrière-plan de Stein, puis réessayez.",
        ja: "SteinUpdater の「アプリ管理」と Stein のバックグラウンド実行を確認して再試行してください。"
    )

    static let managementUnavailable = Phrase(
        zh: "無法確認 App 管理權限。請檢查系統設定，Stein 會再試一次。",
        en: "Stein can’t verify App Management. Check System Settings. Stein will retry.",
        es: "Stein no puede verificar «Gestión de las apps». Revisa Ajustes del Sistema. Stein volverá a intentarlo.",
        de: "Stein kann die App-Verwaltung nicht prüfen. Überprüfe die Systemeinstellungen. Stein versucht es erneut.",
        fr: "Stein ne peut pas vérifier « Gestion des apps ». Consultez Réglages Système. Stein réessaiera.",
        ja: "「アプリ管理」の権限を確認できません。システム設定を確認してください。Stein が再試行します。"
    )

    static let allowManagement = Phrase(
        zh: "在「隱私權與安全性」的「App 管理」中允許 Stein。",
        en: "Allow Stein in Privacy & Security → App Management.",
        es: "Activa Stein en Privacidad y seguridad → Gestión de las apps.",
        de: "Erlaube Stein unter „Datenschutz & Sicherheit“ → „App-Verwaltung“.",
        fr: "Autorisez Stein dans Confidentialité et sécurité → Gestion des apps.",
        ja: "「プライバシーとセキュリティ」→「アプリ管理」で Stein を許可してください。"
    )

    static let managementHelp = Phrase(
        zh: "允許 Stein 透過 Homebrew 更新你選取的 App。",
        en: "Allow Stein to update the apps you select through Homebrew.",
        es: "Permite que Stein actualice las apps que elijas mediante Homebrew.",
        de: "Erlaube Stein, ausgewählte Apps über Homebrew zu aktualisieren.",
        fr: "Autorisez Stein à mettre à jour les apps choisies via Homebrew.",
        ja: "Stein が Homebrew で選択したアプリをアップデートすることを許可します。"
    )

    static let backgroundHelp = Phrase(
        zh: "允許 Stein 在登入時啟動，並定期檢查更新。",
        en: "Allow Stein to start at login and check for updates periodically.",
        es: "Permite que Stein se abra al iniciar sesión y busque actualizaciones periódicamente.",
        de: "Erlaube Stein, bei der Anmeldung zu starten und regelmäßig nach Updates zu suchen.",
        fr: "Autorisez Stein à s’ouvrir à la connexion et à rechercher régulièrement des mises à jour.",
        ja: "ログイン時に Stein を起動し、定期的にアップデートを確認します。"
    )

    static let noSelection = Phrase(
        zh: "尚未選擇監控項目",
        en: "No items selected for monitoring",
        es: "No hay elementos seleccionados",
        de: "Keine Einträge zur Überwachung ausgewählt",
        fr: "Aucun élément à surveiller",
        ja: "監視する項目が選択されていません"
    )

    static func monitorCount(_ count: Int) -> Phrase {
        Phrase(
            zh: "正在監控 \(count) 個項目",
            en: count == 1 ? "Monitoring 1 item" : "Monitoring \(count) items",
            es: "Elementos supervisados: \(count)",
            de: "Überwachte Einträge: \(count)",
            fr: "Éléments surveillés : \(count)",
            ja: "\(count) 項目を監視中"
        )
    }

    static func updaterUnavailable(_ helperName: String) -> Phrase {
        Phrase(
            zh: "請確認 macOS 允許開啟 \(helperName)，並檢查 Homebrew 安裝。",
            en: "Check that macOS allows \(helperName) to open and verify its installation.",
            es: "Verifica la instalación de \(helperName) y comprueba que macOS permita abrirlo.",
            de: "Prüfe die Installation von \(helperName) und ob macOS das Öffnen erlaubt.",
            fr: "Vérifiez l’installation de \(helperName) et assurez-vous que macOS autorise son ouverture.",
            ja: "macOS で \(helperName) の起動が許可されているか、正しくインストールされているか確認してください。"
        )
    }

    static func updaterHelp(_ helperName: String, _ appName: String) -> Phrase {
        Phrase(
            zh: "允許 \(helperName) 在 \(appName) 結束後更新主程式。",
            en: "Allow \(helperName) to update \(appName) after it quits.",
            es: "Permite que \(helperName) actualice \(appName) tras el cierre de la app principal.",
            de: "Erlaube \(helperName), die App \(appName) nach dem Beenden zu aktualisieren.",
            fr: "Autorisez \(helperName) à mettre à jour \(appName) une fois l’app principale fermée.",
            ja: "\(appName) の終了後に \(helperName) がメインアプリをアップデートすることを許可します。"
        )
    }

    static let backgroundActivity = Phrase(
        zh: "背景執行",
        en: "Background Activity",
        es: "Actividad en segundo plano",
        de: "Hintergrundaktivität",
        fr: "Activité en arrière-plan",
        ja: "バックグラウンド実行"
    )

    static let checking = Phrase(
        zh: "確認中",
        en: "Checking",
        es: "Comprobando",
        de: "Wird geprüft",
        fr: "Vérification",
        ja: "確認中"
    )

    static let allowed = Phrase(
        zh: "已允許",
        en: "Allowed",
        es: "Permitido",
        de: "Erlaubt",
        fr: "Autorisé",
        ja: "許可済み"
    )

    static let unavailable = Phrase(
        zh: "無法確認",
        en: "Unavailable",
        es: "No disponible",
        de: "Nicht verfügbar",
        fr: "Indisponible",
        ja: "確認できません"
    )

    static let notAllowed = Phrase(
        zh: "未允許",
        en: "Not allowed",
        es: "Sin permiso",
        de: "Nicht erlaubt",
        fr: "Non autorisé",
        ja: "未許可"
    )

    static let retryRegistration = Phrase(
        zh: "重試登錄",
        en: "Retry Registration",
        es: "Reintentar registro",
        de: "Erneut registrieren",
        fr: "Réinscrire",
        ja: "再登録"
    )

    static let openSettings = Phrase(
        zh: "開啟設定",
        en: "Open Settings",
        es: "Abrir ajustes",
        de: "Einstellungen öffnen",
        fr: "Ouvrir les réglages",
        ja: "設定を開く"
    )
}
