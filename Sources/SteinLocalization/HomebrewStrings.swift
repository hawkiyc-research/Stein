package extension Phrase {
    static let outputLimit = Phrase(
        zh: "Homebrew 輸出超過上限",
        en: "Homebrew output limit exceeded",
        es: "La salida de Homebrew supera el límite",
        de: "Die Homebrew-Ausgabe überschreitet das Limit",
        fr: "La sortie de Homebrew dépasse la limite",
        ja: "Homebrew の出力が上限を超えました"
    )

    static let metadataFallback = Phrase(
        zh: "部分來源無法刷新，以下使用已取得的版本資訊。",
        en: "Some sources could not refresh. Using available metadata.",
        es: "No se pudieron actualizar algunas fuentes. Se usarán los metadatos disponibles.",
        de: "Einige Quellen konnten nicht aktualisiert werden. Die verfügbaren Metadaten werden verwendet.",
        fr: "Certaines sources n’ont pas pu être actualisées. Les métadonnées disponibles seront utilisées.",
        ja: "一部のソースを更新できませんでした。利用可能なメタデータを使用します。"
    )

    static let unmatchedPackage = Phrase(
        zh: "無法核對套件",
        en: "Unmatched package",
        es: "Paquete sin coincidencia",
        de: "Kein passendes Paket",
        fr: "Aucun paquet correspondant",
        ja: "一致するパッケージがありません"
    )

    static let duplicateEntry = Phrase(
        zh: "來源回傳重複項目，已停止檢查。",
        en: "Duplicate entry in Homebrew response.",
        es: "La respuesta de Homebrew contiene una entrada duplicada.",
        de: "Doppelter Eintrag in der Homebrew-Antwort.",
        fr: "La réponse de Homebrew contient un doublon.",
        ja: "Homebrew の応答に重複する項目があります。"
    )

    static let pinnedSuffix = Phrase(
        zh: " 已鎖定版本",
        en: " is pinned",
        es: " · Versión fijada",
        de: " · Version fixiert",
        fr: " · Version figée",
        ja: " · バージョン固定"
    )

    static let unknownVersion = Phrase(
        zh: " 無法判斷版本",
        en: " · Unknown version",
        es: " · Versión desconocida",
        de: " · Unbekannte Version",
        fr: " · Version inconnue",
        ja: " · バージョン不明"
    )

    static let requiredInstallations = Phrase(
        zh: "無法確認必要安裝範圍。",
        en: "Cannot verify the required installations.",
        es: "No se pudieron verificar las instalaciones necesarias.",
        de: "Die erforderlichen Installationen lassen sich nicht überprüfen.",
        fr: "Impossible de vérifier les installations requises.",
        ja: "必要なインストール状況を確認できません。"
    )

    static let missingUpgradeReceipt = Phrase(
        zh: "找不到升級後的安裝紀錄",
        en: "Missing receipt after upgrade",
        es: "Falta el registro de instalación tras la actualización",
        de: "Installationsbeleg fehlt nach dem Update",
        fr: "Justificatif d’installation introuvable après la mise à jour",
        ja: "アップデート後にインストール記録が見つかりません"
    )

    static let versionMismatch = Phrase(
        zh: "升級後版本不符",
        en: "Version mismatch after upgrade",
        es: "La versión no coincide tras la actualización",
        de: "Abweichende Version nach dem Update",
        fr: "Version incorrecte après la mise à jour",
        ja: "アップデート後のバージョンが一致しません"
    )

    static let invalidAppPath = Phrase(
        zh: "無法確認 App 路徑",
        en: "Cannot verify app path",
        es: "No se pudo verificar la ruta de la app",
        de: "App-Pfad konnte nicht überprüft werden",
        fr: "Impossible de vérifier le chemin de l’app",
        ja: "アプリのパスを確認できません"
    )

    static let upgradePending = Phrase(
        zh: "仍有更新，無法確認成功。",
        en: "Update still pending after upgrade.",
        es: "La actualización sigue pendiente tras el intento.",
        de: "Das Update steht nach dem Versuch weiterhin aus.",
        fr: "La mise à jour reste en attente après la tentative.",
        ja: "アップデート実行後も更新が保留中です。"
    )

    static let unsafePlan = Phrase(
        zh: "升級預覽不完整或版本已改變，請重新檢查。",
        en: "Incomplete or changed upgrade plan. Check again.",
        es: "El plan de actualización está incompleto o ha cambiado. Vuelve a comprobarlo.",
        de: "Der Update-Plan ist unvollständig oder hat sich geändert. Prüfe ihn erneut.",
        fr: "Le plan de mise à jour est incomplet ou a changé. Relancez la recherche.",
        ja: "アップデート計画が不完全か、変更されています。再確認してください。"
    )

    static let multipleCopies = Phrase(
        zh: "偵測到同一 App 的多份安裝，已停止更新。請先確認下列位置。",
        en: "Multiple copies found. Update stopped. Check these locations first.",
        es: "Se han encontrado varias copias. Se ha detenido la actualización. Comprueba primero estas ubicaciones.",
        de: "Mehrere Kopien gefunden. Das Update wurde gestoppt. Prüfe zuerst diese Speicherorte.",
        fr: "Plusieurs copies détectées. Mise à jour interrompue. Vérifiez d’abord ces emplacements.",
        ja: "複数のコピーが見つかったため、アップデートを中止しました。先に以下の場所を確認してください。"
    )

    static let homebrewMissing = Phrase(
        zh: "找不到 Homebrew。請確認已安裝 Homebrew。",
        en: "Homebrew was not found in a standard installation prefix.",
        es: "No se encontró Homebrew en las ubicaciones habituales.",
        de: "Homebrew wurde an keinem Standardspeicherort gefunden.",
        fr: "Homebrew est introuvable dans les emplacements habituels.",
        ja: "標準のインストール先に Homebrew が見つかりません。"
    )

    static let cannotReadCellar = Phrase(
        zh: "無法讀取 Homebrew 套件目錄",
        en: "Cannot read the Homebrew Cellar",
        es: "No se pudo leer el directorio Cellar de Homebrew",
        de: "Homebrew-Ordner „Cellar“ kann nicht gelesen werden",
        fr: "Impossible de lire le dossier Cellar de Homebrew",
        ja: "Homebrew の Cellar を読み込めません"
    )

    static let scanChanged = Phrase(
        zh: "安裝清單正在變動，請重試。",
        en: "Installations changed during the scan. Please retry.",
        es: "Las instalaciones cambiaron durante el análisis. Vuelve a intentarlo.",
        de: "Installationen haben sich während der Prüfung geändert. Versuche es erneut.",
        fr: "Les installations ont changé pendant l’analyse. Réessayez.",
        ja: "スキャン中にインストール状況が変わりました。もう一度お試しください。"
    )

    static let missingReceipt = Phrase(
        zh: "無法確認安裝紀錄",
        en: "Missing receipt",
        es: "Falta el registro de instalación",
        de: "Installationsbeleg fehlt",
        fr: "Justificatif d’installation introuvable",
        ja: "インストール記録が見つかりません"
    )

    static let manualAuthorization = Phrase(
        zh: "此項更新需要 sudo 權限。請自行在「終端機」執行下方指令，依 Homebrew 提示授權。",
        en: "This update requires sudo. Run the command in Terminal and authorize Homebrew when prompted.",
        es: "Esta actualización requiere sudo. Ejecuta el comando en Terminal y autoriza Homebrew cuando se te solicite.",
        de: "Dieses Update erfordert sudo. Führe den Befehl im Terminal aus und autorisiere Homebrew, wenn du dazu aufgefordert wirst.",
        fr: "Cette mise à jour nécessite sudo. Exécutez la commande dans Terminal et autorisez Homebrew à l’invite.",
        ja: "このアップデートには sudo が必要です。ターミナルでコマンドを実行し、指示に従って Homebrew を認証してください。"
    )

    static let unknownCaskRules = Phrase(
        zh: "無法確認套件的安裝規則，請重新檢查。",
        en: "Cannot verify the cask installation rules. Check again.",
        es: "No se pudieron verificar las reglas de instalación del cask. Vuelve a comprobarlo.",
        de: "Die Installationsregeln des Casks konnten nicht geprüft werden. Prüfe erneut.",
        fr: "Impossible de vérifier les règles d’installation du cask. Relancez la recherche.",
        ja: "Cask のインストール規則を確認できません。再確認してください。"
    )

    static let recheckAuthorization = Phrase(
        zh: " 的授權需求尚未確認，更新前會再檢查。",
        en: " · Authorization requirements will be checked again before updating.",
        es: " · Los requisitos de autorización se volverán a comprobar antes de actualizar.",
        de: " · Vor dem Update werden die erforderlichen Berechtigungen erneut geprüft.",
        fr: " · Les autorisations requises seront revérifiées avant la mise à jour.",
        ja: " · アップデート前に必要な権限を再確認します。"
    )

    static let unexpectedTap = Phrase(
        zh: "Stein 的 Tap 與預期不符",
        en: "Unexpected Stein tap",
        es: "Tap de Stein inesperado",
        de: "Unerwarteter Stein-Tap",
        fr: "Tap de Stein inattendu",
        ja: "Stein の Tap が想定と異なります"
    )

    static let invalidTap = Phrase(
        zh: "Tap 無效 · ",
        en: "Invalid tap · ",
        es: "Tap no válido · ",
        de: "Ungültiger Tap · ",
        fr: "Tap non valide · ",
        ja: "無効な Tap · "
    )

    static let missingVersion = Phrase(
        zh: "缺少版本 · ",
        en: "Missing version · ",
        es: "Falta la versión · ",
        de: "Version fehlt · ",
        fr: "Version manquante · ",
        ja: "バージョン不明 · "
    )
}
