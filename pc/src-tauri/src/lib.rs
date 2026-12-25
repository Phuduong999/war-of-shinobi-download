//! War Of Shinobi PC shell 1.x: a window on the browser version (https://<host>/play/), like the iPhone app.
//! Nothing of the game ships in the installer and nothing is decrypted on disk: art comes from the server after sign-in
//! (server: docs/ASSET_PROTECTION.md). 0.x bundled the web root and is refused by the server (src/client-gate.ts).
mod updater;

use tauri::{webview::NewWindowResponse, Url, WebviewUrl, WebviewWindowBuilder};
use tauri_plugin_opener::OpenerExt;

/// Game host, fixed at build time (WOS_SERVER), prod by default.
pub const SERVER: &str = match option_env!("WOS_SERVER") {
    Some(s) => s,
    None => "warofshinobi.store",
};
/// 1.2.3 -> 1002003: what the server compares (0.x never sent a number this large)
fn build_no() -> u64 {
    env!("CARGO_PKG_VERSION").split('.').fold(0, |a, p| a * 1000 + p.parse::<u64>().unwrap_or(0))
}

pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .setup(|app| {
            updater::spawn_check(app.handle().clone());
            let url: Url = format!("https://{SERVER}/play/").parse()?;
            let ext = app.handle().clone();
            WebviewWindowBuilder::new(app, "main", WebviewUrl::External(url))
                .title("War Of Shinobi")
                .inner_size(1136.0, 640.0)
                .min_inner_size(960.0, 540.0)
                // keep the game running (heartbeat, boot) while the window is covered or minimised
                .background_throttling(tauri::utils::config::BackgroundThrottlingPolicy::Disabled)
                .initialization_script(format!("window.NR_PC_VERSION={:?};window.NR_PC_BUILD={};", env!("CARGO_PKG_VERSION"), build_no()))
                // the window only ever shows the game host; top-up / download pages open in the system browser
                .on_navigation(|u| u.host_str() == Some(SERVER) || u.scheme() == "about")
                .on_new_window(move |u, _| {
                    if u.scheme() == "https" { let _ = ext.opener().open_url(u.to_string(), None::<&str>); }
                    NewWindowResponse::Deny
                })
                .build()?;
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running War Of Shinobi");
}
