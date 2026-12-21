package extension Phrase {
    static let cannotInspect = Phrase(
        zh: "無法讀取執行狀態",
        en: "Cannot inspect running processes",
        es: "No se pueden consultar los procesos en ejecución.",
        de: "Laufende Prozesse lassen sich nicht prüfen.",
        fr: "Impossible d’examiner les processus en cours.",
        ja: "実行中のプロセスを確認できません。"
    )

    static let incompleteSnapshot = Phrase(
        zh: "無法確認執行狀態",
        en: "Incomplete process snapshot",
        es: "La lista de procesos está incompleta.",
        de: "Die Prozessliste ist unvollständig.",
        fr: "La liste des processus est incomplète.",
        ja: "プロセス一覧が不完全です。"
    )

    static let unknownPaths = Phrase(
        zh: "無法查核程式路徑",
        en: "Cannot verify executable paths",
        es: "No se pueden verificar las rutas de los ejecutables.",
        de: "Die Pfade der ausführbaren Dateien lassen sich nicht prüfen.",
        fr: "Impossible de vérifier les chemins des exécutables.",
        ja: "実行ファイルのパスを確認できません。"
    )

    static let notInstalled = Phrase(
        zh: "尚未安裝",
        en: "Not installed",
        es: "Sin instalar",
        de: "Nicht installiert",
        fr: "Non installé",
        ja: "未インストール"
    )

    static let unmonitoredDependency = Phrase(
        zh: "未監控的相依套件",
        en: "Unmonitored dependency",
        es: "Dependencia sin supervisar",
        de: "Nicht überwachte Abhängigkeit",
        fr: "Dépendance non surveillée",
        ja: "監視対象外の依存パッケージ"
    )

    static func dependencyQuestion(_ list: String, _ name: String) -> Phrase {
        Phrase(
            zh: "更新 \(list) 需要一併更新 \(name)。\n同意僅限本次。略過後，將在下一版本時提醒。",
            en: "Updating \(list) also requires \(name).\nApproval applies only to this batch. Skipping defers until a new version.",
            es: "Para actualizar \(list), también se necesita \(name).\nEl permiso solo se aplica a este lote. Si omites la actualización, recibirás un aviso cuando haya otra versión.",
            de: "Für das Update von \(list) ist auch \(name) erforderlich.\nDie Zustimmung gilt nur für diesen Vorgang. Wenn du das Update überspringst, erinnert dich Stein bei der nächsten Version.",
            fr: "La mise à jour de \(list) nécessite aussi \(name).\nVotre accord ne vaut que pour ce lot. Si vous ignorez la mise à jour, Stein vous avertira à la prochaine version.",
            ja: "\(list) のアップデートには \(name) も必要です。\n許可は今回のみ有効です。スキップすると次のバージョンで再度お知らせします。"
        )
    }

    static let skipUpdate = Phrase(
        zh: "略過此更新",
        en: "Skip Update",
        es: "Omitir actualización",
        de: "Update überspringen",
        fr: "Ignorer la mise à jour",
        ja: "スキップ"
    )

    static let allowUpgrade = Phrase(
        zh: "同意升級",
        en: "Allow Upgrade",
        es: "Permitir actualización",
        de: "Update erlauben",
        fr: "Autoriser la mise à jour",
        ja: "アップデートを許可"
    )

    static let appInUse = Phrase(
        zh: "程式正在執行",
        en: "App in use",
        es: "App en uso",
        de: "App in Verwendung",
        fr: "App en cours d’utilisation",
        ja: "アプリを使用中"
    )

    static func quitQuestion(_ name: String) -> Phrase {
        Phrase(
            zh: "要關閉 \(name) 嗎？",
            en: "Quit \(name)?",
            es: "¿Cerrar \(name)?",
            de: "\(name) beenden?",
            fr: "Quitter \(name) ?",
            ja: "\(name) を終了しますか？"
        )
    }

    static let remindLater = Phrase(
        zh: "稍後提醒",
        en: "Remind Me Later",
        es: "Recordar más tarde",
        de: "Später erinnern",
        fr: "Me le rappeler plus tard",
        ja: "後で通知"
    )

    static let quitApp = Phrase(
        zh: "關閉 App",
        en: "Quit App",
        es: "Cerrar app",
        de: "App beenden",
        fr: "Quitter l’app",
        ja: "アプリを終了"
    )

    static let checkAgain = Phrase(
        zh: "重新檢查",
        en: "Check Again",
        es: "Volver a comprobar",
        de: "Erneut prüfen",
        fr: "Vérifier à nouveau",
        ja: "再確認"
    )

    static let backgroundOnly = Phrase(
        zh: "只偵測到背景程序。請自行正常結束後再繼續，Stein 不會強制停止或重跑命令。",
        en: "Only background processes were found. Stop them normally before continuing. Stein never kills them or replays commands.",
        es: "Solo se detectaron procesos en segundo plano. Ciérralos normalmente antes de continuar. Stein no fuerza el cierre ni repite los comandos.",
        de: "Es laufen nur Hintergrundprozesse. Beende sie regulär, bevor du fortfährst. Stein erzwingt kein Beenden und führt Befehle nicht erneut aus.",
        fr: "Seuls des processus en arrière-plan sont actifs. Quittez-les normalement avant de continuer. Stein ne force pas leur arrêt et ne relance pas les commandes.",
        ja: "バックグラウンドプロセスのみが実行中です。通常の方法で終了してから続けてください。Stein は強制終了やコマンドの再実行を行いません。"
    )

    static func instanceCounts(_ count: Int, _ helpers: Int) -> Phrase {
        Phrase(
            zh: "主實例 \(count) 個，輔助程式 \(helpers) 個。",
            en: "Main instances: \(count)  ·  Helper apps: \(helpers)",
            es: "Instancias principales: \(count)  ·  Apps auxiliares: \(helpers)",
            de: "Hauptinstanzen: \(count)  ·  Hilfsprogramme: \(helpers)",
            fr: "Instances principales : \(count)  ·  Apps auxiliaires : \(helpers)",
            ja: "メインプロセス \(count) 件  ·  ヘルパー \(helpers) 件"
        )
    }

    static let dockerStop = Phrase(
        zh: "停止 Docker Desktop 會中斷本機容器，容器是否重啟取決於其設定。\n",
        en: "Stopping Docker Desktop interrupts local containers. Their restart policies determine which return.\n",
        es: "Al cerrar Docker Desktop se interrumpen los contenedores locales. Sus políticas de reinicio determinan cuáles se reanudan.\n",
        de: "Beim Beenden von Docker Desktop werden lokale Container unterbrochen. Ihre Neustartrichtlinien bestimmen, welche wieder starten.\n",
        fr: "Quitter Docker Desktop interrompt les conteneurs locaux. Leur politique de redémarrage détermine lesquels redémarreront.\n",
        ja: "Docker Desktop を終了するとローカルコンテナが停止します。再起動するかどうかは各コンテナの設定によります。\n"
    )

    static func saveBeforeQuit(_ seconds: String) -> Phrase {
        Phrase(
            zh: "請先儲存所有工作與連線狀態。Stein 會嘗試正常關閉已列入的實例和可驗證的輔助程式，最多等 \(seconds) 秒，不會強制關閉。",
            en: "Save your work and sessions first. Stein requests a normal quit for these instances and verified helpers. It waits up to \(seconds) seconds without forcing a quit.",
            es: "Guarda tu trabajo y tus sesiones. Stein solicitará el cierre normal de estas instancias y de las apps auxiliares verificadas. Esperará hasta \(seconds) segundos sin forzar el cierre.",
            de: "Sichere zuerst deine Arbeit und Sitzungen. Stein fordert diese Instanzen und die überprüften Hilfsprogramme zum regulären Beenden auf und wartet bis zu \(seconds) Sekunden. Das Beenden wird nicht erzwungen.",
            fr: "Enregistrez votre travail et vos sessions. Stein demandera à ces instances et aux apps auxiliaires vérifiées de quitter normalement et attendra jusqu’à \(seconds) secondes sans forcer l’arrêt.",
            ja: "作業内容とセッションを保存してください。Stein は対象のインスタンスと確認済みのヘルパーに通常の終了を要求し、最大 \(seconds) 秒待ちます。強制終了はしません。"
        )
    }

    static let reopenOnce = Phrase(
        zh: "整批結束後只重開一次。視窗、分頁和連線能否還原由 App 決定。",
        en: "Stein reopens the app once at the end of the batch. The app controls which windows, tabs and connections return.",
        es: "Stein volverá a abrir la app una sola vez al terminar el lote. La app decide qué ventanas, pestañas y conexiones se restauran.",
        de: "Stein öffnet die App nach allen Updates einmal. Die App bestimmt, welche Fenster, Tabs und Verbindungen wiederhergestellt werden.",
        fr: "Stein rouvrira l’app une seule fois à la fin du lot. L’app détermine les fenêtres, onglets et connexions à restaurer.",
        ja: "すべての処理が終わると、Stein はアプリを 1 回だけ開き直します。ウインドウ、タブ、接続の復元はアプリの仕様によります。"
    )

    static let stayClosed = Phrase(
        zh: "主程式目前沒有執行，更新後不會啟動。",
        en: "The main app is not running and will stay closed.",
        es: "La app principal no está en ejecución y permanecerá cerrada.",
        de: "Die Haupt-App läuft nicht und bleibt geschlossen.",
        fr: "L’app principale est fermée et le restera.",
        ja: "メインアプリは起動していないため、更新後も開きません。"
    )

    static let unknownSignature = Phrase(
        zh: "無法確認原 App 的身分或簽章，請自行退出後再重試。",
        en: "Could not identify the original app or its signature. Quit it manually and retry.",
        es: "No se pudo identificar la app original o su firma. Ciérrala manualmente y vuelve a intentarlo.",
        de: "Die ursprüngliche App oder ihre Signatur konnte nicht geprüft werden. Beende die App manuell und versuche es erneut.",
        fr: "Impossible d’identifier l’app d’origine ou sa signature. Quittez-la manuellement et réessayez.",
        ja: "元のアプリまたは署名を確認できません。手動で終了してから再試行してください。"
    )

    static let invalidDockerTool = Phrase(
        zh: "無法驗證 Docker Desktop 的停止工具，請手動正常退出。",
        en: "Could not verify the Docker Desktop stop tool. Quit Desktop manually.",
        es: "No se pudo verificar la herramienta de cierre de Docker Desktop. Cierra Docker Desktop manualmente.",
        de: "Das Werkzeug zum Beenden von Docker Desktop konnte nicht überprüft werden. Beende Docker Desktop manuell.",
        fr: "Impossible de vérifier l’outil d’arrêt de Docker Desktop. Quittez Docker Desktop manuellement.",
        ja: "Docker Desktop の終了ツールを確認できません。手動で Docker Desktop を終了してください。"
    )

    static let validationStopped = Phrase(
        zh: "重開前的檢查中斷，請手動開啟。",
        en: "Validation was interrupted. Reopen manually.",
        es: "Se interrumpió la verificación. Abre la app manualmente.",
        de: "Die Prüfung wurde unterbrochen. Öffne die App manuell.",
        fr: "La vérification a été interrompue. Rouvrez l’app manuellement.",
        ja: "検証が中断されました。手動で開いてください。"
    )

    static let newAppUnverified = Phrase(
        zh: "已更新，但無法驗證新版 App 的完整性或開發者，未自動重開。",
        en: "Updated, but the new app or its publisher could not be verified. Not reopened.",
        es: "La actualización terminó, pero no se pudo verificar la nueva app o su desarrollador. La app sigue cerrada.",
        de: "Update abgeschlossen. Die neue App oder ihr Entwickler konnte nicht verifiziert werden. Die App bleibt geschlossen.",
        fr: "Mise à jour terminée. Impossible de vérifier la nouvelle app ou son éditeur. L’app reste fermée.",
        ja: "更新は完了しましたが、新しいアプリまたは開発元を確認できないため、開き直しませんでした。"
    )

    static let oldAppUnverified = Phrase(
        zh: "無法確認原版 App 仍完整，未自動重開。請檢查安裝狀態。",
        en: "The original app could not be verified. Check the installation before reopening.",
        es: "No se pudo verificar la app original. Comprueba la instalación antes de abrirla.",
        de: "Die ursprüngliche App konnte nicht verifiziert werden. Prüfe die Installation vor dem Öffnen.",
        fr: "Impossible de vérifier l’app d’origine. Vérifiez son installation avant de la rouvrir.",
        ja: "元のアプリを検証できません。開き直す前にインストール状態を確認してください。"
    )

    static let possibleDuplicate = Phrase(
        zh: "無法排除其他執行中的實例或背景程序，未重複啟動。",
        en: "Another instance or background process may be running. No additional launch was requested.",
        es: "Puede haber otra instancia o proceso en segundo plano en ejecución. No se abrió otra instancia.",
        de: "Möglicherweise läuft noch eine Instanz oder ein Hintergrundprozess. Es wurde keine weitere Instanz gestartet.",
        fr: "Une autre instance ou un processus en arrière-plan est peut-être actif. Aucune autre instance n’a été lancée.",
        ja: "別のインスタンスまたはバックグラウンドプロセスが実行中の可能性があるため、重複起動を見送りました。"
    )

    static let reopenUnconfirmed = Phrase(
        zh: "未能確認 App 已重開，請手動開啟。",
        en: "Relaunch was not confirmed. Open the app manually.",
        es: "No se pudo confirmar la reapertura. Abre la app manualmente.",
        de: "Der Neustart wurde nicht bestätigt. Öffne die App manuell.",
        fr: "Impossible de confirmer la réouverture. Ouvrez l’app manuellement.",
        ja: "再起動を確認できません。手動でアプリを開いてください。"
    )

    static let instanceChanged = Phrase(
        zh: "偵測到新的執行實例，或無法確認程式身分。已停止送出關閉要求，24 小時後再提醒。",
        en: "A new instance appeared or the app could not be identified. No further quit requests will be sent. Stein will remind you in 24 hours.",
        es: "Ha aparecido otra instancia o no se pudo identificar la app. Stein no volverá a solicitar el cierre y te lo recordará en 24 horas.",
        de: "Eine neue Instanz wurde gestartet oder die App konnte nicht erkannt werden. Stein fordert das Beenden nicht erneut an und erinnert dich in 24 Stunden.",
        fr: "Une nouvelle instance est apparue ou l’app n’a pas pu être identifiée. Stein ne demandera plus sa fermeture et vous le rappellera dans 24 heures.",
        ja: "新たなインスタンスが起動したか、アプリを識別できませんでした。終了要求を停止し、24 時間後にもう一度お知らせします。"
    )
}
