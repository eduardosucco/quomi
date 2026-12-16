#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod providers;
mod settings;
mod system;

use providers::{Account, PROVIDERS};
use serde_json::{json, Value};
use settings::Settings;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::time::Duration;
use tauri::menu::{Menu, MenuItem, PredefinedMenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, LogicalPosition, LogicalSize, Manager, RunEvent, WebviewUrl, WebviewWindow, WebviewWindowBuilder, WindowEvent, Wry};
use tauri_plugin_autostart::ManagerExt as _;
use tauri_plugin_opener::OpenerExt as _;

struct AppState {
    settings: Mutex<Settings>,
    path: PathBuf,
    scripts: PathBuf,
    placed: AtomicBool,
    anchor: Mutex<Option<[f64; 2]>>,
    size: Mutex<[f64; 2]>,
    menu: Menu<Wry>,
}

fn state(app: &AppHandle) -> tauri::State<'_, AppState> {
    app.state::<AppState>()
}

fn current_settings(app: &AppHandle) -> Settings {
    state(app).settings.lock().unwrap().clone()
}

fn update_settings(app: &AppHandle, change: impl FnOnce(&mut Settings) -> Result<(), String>) -> Result<(), String> {
    let state = state(app);
    let mut settings = state.settings.lock().unwrap();
    change(&mut settings)?;
    settings.save(&state.path);
    Ok(())
}

fn widget(app: &AppHandle) -> Option<WebviewWindow> {
    app.get_webview_window("widget")
}

fn open_settings(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("settings") {
        let _ = window.unminimize();
        let _ = window.show();
        let _ = window.set_focus();
        return;
    }
    let _ = WebviewWindowBuilder::new(app, "settings", WebviewUrl::App("settings.html".into()))
        .title("Quomi · Configurações")
        .inner_size(820.0, 780.0)
        .min_inner_size(420.0, 480.0)
        .center()
        .build()
        .map(|window| window.set_focus());
}

fn toggle_widget(app: &AppHandle) {
    if let Some(window) = widget(app) {
        let _ = if window.is_visible().unwrap_or(false) { window.hide() } else { window.show() };
    }
}

fn quit(app: &AppHandle) {
    let state = state(app);
    state.settings.lock().unwrap().save(&state.path);
    app.exit(0);
}

fn validate(provider: &str, name: &str) -> Result<(), String> {
    if providers::provider(provider).is_none() || !providers::valid_name(name) {
        return Err("Negado".into());
    }
    Ok(())
}

fn account(app: &AppHandle, provider: &str, name: &str) -> Result<Account, String> {
    validate(provider, name)?;
    providers::find_account(provider, name, &current_settings(app)).ok_or_else(|| "Conta não encontrada".into())
}

fn accounts_changed(app: &AppHandle) {
    let _ = app.emit("accounts-changed", ());
}

fn watch_login(app: AppHandle, provider: String, name: String) {
    std::thread::spawn(move || {
        for _ in 0..200 {
            std::thread::sleep(Duration::from_secs(3));
            let settings = current_settings(&app);
            if providers::find_account(&provider, &name, &settings).is_some_and(|account| account.connected) {
                accounts_changed(&app);
                return;
            }
        }
    });
}

fn list_providers(app: &AppHandle) -> Value {
    let settings = current_settings(app);
    if PROVIDERS.iter().any(|provider| !providers::ready(provider)) {
        system::fix_path();
    }
    Value::Array(
        PROVIDERS
            .iter()
            .map(|provider| {
                let ready = providers::ready(provider);
                let accounts: Vec<Value> = if ready {
                    providers::accounts(provider.id, &settings)
                        .iter()
                        .map(|account| {
                            let details = if account.connected { providers::details(account) } else { String::new() };
                            json!({ "name": account.name, "label": account.label, "connected": account.connected, "details": details })
                        })
                        .collect()
                } else {
                    Vec::new()
                };
                json!({
                    "id": provider.id, "label": provider.label, "command": provider.command, "install": provider.install,
                    "logo": provider.logo, "ready": ready, "warning": provider.warning, "multi": provider.multi, "accounts": accounts
                })
            })
            .collect(),
    )
}

