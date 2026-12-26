#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
mod process;
mod lifecycle;
use process::{GameMode, GameProcess, GameStatus};
use std::sync::Mutex;
use tauri::{Manager, State, WebviewWindow};

type GameState = Mutex<GameProcess>;

fn require_main(window: &WebviewWindow) -> Result<(), String> {
    if window.label() != "main" { return Err("Janela não autorizada.".into()); }
    Ok(())
}

#[tauri::command]
fn game_status(window: WebviewWindow, state: State<'_, GameState>) -> Result<GameStatus, String> {
    require_main(&window)?;
    state.lock().map_err(|_| "Estado indisponível.".to_string())?.status()
}

#[tauri::command]
fn select_game_mode(window: WebviewWindow, state: State<'_, GameState>, mode: GameMode) -> Result<GameStatus, String> {
    require_main(&window)?;
    state.lock().map_err(|_| "Estado indisponível.".to_string())?.select_mode(mode)
}

#[tauri::command]
async fn diagnose_installation(window: WebviewWindow, mode: GameMode) -> Result<Option<String>, String> {
    require_main(&window)?;
    tauri::async_runtime::spawn_blocking(move || {
        let state = window.state::<GameState>();
        let game = state.lock().map_err(|_| "Estado indisponível.".to_string())?;
        game.diagnose(mode)
    }).await.map_err(|_| "Falha ao executar diagnóstico.".to_string())?
}

#[tauri::command]
async fn repair_shelter(window: WebviewWindow, pin: String, confirmed: bool) -> Result<String, String> {
    require_main(&window)?;
    tauri::async_runtime::spawn_blocking(move || {
        let state = window.state::<GameState>();
        let game = state.lock().map_err(|_| "Estado indisponível.".to_string())?;
        game.repair_shelter(&pin, confirmed)
    }).await.map_err(|_| "Reparo interrompido. Confira o estado do slot.".to_string())?
}

#[tauri::command]
fn start_game(window: WebviewWindow, state: State<'_, GameState>) -> Result<GameStatus, String> {
    require_main(&window)?;
    state.lock().map_err(|_| "Estado indisponível.".to_string())?.start()
}

#[tauri::command]
fn force_stop_game(window: WebviewWindow, state: State<'_, GameState>, confirmed: bool, run_id: String) -> Result<GameStatus, String> {
    require_main(&window)?;
    if !confirmed { return Err("Confirmação obrigatória.".into()); }
    state.lock().map_err(|_| "Estado indisponível.".to_string())?.force_stop(&run_id)
}

fn main() {
    tauri::Builder::default()
        .setup(|app| {
            #[cfg(target_os = "linux")]
            if let (Some(window), Some(icon)) = (app.get_webview_window("main"), app.default_window_icon()) {
                if let Err(err) = window.set_icon(icon.clone()) {
                    eprintln!("Não foi possível definir o ícone da janela: {err}");
                }
            }
            let root = app.path().app_data_dir()?;
            let guard = lifecycle::InstanceGuard::acquire(&root)?;
            app.manage(guard);
            app.manage(Mutex::new(GameProcess::new(root)));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![game_status, select_game_mode, diagnose_installation, repair_shelter, start_game, force_stop_game])
        .on_window_event(|window, event| {
            if let tauri::WindowEvent::CloseRequested { api, .. } = event {
                let state = window.state::<GameState>();
                let allow = state.lock().ok().and_then(|mut game| game.is_active().ok()) == Some(false);
                if !allow { api.prevent_close(); }
            }
        })
        .run(tauri::generate_context!())
        .expect("Falha ao iniciar OzLauncher");
}
