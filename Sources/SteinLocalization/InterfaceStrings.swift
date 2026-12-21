package extension Phrase {
    static let sampleDrawing = Phrase(
        zh: "繪圖工具 A",
        en: "Drawing App A",
        es: "Dibujo A",
        de: "Zeichen-App A",
        fr: "Dessin A",
        ja: "描画アプリ A"
    )

    static let sampleConverter = Phrase(
        zh: "轉檔工具 B",
        en: "Converter B",
        es: "Conversor B",
        de: "Konverter B",
        fr: "Convertisseur B",
        ja: "変換ツール B"
    )

    static let sampleLibrary = Phrase(
        zh: "共用套件 F",
        en: "Shared library F",
        es: "Biblioteca compartida F",
        de: "Gemeinsame Bibliothek F",
        fr: "Bibliothèque partagée F",
        ja: "共有ライブラリ F"
    )

    static let readingInventory = Phrase(
        zh: "讀取安裝清單",
        en: "Reading inventory",
        es: "Leyendo instalaciones",
        de: "Installationen einlesen",
        fr: "Lecture des installations",
        ja: "インストール一覧を読み込み中"
    )

    static let checkingUpdates = Phrase(
        zh: "正在檢查更新",
        en: "Checking for updates",
        es: "Buscando actualizaciones",
        de: "Update-Suche",
        fr: "Recherche de mises à jour",
        ja: "アップデートを確認中"
    )

    static let itemsToMonitor = Phrase(
        zh: "監控項目選擇",
        en: "Items to monitor",
        es: "Elementos que supervisar",
        de: "Einträge überwachen",
        fr: "Éléments à surveiller",
        ja: "監視項目の選択"
    )

    static let monitoringPaused = Phrase(
        zh: "已暫停監控",
        en: "Monitoring paused",
        es: "Supervisión en pausa",
        de: "Überwachung pausiert",
        fr: "Surveillance en pause",
        ja: "監視を一時停止中"
    )

    static let availableUpdates = Phrase(
        zh: "可用更新",
        en: "Available updates",
        es: "Actualizaciones disponibles",
        de: "Verfügbare Updates",
        fr: "Mises à jour disponibles",
        ja: "利用可能なアップデート"
    )

    static let reminderTitle = Phrase(
        zh: "提醒時間",
        en: "Remind me",
        es: "Recordatorio",
        de: "Erinnerung",
        fr: "Rappel",
        ja: "リマインダー"
    )

    static let progressTitle = Phrase(
        zh: "更新進度",
        en: "Update progress",
        es: "Progreso de la actualización",
        de: "Update-Fortschritt",
        fr: "Progression de la mise à jour",
        ja: "アップデートの進捗"
    )

    static let checkComplete = Phrase(
        zh: "檢查完成",
        en: "Check complete",
        es: "Búsqueda completada",
        de: "Suche abgeschlossen",
        fr: "Recherche terminée",
        ja: "確認完了"
    )

    static let unableToComplete = Phrase(
        zh: "無法完成操作",
        en: "Unable to complete",
        es: "No se pudo completar",
        de: "Vorgang fehlgeschlagen",
        fr: "Opération impossible",
        ja: "処理を完了できません"
    )

    static let homeSubtitle = Phrase(
        zh: "Homebrew 更新管理",
        en: "Homebrew updates",
        es: "Actualizaciones de Homebrew",
        de: "Homebrew-Updates",
        fr: "Mises à jour Homebrew",
        ja: "Homebrew のアップデート管理"
    )

    static func selectionFraction(_ selected: Int, _ total: Int) -> Phrase {
        Phrase(
            zh: "已選取 \(selected) / \(total) 個項目",
            en: "\(selected) of \(total) selected",
            es: "Selección: \(selected) de \(total)",
            de: "\(selected) von \(total) ausgewählt",
            fr: "Sélection : \(selected) sur \(total)",
            ja: "\(total) 項目中 \(selected) 項目を選択"
        )
    }

    static func selectionCount(_ selected: Int) -> Phrase {
        Phrase(
            zh: "已選取 \(selected) 個項目",
            en: "\(selected) selected",
            es: "Selección: \(selected)",
            de: "Ausgewählt: \(selected)",
            fr: "Sélection : \(selected)",
            ja: "\(selected) 項目を選択"
        )
    }

    static let waitingForAuthorization = Phrase(
        zh: "等待管理員授權",
        en: "Waiting for authorization",
        es: "Esperando autorización",
        de: "Warten auf Freigabe",
        fr: "En attente d’autorisation",
        ja: "管理者の認証待ち"
    )

    static let verifyingApps = Phrase(
        zh: "正在驗證並重開 App",
        en: "Verifying and reopening apps",
        es: "Verificando y reabriendo apps",
        de: "Apps prüfen und erneut öffnen",
        fr: "Vérification et réouverture des apps",
        ja: "アプリを検証して開き直しています"
    )

    static let updatingBatch = Phrase(
        zh: "正在處理更新",
        en: "Working on your updates",
        es: "Aplicando actualizaciones",
        de: "Updates werden installiert",
        fr: "Mises à jour en cours",
        ja: "アップデートを処理中"
    )

    static func failedCount(_ count: Int) -> Phrase {
        Phrase(
            zh: "\(count) 個項目更新失敗",
            en: "Failed updates · \(count)",
            es: "Actualizaciones fallidas · \(count)",
            de: "Fehlgeschlagene Updates · \(count)",
            fr: "Échecs de mise à jour · \(count)",
            ja: "更新失敗 · \(count) 件"
        )
    }

    static let terminalRequired = Phrase(
        zh: "部分項目需到終端機更新",
        en: "Some items require Terminal",
        es: "Algunos elementos requieren Terminal",
        de: "Einige Updates erfordern das Terminal",
        fr: "Certains éléments nécessitent Terminal",
        ja: "一部の項目はターミナルで更新してください"
    )

    static let reviewNotices = Phrase(
        zh: "處理完畢，請查看項目提示",
        en: "Finished · Review the notices below",
        es: "Proceso finalizado · Revisa los avisos",
        de: "Fertig · Hinweise unten beachten",
        fr: "Terminé · Consultez les avis ci-dessous",
        ja: "処理完了 · 下の注意事項をご確認ください"
    )

    static let updatesComplete = Phrase(
        zh: "本次更新已完成",
        en: "Updates complete",
        es: "Actualizaciones completadas",
        de: "Updates abgeschlossen",
        fr: "Mises à jour terminées",
        ja: "アップデート完了"
    )

    static let noHomebrewItems = Phrase(
        zh: "未選取任何 Homebrew 項目",
        en: "No Homebrew items selected",
        es: "No se ha seleccionado ningún elemento de Homebrew",
        de: "Keine Homebrew-Einträge ausgewählt",
        fr: "Aucun élément Homebrew sélectionné",
        ja: "Homebrew の項目が選択されていません"
    )

    static let idleHelp = Phrase(
        zh: "Stein 會在背景待命，直到你重新選取監控項目。\n這段期間不會檢查更新或詢問新安裝的項目。",
        en: "Stein will stay idle in the background. Update checks and prompts for new installations will resume when you select items to monitor.",
        es: "Stein quedará en espera en segundo plano. Las búsquedas y los avisos de nuevas instalaciones se reanudarán cuando elijas qué supervisar.",
        de: "Stein wartet im Hintergrund. Sobald du wieder Einträge auswählst, sucht Stein nach Updates und fragt nach neuen Installationen.",
        fr: "Stein restera en veille en arrière-plan. La recherche de mises à jour et les demandes pour les nouvelles installations reprendront dès votre prochaine sélection.",
        ja: "Stein はバックグラウンドで待機します。監視項目を再び選択するまで、アップデートの確認や新規インストールの通知を行いません。"
    )

    static let noUpdates = Phrase(
        zh: "沒有需要更新的 App／套件",
        en: "No apps or packages need updating",
        es: "Todas las apps y paquetes están al día",
        de: "Alle Apps und Pakete sind aktuell",
        fr: "Toutes les apps et tous les paquets sont à jour",
        ja: "すべてのアプリとパッケージは最新です"
    )

    static let nextReminder = Phrase(
        zh: "下次提醒",
        en: "Next reminder",
        es: "Próximo recordatorio",
        de: "Nächste Erinnerung",
        fr: "Prochain rappel",
        ja: "次の通知"
    )

    static let selectItems = Phrase(
        zh: "選擇程式要監控的項目",
        en: "Select Items to Monitor",
        es: "Elegir qué supervisar",
        de: "Einträge auswählen",
        fr: "Choisir les éléments à surveiller",
        ja: "監視する項目を選択"
    )

    static let checkUpdates = Phrase(
        zh: "檢查更新",
        en: "Check for Updates",
        es: "Buscar actualizaciones",
        de: "Nach Updates suchen",
        fr: "Rechercher des mises à jour",
        ja: "アップデートを確認"
    )

    static let selectAll = Phrase(
        zh: "全選",
        en: "Select All",
        es: "Seleccionar todo",
        de: "Alle auswählen",
        fr: "Tout sélectionner",
        ja: "すべて選択"
    )

    static let deselectAll = Phrase(
        zh: "全不選",
        en: "Deselect All",
        es: "Deseleccionar todo",
        de: "Alle abwählen",
        fr: "Tout désélectionner",
        ja: "すべて解除"
    )

    static let ok = Phrase(
        zh: "確定",
        en: "OK",
        es: "Aceptar",
        de: "OK",
        fr: "OK",
        ja: "OK"
    )

    static let cancel = Phrase(
        zh: "取消",
        en: "Cancel",
        es: "Cancelar",
        de: "Abbrechen",
        fr: "Annuler",
        ja: "キャンセル"
    )

    static let update = Phrase(
        zh: "更新",
        en: "Update",
        es: "Actualizar",
        de: "Aktualisieren",
        fr: "Mettre à jour",
        ja: "アップデート"
    )

    static let retryFailed = Phrase(
        zh: "重試失敗項目",
        en: "Retry Failed Items",
        es: "Reintentar fallidos",
        de: "Fehlgeschlagene wiederholen",
        fr: "Réessayer les échecs",
        ja: "失敗した項目を再試行"
    )

    static let handleLater = Phrase(
        zh: "稍後處理",
        en: "Handle Later",
        es: "Más tarde",
        de: "Später",
        fr: "Plus tard",
        ja: "後で処理"
    )

    static let item = Phrase(
        zh: "項目",
        en: "Item",
        es: "Elemento",
        de: "Eintrag",
        fr: "Élément",
        ja: "項目"
    )

    static let installed = Phrase(
        zh: "目前版本",
        en: "Installed",
        es: "Instalada",
        de: "Installiert",
        fr: "Installée",
        ja: "現在のバージョン"
    )

    static let latest = Phrase(
        zh: "最新版本",
        en: "Latest",
        es: "Última",
        de: "Neueste",
        fr: "Dernière",
        ja: "最新バージョン"
    )

    static let appsAndCasks = Phrase(
        zh: "應用程式與其他 Cask",
        en: "Apps and other casks",
        es: "Apps y otros casks",
        de: "Apps und weitere Casks",
        fr: "Apps et autres casks",
        ja: "アプリとその他の Cask"
    )

    static let requestedFormulae = Phrase(
        zh: "直接安裝的 Formula",
        en: "Requested formulae",
        es: "Fórmulas instaladas directamente",
        de: "Direkt installierte Formeln",
        fr: "Formules installées directement",
        ja: "直接インストールした Formula"
    )

    static let dependencies = Phrase(
        zh: "相依套件",
        en: "Dependencies",
        es: "Dependencias",
        de: "Abhängigkeiten",
        fr: "Dépendances",
        ja: "依存パッケージ"
    )

    static let unclassified = Phrase(
        zh: "未分類",
        en: "Unclassified",
        es: "Sin clasificar",
        de: "Nicht zugeordnet",
        fr: "Non classé",
        ja: "未分類"
    )

    static let pinnedPrefix = Phrase(
        zh: "已鎖定 · ",
        en: "Pinned · ",
        es: "Versión fijada · ",
        de: "Fixiert · ",
        fr: "Version figée · ",
        ja: "バージョン固定 · "
    )

    static let unversioned = Phrase(
        zh: "未提供版本號",
        en: "Unversioned",
        es: "Sin versión",
        de: "Ohne Version",
        fr: "Sans version",
        ja: "バージョンなし"
    )

    static let current = Phrase(
        zh: "已是最新",
        en: "Current",
        es: "Al día",
        de: "Aktuell",
        fr: "À jour",
        ja: "最新"
    )

    static let requiresSudo = Phrase(
        zh: "需要 sudo 權限",
        en: "Requires sudo",
        es: "Requiere sudo",
        de: "sudo erforderlich",
        fr: "sudo requis",
        ja: "sudo が必要"
    )

    static let checked = Phrase(
        zh: "已勾選",
        en: "Checked",
        es: "Seleccionado",
        de: "Ausgewählt",
        fr: "Coché",
        ja: "選択済み"
    )

    static let unchecked = Phrase(
        zh: "未勾選",
        en: "Unchecked",
        es: "Sin seleccionar",
        de: "Nicht ausgewählt",
        fr: "Décoché",
        ja: "未選択"
    )

    static let sudoHelp = Phrase(
        zh: "需要 sudo 權限，更新時可能會要求輸入 Mac 密碼。",
        en: "Requires sudo. You may be asked for your Mac password during the upgrade.",
        es: "Requiere sudo. Se te puede pedir la contraseña del Mac durante la actualización.",
        de: "sudo erforderlich. Beim Update wirst du eventuell nach deinem Mac-Passwort gefragt.",
        fr: "sudo est requis. Votre mot de passe Mac peut être demandé pendant la mise à jour.",
        ja: "sudo が必要です。更新時に Mac のパスワードを求められる場合があります。"
    )

    static let checkPermissions = Phrase(
        zh: "請確認所列權限",
        en: "Check the listed permissions",
        es: "Revisa los permisos",
        de: "Berechtigungen prüfen",
        fr: "Vérifiez les autorisations",
        ja: "権限を確認してください"
    )

    static let appManagement = Phrase(
        zh: "App 管理",
        en: "App Management",
        es: "Gestión de las apps",
        de: "App-Verwaltung",
        fr: "Gestion des apps",
        ja: "アプリ管理"
    )

    static let background = Phrase(
        zh: "背景執行",
        en: "Background",
        es: "Segundo plano",
        de: "Hintergrund",
        fr: "Arrière-plan",
        ja: "バックグラウンド"
    )

    static let reauthorize = Phrase(
        zh: "新版可能需要重新授權。若開關已開啟，請離開再進入「App 管理」，確認新版的權限。",
        en: "The new version may need approval. If the switch is already on, reopen App Management and check the new version.",
        es: "La nueva versión puede requerir permiso. Si ya está activado, vuelve a abrir «Gestión de las apps» y comprueba la nueva versión.",
        de: "Die neue Version benötigt eventuell eine Freigabe. Ist der Schalter bereits aktiviert, öffne „App-Verwaltung“ erneut und prüfe die neue Version.",
        fr: "La nouvelle version peut nécessiter une autorisation. Si l’option est déjà activée, rouvrez « Gestion des apps » et vérifiez la nouvelle version.",
        ja: "新版では再度許可が必要な場合があります。すでにオンになっている場合も「アプリ管理」を開き直して、新版の権限を確認してください。"
    )

    static let updateStatus = Phrase(
        zh: "更新狀態",
        en: "Update status",
        es: "Estado de la actualización",
        de: "Update-Status",
        fr: "État de la mise à jour",
        ja: "更新状況"
    )

    static func requiredBy(_ parents: String) -> Phrase {
        Phrase(
            zh: "隨 \(parents) 升級",
            en: "Required by \(parents)",
            es: "Necesario para \(parents)",
            de: "Benötigt von \(parents)",
            fr: "Requis par \(parents)",
            ja: "\(parents) とともに更新"
        )
    }

    static let dockHint = Phrase(
        zh: "也可以點選 Dock 中的 SteinAskPass。",
        en: "You can also click SteinAskPass in the Dock.",
        es: "También puedes hacer clic en SteinAskPass en el Dock.",
        de: "Du kannst auch im Dock auf SteinAskPass klicken.",
        fr: "Vous pouvez aussi cliquer sur SteinAskPass dans le Dock.",
        ja: "Dock の SteinAskPass をクリックしても表示できます。"
    )

    static let showAuthorization = Phrase(
        zh: "重新顯示授權視窗",
        en: "Show Authorization Window",
        es: "Mostrar autorización",
        de: "Freigabefenster anzeigen",
        fr: "Afficher l’autorisation",
        ja: "認証画面を再表示"
    )

    static func waitingForExit(_ seconds: String) -> Phrase {
        Phrase(
            zh: "正在等待 App 與背景程序退出，最多 \(seconds) 秒。",
            en: "Waiting up to \(seconds) seconds for apps and background processes to exit.",
            es: "Esperando hasta \(seconds) segundos a que se cierren las apps y los procesos en segundo plano.",
            de: "Warte bis zu \(seconds) Sekunden, bis Apps und Hintergrundprozesse beendet sind.",
            fr: "Attente de la fermeture des apps et des processus en arrière-plan pendant \(seconds) secondes au maximum.",
            ja: "アプリとバックグラウンドプロセスの終了を最大 \(seconds) 秒待ちます。"
        )
    }

    static let beforeRetry = Phrase(
        zh: "請先處理上方的問題，再重試失敗項目。",
        en: "Resolve the issues above before retrying failed items.",
        es: "Resuelve los problemas anteriores antes de reintentar las actualizaciones fallidas.",
        de: "Behebe zuerst die obigen Probleme und versuche die fehlgeschlagenen Updates erneut.",
        fr: "Résolvez les problèmes ci-dessus avant de réessayer les mises à jour en échec.",
        ja: "上記の問題を解決してから、失敗した項目を再試行してください。"
    )

    static let retryManual = Phrase(
        zh: "重試會略過需要 sudo 的項目，請另行在終端機更新。",
        en: "Retry skips items requiring sudo. Update those separately in Terminal.",
        es: "Al reintentar se omiten los elementos que requieren sudo. Actualízalos por separado en Terminal.",
        de: "Beim erneuten Versuch werden Einträge mit sudo übersprungen. Aktualisiere sie separat im Terminal.",
        fr: "Les éléments qui nécessitent sudo seront ignorés lors du nouvel essai. Mettez-les à jour séparément dans Terminal.",
        ja: "再試行では sudo が必要な項目をスキップします。ターミナルで個別に更新してください。"
    )
}