fn clean_label(label: &str) -> Result<String, String> {
    let label = label.trim();
    if label.is_empty() || label.chars().count() > 30 || label.chars().any(char::is_control) {
        return Err("Negado".into());
    }
    Ok(label.into())
}

fn set_option(app: &AppHandle, key: &str, value: &str) -> Result<(), String> {
    if key == "startup" {
        let autostart = app.autolaunch();
        let result = if value == "true" { autostart.enable() } else { autostart.disable() };
        return result.map_err(|_| "Não foi possível mudar a inicialização".into());
    }
    update_settings(app, |settings| settings.apply(key, value))?;
    if key == "topmost" {
        if let Some(window) = widget(app) {
            let _ = window.set_always_on_top(value == "true");
        }
    }
    let _ = app.emit("settings-changed", ());
    Ok(())
}

fn api_blocking(app: &AppHandle, action: &str, provider: &str, name: &str, label: &str) -> Result<Value, String> {
    let ok = Ok(json!("ok"));
    match action {
        "list" => Ok(list_providers(app)),
        "login" => {
            validate(provider, name)?;
            if provider == "gemini" {
                update_settings(app, |settings| {
                    settings.gemini_account.get_or_insert_with(|| name.to_string());
                    Ok(())
                })?;
            }
            providers::login(provider, name, &state(app).scripts)?;
            accounts_changed(app);
            watch_login(app.clone(), provider.into(), if provider == "gemini" { current_settings(app).gemini_account.unwrap_or_default() } else { name.into() });
            ok
        }
        "logout" => {
            providers::logout(&account(app, provider, name)?)?;
            accounts_changed(app);
            ok
        }
        "delete" => {
            let account = account(app, provider, name)?;
            providers::remove_dir(&account)?;
            update_settings(app, |settings| {
                settings.labels.remove(&format!("{provider}/{name}"));
                if provider == "gemini" {
                    settings.gemini_account = None;
                }
                Ok(())
            })?;
            accounts_changed(app);
            ok
        }
        "rename" => {
            validate(provider, name)?;
            let label = clean_label(label)?;
            update_settings(app, |settings| {
                settings.labels.insert(format!("{provider}/{name}"), label);
                Ok(())
            })?;
            accounts_changed(app);
            ok
        }
        "settings" => {
            let settings = current_settings(app);
            Ok(json!({
                "theme": settings.theme, "transparency": settings.transparency, "scale": settings.scale,
                "interval": settings.interval, "topmost": settings.topmost,
                "startup": app.autolaunch().is_enabled().unwrap_or(false)
            }))
        }
        "set" => set_option(app, name, label).and(ok),
        "refresh" => {
            let _ = app.emit("refresh", ());
            ok
        }
        "open" => {
            if !PROVIDERS.iter().any(|provider| provider.install == label) {
                return Err("Negado".into());
            }
            app.opener().open_url(label, None::<&str>).map_err(|e| e.to_string())?;
            ok
        }
        "quit" => {
            quit(app);
            ok
        }
        _ => Err("Ação desconhecida".into()),
    }
}

#[tauri::command]
async fn api(app: AppHandle, action: String, provider: String, name: String, label: String) -> Result<Value, String> {
    tauri::async_runtime::spawn_blocking(move || api_blocking(&app, &action, &provider, &name, &label))
        .await
        .map_err(|e| e.to_string())?
}

#[tauri::command]
async fn widget_data(app: AppHandle) -> Result<Value, String> {
    tauri::async_runtime::spawn_blocking(move || {
        let settings = current_settings(&app);
        let accounts: Vec<Value> = PROVIDERS
            .iter()
            .filter(|provider| providers::ready(provider))
            .flat_map(|provider| {
                providers::accounts(provider.id, &settings)
                    .into_iter()
                    .filter(|account| account.connected)
                    .map(move |account| {
                        json!({
                            "provider": account.provider, "name": account.name,
                            "title": format!("{} · {}", provider.label, account.label), "logo": provider.logo
                        })
                    })
            })
            .collect();
        json!({
            "settings": { "theme": settings.theme, "transparency": settings.transparency, "scale": settings.scale, "interval": settings.interval },
            "accounts": accounts
        })
    })
    .await
    .map_err(|e| e.to_string())
}

