Locales = Locales or {}

Locales.ja = {
    blip = {
        open = '営業中',
        closed = '準備中'
    },
    notify = {
        not_registered = 'このジョブは店舗として登録されていません。',
        not_on_duty = '出勤中のみ操作できます。',
        shop_opened = '%sを営業中に変更しました。',
        shop_closed = '%sを準備中に変更しました。',
        already_open = 'すでに営業中です。',
        already_closed = 'すでに準備中です。',
        settings_saved = '設定を保存しました。',
        settings_save_failed = '設定の保存に失敗しました。',
        settings_too_long = '入力内容が長すぎます。',
        menu_denied = 'ショップ管理メニューを開けません。出勤状態と所属ジョブを確認してください。',
        no_permission = 'このコマンドを使用する権限がありません。',
        location_saved = 'ショップメニューの設置地点を保存しました。',
        location_save_failed = '設置地点の保存に失敗しました。'
    },
    ui = {
        title = 'ショップ管理',
        subtitle = '店舗の営業状態とBirdy投稿を管理します',
        section_status = '開閉店',
        status = '営業状態',
        status_description = 'トグルを切り替えて営業状態を変更します。',
        open = '営業中',
        closed = '準備中',
        section_birdy = 'Birdy連携',
        birdy_username = 'BirdyアカウントID',
        birdy_hint = '先頭の@は入力してもしなくても構いません。',
        section_messages = '投稿内容の編集',
        open_message = '営業開始時の投稿内容',
        close_message = '営業終了時の投稿内容',
        message_hint = '改行を含めて自由に編集できます。',
        save = '設定を保存',
        saving = '保存中...',
        saved = '保存しました',
        close = '閉じる',
        press_e = '[E] ショップ管理を開く',
        on = 'ON',
        off = 'OFF'
    }
}
