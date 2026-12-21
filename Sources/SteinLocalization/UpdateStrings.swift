package extension Phrase {
    static let checkComponents = Phrase(
        zh: "Stein 元件、更新版本或鎖定狀態有變，請重新檢查。",
        en: "Check the Stein components, update versions and pins again.",
        es: "Vuelve a comprobar los componentes de Stein, las versiones disponibles y las versiones fijadas.",
        de: "Prüfe die Stein-Komponenten, verfügbaren Updates und fixierten Versionen erneut.",
        fr: "Revérifiez les composants de Stein, les mises à jour et les versions épinglées.",
        ja: "Stein の各コンポーネント、更新先のバージョン、固定状況を再確認してください。"
    )

    static let checkingDependencies = Phrase(
        zh: "檢查相依套件",
        en: "Checking dependencies",
        es: "Verificando dependencias",
        de: "Abhängigkeiten prüfen",
        fr: "Vérification des dépendances",
        ja: "依存関係を確認中"
    )

    static let waitingForQuit = Phrase(
        zh: "等待關閉",
        en: "Waiting for exit",
        es: "Esperando el cierre",
        de: "Warten auf Beenden",
        fr: "Fermeture en attente",
        ja: "終了を待機中"
    )

    static let updating = Phrase(
        zh: "正在更新",
        en: "Updating",
        es: "Actualizando",
        de: "Wird aktualisiert",
        fr: "Mise à jour en cours",
        ja: "アップデート中"
    )

    static let updated = Phrase(
        zh: "更新完成",
        en: "Updated",
        es: "Actualizado",
        de: "Aktualisiert",
        fr: "À jour",
        ja: "完了"
    )

    static let remindTomorrow = Phrase(
        zh: "24 小時後提醒",
        en: "Remind in 24 hours",
        es: "Recordar en 24 h",
        de: "In 24 Std. erinnern",
        fr: "Rappel dans 24 h",
        ja: "24 時間後に通知"
    )

    static let nextVersion = Phrase(
        zh: "下一版本提醒",
        en: "Next version",
        es: "Próxima versión",
        de: "Nächste Version",
        fr: "Prochaine version",
        ja: "次のバージョン"
    )

    static let unchanged = Phrase(
        zh: "維持原版本",
        en: "Unchanged",
        es: "Sin cambios",
        de: "Unverändert",
        fr: "Inchangé",
        ja: "変更なし"
    )

    static let failed = Phrase(
        zh: "更新失敗",
        en: "Failed",
        es: "Error",
        de: "Fehlgeschlagen",
        fr: "Échec",
        ja: "失敗"
    )

    static let timeoutPrefix = Phrase(
        zh: "關閉逾時。",
        en: "Quit timed out. ",
        es: "Se agotó el tiempo de espera para el cierre. ",
        de: "Zeitüberschreitung beim Beenden. ",
        fr: "Délai de fermeture dépassé. ",
        ja: "終了待ちがタイムアウトしました。"
    )

    static let helpersRunning = Phrase(
        zh: "主程式已退出，以下子程序仍在執行。請正常結束後重試。",
        en: "The main app quit, but these processes are still running. Quit them normally and retry.",
        es: "La app principal se ha cerrado, pero estos procesos siguen activos. Ciérralos normalmente e inténtalo de nuevo.",
        de: "Die Haupt-App wurde beendet, aber diese Prozesse laufen noch. Beende sie regulär und versuche es erneut.",
        fr: "L’app principale est fermée, mais ces processus sont toujours actifs. Fermez-les normalement, puis réessayez.",
        ja: "メインアプリは終了しましたが、次のプロセスは実行中です。通常の手順で終了し、もう一度お試しください。"
    )

    static let processesRunning = Phrase(
        zh: "以下程序仍在執行。請正常結束後重試。",
        en: "These processes are still running. Quit them normally and retry.",
        es: "Estos procesos siguen activos. Ciérralos normalmente e inténtalo de nuevo.",
        de: "Diese Prozesse laufen noch. Beende sie regulär und versuche es erneut.",
        fr: "Ces processus sont toujours actifs. Fermez-les normalement, puis réessayez.",
        ja: "次のプロセスは実行中です。通常の手順で終了し、もう一度お試しください。"
    )

    static func exitTimeout(_ seconds: String) -> Phrase {
        Phrase(
            zh: "\(seconds) 秒內未能確認程式已退出，請檢查背景程序或未完成的操作。",
            en: "Exit was not confirmed in \(seconds) seconds. Check background processes or pending work.",
            es: "No se confirmó el cierre en \(seconds) segundos. Comprueba si hay procesos en segundo plano o tareas pendientes.",
            de: "Das Beenden wurde innerhalb von \(seconds) Sekunden nicht bestätigt. Prüfe Hintergrundprozesse und ausstehende Aufgaben.",
            fr: "Fermeture non confirmée après \(seconds) secondes. Vérifiez les processus en arrière-plan ou les tâches en attente.",
            ja: "\(seconds) 秒以内に終了を確認できませんでした。バックグラウンドプロセスや未完了の作業を確認してください。"
        )
    }

    static let unsafeQuit = Phrase(
        zh: "無法安全關閉，請手動關閉再重試。",
        en: "Unable to quit safely. Close the app and retry.",
        es: "No se puede cerrar la app de forma segura. Ciérrala y vuelve a intentarlo.",
        de: "Die App kann nicht sicher beendet werden. Beende sie selbst und versuche es erneut.",
        fr: "Impossible de quitter l’app en toute sécurité. Fermez-la, puis réessayez.",
        ja: "安全に終了できません。アプリを終了してからもう一度お試しください。"
    )

    static let installationChanged = Phrase(
        zh: "安裝版本已變更，請重新檢查。",
        en: "Installation changed. Check again.",
        es: "La instalación ha cambiado. Vuelve a comprobarla.",
        de: "Installation geändert. Bitte erneut prüfen.",
        fr: "L’installation a changé. Relancez la recherche.",
        ja: "インストール状況が変わりました。再確認してください。"
    )

    static let separateHandoff = Phrase(
        zh: "需要由 Stein 安全交接更新。",
        en: "Stein requires a separate handoff.",
        es: "Stein requiere una transferencia por separado.",
        de: "Stein erfordert eine separate Übergabe.",
        fr: "Stein nécessite un transfert distinct.",
        ja: "Stein の更新には個別の引き継ぎが必要です。"
    )

    static let dependenciesChanged = Phrase(
        zh: "相依項目已變更，請重試以重新確認。",
        en: "Dependencies changed. Retry to review.",
        es: "Las dependencias han cambiado. Vuelve a intentarlo para revisarlas.",
        de: "Abhängigkeiten geändert. Versuche es erneut, um sie zu prüfen.",
        fr: "Les dépendances ont changé. Réessayez pour les examiner.",
        ja: "依存関係が変わりました。再試行して確認してください。"
    )

    static let installationsChanged = Phrase(
        zh: "安裝紀錄已變更，請重試。",
        en: "Installations changed. Retry.",
        es: "Las instalaciones han cambiado. Vuelve a intentarlo.",
        de: "Installationen geändert. Versuche es erneut.",
        fr: "Les installations ont changé. Réessayez.",
        ja: "インストール状況が変わりました。もう一度お試しください。"
    )

    static let cancelledUnconfirmed = Phrase(
        zh: "已取消授權，無法確認原安裝仍完整。請檢查安裝狀態。",
        en: "Authorization cancelled. The original installation could not be confirmed. Check the installation.",
        es: "Autorización cancelada. No se pudo confirmar la instalación original. Comprueba la instalación.",
        de: "Autorisierung abgebrochen. Die ursprüngliche Installation konnte nicht bestätigt werden. Prüfe die Installation.",
        fr: "Autorisation annulée. Impossible de confirmer l’installation d’origine. Vérifiez l’installation.",
        ja: "認証がキャンセルされ、元のインストールを確認できませんでした。インストール状況を確認してください。"
    )

    static let cancelledModified = Phrase(
        zh: "已取消授權。Homebrew 可能已變更舊版或相依套件，請檢查安裝狀態。",
        en: "Authorization cancelled. Homebrew may have changed the previous version or dependencies. Check the installation.",
        es: "Autorización cancelada. Es posible que Homebrew haya cambiado la versión anterior o las dependencias. Comprueba la instalación.",
        de: "Autorisierung abgebrochen. Homebrew hat möglicherweise die bisherige Version oder Abhängigkeiten geändert. Prüfe die Installation.",
        fr: "Autorisation annulée. Homebrew a peut-être modifié la version précédente ou les dépendances. Vérifiez l’installation.",
        ja: "認証がキャンセルされました。Homebrew が以前のバージョンや依存関係を変更した可能性があります。インストール状況を確認してください。"
    )
}