#[tauri::command]
async fn fetch_usage(app: AppHandle, provider: String, name: String) -> Result<Vec<providers::Limit>, String> {
    tauri::async_runtime::spawn_blocking(move || providers::usage(&account(&app, &provider, &name)?))
        .await
        .map_err(|e| e.to_string())?
}

#[tauri::command]
fn set_scale(app: AppHandle, value: f64) -> Result<f64, String> {
    let scale = settings::clamp_scale(value);
    update_settings(&app, |settings| {
        settings.scale = scale;
        Ok(())
    })?;
    Ok(scale)
}

fn default_anchor(window: &WebviewWindow) -> [f64; 2] {
    let monitor = window.primary_monitor().ok().flatten().or_else(|| window.current_monitor().ok().flatten());
    let Some(monitor) = monitor else { return [400.0, 300.0] };
    let factor = monitor.scale_factor();
    let area = monitor.work_area();
    let origin = area.position.to_logical::<f64>(factor);
    let size = area.size.to_logical::<f64>(factor);
    [origin.x + size.width - 12.0, origin.y + size.height - 12.0]
}

fn on_screen(window: &WebviewWindow, anchor: [f64; 2]) -> bool {
    window.available_monitors().unwrap_or_default().iter().any(|monitor| {
        let factor = monitor.scale_factor();
        let origin = monitor.position().to_logical::<f64>(factor);
        let size = monitor.size().to_logical::<f64>(factor);
        (origin.x + 40.0..=origin.x + size.width).contains(&anchor[0]) && (origin.y + 40.0..=origin.y + size.height).contains(&anchor[1])
    })
}

#[tauri::command]
fn fit_widget(app: AppHandle, width: f64, height: f64) -> Result<(), String> {
    let window = widget(&app).ok_or("Sem widget")?;
    let state = state(&app);
    *state.size.lock().unwrap() = [width, height];
    let anchor = *state.anchor.lock().unwrap().get_or_insert_with(|| {
        current_settings(&app).position.filter(|anchor| on_screen(&window, *anchor)).unwrap_or_else(|| default_anchor(&window))
    });
    let position = LogicalPosition::new(anchor[0] - width, anchor[1] - height);
    window.set_size(LogicalSize::new(width, height)).map_err(|e| e.to_string())?;
    let _ = window.set_position(position);
    if !state.placed.swap(true, Ordering::SeqCst) {
        let _ = window.show();
        let _ = window.set_position(position);
        let _ = window.set_always_on_top(current_settings(&app).topmost);
    }
    Ok(())
}

#[tauri::command]
fn show_menu(app: AppHandle) {
    if let Some(window) = widget(&app) {
        let _ = window.popup_menu(&state(&app).menu);
    }
}

#[tauri::command]
fn hide_widget(app: AppHandle) {
    if let Some(window) = widget(&app) {
        let _ = window.hide();
    }
}

fn build_menu(app: &AppHandle) -> tauri::Result<Menu<Wry>> {
    Menu::with_items(
        app,
        &[
            &MenuItem::with_id(app, "toggle", "Mostrar/ocultar", true, None::<&str>)?,
            &MenuItem::with_id(app, "refresh", "Atualizar agora", true, None::<&str>)?,
            &MenuItem::with_id(app, "settings", "Configurações", true, None::<&str>)?,
            &PredefinedMenuItem::separator(app)?,
            &MenuItem::with_id(app, "quit", "Sair", true, None::<&str>)?,
        ],
    )
}

