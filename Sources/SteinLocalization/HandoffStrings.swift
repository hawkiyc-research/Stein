package extension Phrase {
    static let handoffTimeout = Phrase(
        zh: "Stein 與 SteinUpdater 交接失敗或逾時。",
        en: "The Stein handoff failed or timed out.",
        es: "La transferencia de Stein ha fallado o ha tardado demasiado.",
        de: "Die Übergabe von Stein ist fehlgeschlagen oder dauerte zu lange.",
        fr: "Le transfert de Stein a échoué ou le délai a expiré.",
        ja: "Stein の引き継ぎに失敗したか、時間切れになりました。"
    )

    static let invalidPair = Phrase(
        zh: "無法確認 Stein 及 SteinUpdater 的安裝位置、簽章或版本。請結束程式後用 Homebrew 檢查安裝。",
        en: "Could not verify the locations, signatures or versions of Stein and SteinUpdater. Quit and check the Homebrew installation.",
        es: "No se pudieron verificar las ubicaciones, firmas o versiones de Stein y SteinUpdater. Sal y comprueba la instalación de Homebrew.",
        de: "Speicherorte, Signaturen oder Versionen von Stein und SteinUpdater konnten nicht überprüft werden. Beende die App und prüfe die Homebrew-Installation.",
        fr: "Impossible de vérifier les emplacements, les signatures ou les versions de Stein et SteinUpdater. Quittez l’app et vérifiez l’installation Homebrew.",
        ja: "Stein と SteinUpdater の場所、署名、またはバージョンを確認できません。終了して Homebrew のインストール状況を確認してください。"
    )

    static let alreadyUpdating = Phrase(
        zh: "Stein 正在交接更新。",
        en: "A Stein update is already in progress.",
        es: "Ya hay una actualización de Stein en curso.",
        de: "Stein wird bereits aktualisiert.",
        fr: "Une mise à jour de Stein est déjà en cours.",
        ja: "Stein はすでにアップデート中です。"
    )

    static func otherInstance(_ instances: String) -> Phrase {
        Phrase(
            zh: "偵測到另一個執行中的 \(instances)，已停止更新。",
            en: "Another instance of \(instances) is running. Update stopped.",
            es: "Hay otra instancia en ejecución de \(instances). Se ha detenido la actualización.",
            de: "Eine weitere Instanz von \(instances) läuft. Das Update wurde gestoppt.",
            fr: "Une autre instance de \(instances) est en cours d’exécution. Mise à jour interrompue.",
            ja: "\(instances) の別のインスタンスが実行中です。アップデートを中止しました。"
        )
    }

    static func staleInstance(_ name: String) -> Phrase {
        Phrase(
            zh: "\(name) 已結束，但 macOS 的執行清單仍未確認清空，已停止更新。",
            en: "\(name) exited, but the macOS running app list did not clear. Update stopped.",
            es: "\(name) ha finalizado, pero macOS aún la muestra en ejecución. Se ha detenido la actualización.",
            de: "\(name) wurde beendet, wird von macOS aber noch als aktiv aufgeführt. Das Update wurde gestoppt.",
            fr: "\(name) a quitté, mais macOS l’affiche toujours dans la liste des apps actives. Mise à jour interrompue.",
            ja: "\(name) は終了しましたが、macOS の実行中のアプリ一覧に残っています。アップデートを中止しました。"
        )
    }

    static func quitTimeout(_ name: String) -> Phrase {
        Phrase(
            zh: "等待 \(name) 結束逾時。",
            en: "Timed out waiting for \(name) to exit.",
            es: "Se agotó el tiempo de espera para que se cerrara \(name).",
            de: "Zeitüberschreitung beim Warten auf das Beenden von \(name).",
            fr: "Délai d’attente dépassé pour la fermeture de \(name).",
            ja: "\(name) の終了待ちがタイムアウトしました。"
        )
    }

    static let waitingForStein = Phrase(
        zh: "正在等待 Stein 結束",
        en: "Waiting for Stein to quit",
        es: "Esperando a que se cierre Stein",
        de: "Warten auf das Beenden von Stein",
        fr: "En attente de la fermeture de Stein",
        ja: "Stein の終了を待機中"
    )

    static let updatingStein = Phrase(
        zh: "正在更新 Stein",
        en: "Updating Stein",
        es: "Actualizando Stein",
        de: "Stein wird aktualisiert",
        fr: "Mise à jour de Stein",
        ja: "Stein をアップデート中"
    )

    static let reopeningStein = Phrase(
        zh: "正在重新啟動 Stein",
        en: "Reopening Stein",
        es: "Volviendo a abrir Stein",
        de: "Stein wird erneut geöffnet",
        fr: "Réouverture de Stein",
        ja: "Stein を再起動中"
    )

    static func cannotReopen(_ name: String) -> Phrase {
        Phrase(
            zh: "未能重新開啟 \(name)",
            en: "Could not reopen \(name)",
            es: "No se pudo volver a abrir \(name)",
            de: "\(name) konnte nicht erneut geöffnet werden",
            fr: "Impossible de rouvrir \(name)",
            ja: "\(name) を再度開けませんでした"
        )
    }

    static let blockedLaunch = Phrase(
        zh: "請檢查「系統設定 → 隱私權與安全性」是否阻擋啟動。「重試開啟」只會重開程式，不會再執行更新。",
        en: "Check System Settings → Privacy & Security for a blocked launch. Retry Opening only launches the app. It does not repeat the update.",
        es: "Comprueba si se ha bloqueado la apertura en Ajustes del Sistema → Privacidad y seguridad. «Reintentar apertura» solo abre la app, sin repetir la actualización.",
        de: "Prüfe unter „Systemeinstellungen → Datenschutz & Sicherheit“, ob der Start blockiert wurde. „Erneut öffnen“ startet nur die App und wiederholt das Update nicht.",
        fr: "Vérifiez si l’ouverture a été bloquée dans Réglages Système → Confidentialité et sécurité. « Réessayer d’ouvrir » lance uniquement l’app sans répéter la mise à jour.",
        ja: "「システム設定」→「プライバシーとセキュリティ」で起動がブロックされていないか確認してください。「もう一度開く」はアプリを開くだけで、再度アップデートは行いません。"
    )

    static func manualReopen(_ pending: Int) -> Phrase {
        Phrase(
            zh: "若現在結束，請手動重開 \(pending) 個先前關閉的 App。",
            en: pending == 1 ? "If you quit now, reopen the previously closed app manually." : "If you quit now, reopen \(pending) previously closed apps manually.",
            es: "Si sales ahora, tendrás que volver a abrir manualmente las apps cerradas (\(pending)).",
            de: "Wenn du jetzt beendest, musst du die zuvor geschlossenen Apps (\(pending)) selbst öffnen.",
            fr: "Si vous quittez maintenant, vous devrez rouvrir manuellement les apps fermées (\(pending)).",
            ja: "今すぐ終了する場合は、閉じたアプリ（\(pending) 個）を手動で開き直してください。"
        )
    }

    static let retryOpening = Phrase(
        zh: "重試開啟",
        en: "Retry Opening",
        es: "Reintentar apertura",
        de: "Erneut öffnen",
        fr: "Réessayer d’ouvrir",
        ja: "もう一度開く"
    )

    static let quitUpdater = Phrase(
        zh: "結束更新工具",
        en: "Quit Updater",
        es: "Salir del actualizador",
        de: "Updater beenden",
        fr: "Quitter l’utilitaire",
        ja: "アップデータを終了"
    )

    static func approveAndRetry(_ name: String) -> Phrase {
        Phrase(
            zh: "請在「App 管理」允許 \(name)，再按「重試失敗項目」。",
            en: "Allow \(name) in App Management, then click Retry Failed Items.",
            es: "Permite que \(name) gestione apps en «Gestión de las apps» y pulsa «Reintentar fallidos».",
            de: "Erlaube \(name) die App-Verwaltung und klicke dann auf „Fehlgeschlagene wiederholen“.",
            fr: "Autorisez \(name) dans « Gestion des apps », puis cliquez sur « Réessayer les échecs ».",
            ja: "「アプリ管理」で \(name) を許可し、「失敗した項目を再試行」をクリックしてください。"
        )
    }

    static let handoffFailed = Phrase(
        zh: "未能完成 Stein 交接",
        en: "Could not complete the Stein handoff",
        es: "No se completó la transferencia de Stein",
        de: "Übergabe von Stein fehlgeschlagen",
        fr: "Échec du transfert de Stein",
        ja: "Stein の引き継ぎができませんでした"
    )

    static let verifyInstallation = Phrase(
        zh: "請確認 Homebrew 安裝狀態並手動重新開啟 Stein。",
        en: "Check your Homebrew installation and reopen Stein manually.",
        es: "Comprueba la instalación de Homebrew y vuelve a abrir Stein manualmente.",
        de: "Prüfe deine Homebrew-Installation und öffne Stein manuell.",
        fr: "Vérifiez votre installation Homebrew et rouvrez Stein manuellement.",
        ja: "Homebrew のインストール状況を確認し、手動で Stein を開き直してください。"
    )
}
