//! Self-update of the PC shell (game content updates stay on the hotfix channel, see hotfix.rs).
//! tauri-plugin-updater reads latest.json from the public download repo (release tag pc-latest, updated by the
//! windows-build workflow on every pc-v* tag), checks the minisign signature with the public key in
//! tauri.conf.json, and runs the new NSIS installer (passive mode) which restarts the game.
use tauri::AppHandle;
use tauri_plugin_dialog::{DialogExt, MessageDialogButtons, MessageDialogKind};
use tauri_plugin_updater::UpdaterExt;

pub fn spawn_check(app: AppHandle) {
    if std::env::var("WOS_NO_UPDATE").is_ok() {
        return;
    }
    tauri::async_runtime::spawn(async move {
        tokio::time::sleep(std::time::Duration::from_secs(4)).await;
        let update = match app.updater() {
            Ok(u) => u.check().await,
            Err(e) => return eprintln!("[update] {e}"),
        };
        let update = match update {
            Ok(Some(u)) => u,
            Ok(None) => return eprintln!("[update] up to date ({})", env!("CARGO_PKG_VERSION")),
            Err(e) => return eprintln!("[update] check failed: {e}"),
        };
        eprintln!("[update] {} -> {}", update.current_version, update.version);
        let app2 = app.clone();
        app.dialog()
            .message(format!("Có bản PC mới v{} (đang dùng v{}).\nCập nhật ngay? Game sẽ tự khởi động lại sau khi cài.", update.version, update.current_version))
            .title("War Of Shinobi")
            .kind(MessageDialogKind::Info)
            .buttons(MessageDialogButtons::OkCancelCustom("Cập nhật ngay".into(), "Để sau".into()))
            .show(move |yes| {
                if !yes {
                    return;
                }
                tauri::async_runtime::spawn(async move {
                    let r = update
                        .download_and_install(
                            |_, _| {},
                            || eprintln!("[update] downloaded, installing"),
                        )
                        .await;
                    match r {
                        Ok(()) => app2.restart(),
                        Err(e) => {
                            eprintln!("[update] failed: {e}");
                            app2.dialog()
                                .message(format!("Không cập nhật được: {e}\nBạn vẫn có thể chơi tiếp, lần mở sau game sẽ thử lại."))
                                .title("War Of Shinobi")
                                .kind(MessageDialogKind::Warning)
                                .show(|_| {});
                        }
                    }
                });
            });
    });
}