fn setup(app: &mut tauri::App) -> Result<(), Box<dyn std::error::Error>> {
    #[cfg(target_os = "macos")]
    app.set_activation_policy(tauri::ActivationPolicy::Accessory);
    let handle = app.handle().clone();
    let config = handle.path().app_config_dir()?;
    let path = config.join("settings.json");
    let settings = Settings::load(&path);
    let topmost = settings.topmost;
    let menu = build_menu(&handle)?;
    app.manage(AppState {
        settings: Mutex::new(settings),
        path,
        scripts: handle.path().app_cache_dir()?,
        placed: AtomicBool::new(false),
        anchor: Mutex::new(None),
        size: Mutex::new([0.0, 0.0]),
        menu: menu.clone(),
    });
    TrayIconBuilder::with_id("quomi")
        .icon(handle.default_window_icon().cloned().ok_or("sem ícone")?)
        .tooltip("Quomi")
        .menu(&menu)
        .show_menu_on_left_click(false)
        .on_tray_icon_event(|tray, event| {
            if let TrayIconEvent::Click { button: MouseButton::Left, button_state: MouseButtonState::Up, .. } = event {
                toggle_widget(tray.app_handle());
            }
        })
        .build(app)?;
    if let Some(window) = widget(&handle) {
        let _ = window.set_always_on_top(topmost);
        #[cfg(not(target_os = "linux"))]
        let _ = window.set_resizable(false);
        let moved = handle.clone();
        window.on_window_event(move |event| {
            if let WindowEvent::Moved(position) = event {
                let Some(window) = widget(&moved) else { return };
                if !state(&moved).placed.load(Ordering::SeqCst) {
                    return;
                }
                let factor = window.scale_factor().unwrap_or(1.0);
                let logical = position.to_logical::<f64>(factor);
                let state = state(&moved);
                let size = *state.size.lock().unwrap();
                let anchor = [logical.x + size[0], logical.y + size[1]];
                *state.anchor.lock().unwrap() = Some(anchor);
                state.settings.lock().unwrap().position = Some(anchor);
            }
        });
    }
    #[cfg(debug_assertions)]
    if std::env::args().any(|arg| arg == "--self-test") {
        let test = handle.clone();
        std::thread::spawn(move || self_test(&test));
        return Ok(());
    }
    let first = handle.clone();
    std::thread::spawn(move || {
        let settings = current_settings(&first);
        let empty = PROVIDERS
            .iter()
            .filter(|provider| providers::ready(provider))
            .all(|provider| providers::accounts(provider.id, &settings).iter().all(|account| !account.connected));
        if empty {
            let app = first.clone();
            let _ = first.run_on_main_thread(move || open_settings(&app));
        }
    });
    Ok(())
}

#[cfg(debug_assertions)]
fn self_test(app: &AppHandle) {
    let call = |action: &str, provider: &str, name: &str, label: &str| {
        let result = api_blocking(app, action, provider, name, label);
        println!("SELFTEST {action} {provider} {name} {label} => {}", match &result { Ok(v) => v.to_string(), Err(e) => format!("ERRO {e}") });
    };
    call("list", "", "", "");
    call("settings", "", "", "");
    call("set", "", "theme", "Nord");
    call("set", "", "transparency", "50");
    call("set", "", "transparency", "33");
    call("set", "", "interval", "2");
    call("set", "", "scale", "9");
    call("set", "", "bogus", "1");
    call("rename", "codex", "", "trabalho");
    call("rename", "codex", "", &"x".repeat(31));
    call("rename", "codex", "../x", "y");
    call("open", "", "", "https://evil.example");
    call("settings", "", "", "");
    for provider in PROVIDERS.iter().filter(|p| providers::ready(p)) {
        for account in providers::accounts(provider.id, &current_settings(app)).into_iter().filter(|a| a.connected) {
            println!("SELFTEST usage {} {} => {}", account.provider, account.label, match providers::usage(&account) {
                Ok(limits) => serde_json::to_string(&limits).unwrap_or_default(),
                Err(e) => format!("ERRO {e}"),
            });
        }
    }
    call("rename", "codex", "", "principal");
    app.exit(0);
}

fn main() {
    system::fix_path();
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _, _| open_settings(app)))
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_autostart::init(tauri_plugin_autostart::MacosLauncher::LaunchAgent, None))
        .on_menu_event(|app, event| match event.id().as_ref() {
            "toggle" => toggle_widget(app),
            "refresh" => {
                let _ = app.emit("refresh", ());
            }
            "settings" => open_settings(app),
            "quit" => quit(app),
            _ => {}
        })
        .setup(setup)
        .invoke_handler(tauri::generate_handler![api, widget_data, fetch_usage, set_scale, fit_widget, show_menu, hide_widget])
        .build(tauri::generate_context!())
        .expect("Quomi não iniciou")
        .run(|app, event| match event {
            RunEvent::ExitRequested { api, code: None, .. } => api.prevent_exit(),
            RunEvent::Exit => {
                let state = state(app);
                state.settings.lock().unwrap().save(&state.path);
            }
            _ => {}
        });
}
