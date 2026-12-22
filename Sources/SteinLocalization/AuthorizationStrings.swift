package extension Phrase {
    static let authTitle = Phrase(
        zh: "授權 Homebrew 更新",
        en: "Authorize Homebrew update",
        es: "Autorizar actualización de Homebrew",
        de: "Homebrew-Update autorisieren",
        fr: "Autoriser la mise à jour via Homebrew",
        ja: "Homebrew のアップデートを認証",
        ko: "Homebrew 업데이트 승인"
    )

    static let authorizationWarning = Phrase(
        zh: "使用者取消授權時，Homebrew 可能已經開始移除舊版或安裝相依套件。",
        en: "If you cancel authorization, Homebrew may already have started removing the previous version or installing dependencies.",
        es: "Al cancelar, Homebrew podría haber empezado a eliminar la versión anterior o a instalar dependencias.",
        de: "Beim Abbrechen hat Homebrew eventuell bereits begonnen, die vorige Version zu entfernen oder Abhängigkeiten zu installieren.",
        fr: "Si vous annulez, Homebrew peut déjà avoir commencé à supprimer la version précédente ou à installer des dépendances.",
        ja: "認証をキャンセルした時点で、Homebrew が旧バージョンの削除や依存パッケージのインストールを開始している場合があります。",
        ko: "승인을 취소해도 Homebrew가 이미 이전 버전 삭제나 종속 패키지 설치를 시작했을 수 있습니다."
    )

    static let passwordInfo = Phrase(
        zh: "請輸入目前 Mac 使用者的密碼，直接交給 sudo。取消後 24 小時再提醒。",
        en: "Enter your Mac account password for sudo. If you cancel, Stein will remind you in 24 hours.",
        es: "Introduce la contraseña de tu Mac para sudo. Si cancelas, Stein te lo recordará en 24 horas.",
        de: "Gib dein Mac-Passwort für sudo ein. Wenn du abbrichst, erinnert dich Stein in 24 Stunden.",
        fr: "Saisissez le mot de passe de votre Mac pour sudo. En cas d’annulation, Stein vous le rappellera dans 24 heures.",
        ja: "sudo に渡す Mac のログインパスワードを入力してください。キャンセルすると 24 時間後に再度通知します。",
        ko: "sudo에 전달할 Mac 로그인 암호를 입력하세요. 취소하면 24시간 후에 다시 알려 드립니다."
    )

    static let password = Phrase(
        zh: "Mac 登入密碼",
        en: "Mac password",
        es: "Contraseña del Mac",
        de: "Mac-Passwort",
        fr: "Mot de passe du Mac",
        ja: "Mac のログインパスワード",
        ko: "Mac 로그인 암호"
    )

    static let reveal = Phrase(
        zh: "按住顯示",
        en: "Hold to show",
        es: "Mantén para ver",
        de: "Zum Anzeigen halten",
        fr: "Maintenir pour voir",
        ja: "長押しで表示",
        ko: "길게 눌러 보기"
    )

    static let confirm = Phrase(
        zh: "確認",
        en: "Confirm",
        es: "Confirmar",
        de: "Bestätigen",
        fr: "Confirmer",
        ja: "確認",
        ko: "확인"
    )

    static let quitAskPass = Phrase(
        zh: "取消授權並結束 SteinAskPass",
        en: "Cancel and Quit SteinAskPass",
        es: "Cancelar y salir de SteinAskPass",
        de: "Abbrechen und SteinAskPass beenden",
        fr: "Annuler et quitter SteinAskPass",
        ja: "認証をキャンセルして SteinAskPass を終了",
        ko: "승인 취소 및 SteinAskPass 종료"
    )
}
