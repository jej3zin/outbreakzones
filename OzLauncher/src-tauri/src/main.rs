#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
mod process;
mod lifecycle;
use process::{GameMode, GameProcess, GameStatus};
use std::sync::{Arc, Mutex, MutexGuard, TryLockError};
use tauri::{Manager, State, WebviewWindow};

type GameState = Arc<Mutex<GameProcess>>;

// UI commands (including close) must never wait for a disk worker's lock.
fn try_game(state: &GameState) -> Result<MutexGuard<'_, GameProcess>, String> {
    state.try_lock().map_err(|error| match error {
        TryLockError::WouldBlock => "Operação em andamento. Aguarde a conclusão.".into(),
        TryLockError::Poisoned(_) => "Estado indisponível.".into(),
    })
}

fn require_main(window: &WebviewWindow) -> Result<(), String> {
    if window.label() != "main" { return Err("Janela não autorizada.".into()); }
    Ok(())
}

#[tauri::command]
fn game_status(window: WebviewWindow, state: State<'_, GameState>) -> Result<GameStatus, String> {
    require_main(&window)?;
    try_game(&state)?.status()
}

#[tauri::command]
fn select_game_mode(window: WebviewWindow, state: State<'_, GameState>, mode: GameMode) -> Result<GameStatus, String> {
    require_main(&window)?;
    let mut game = try_game(&state)?;
    let result = game.select_mode(mode);
    game.log_event(if result.is_ok() { "select_mode_ok" } else { "select_mode_failed" }, None, None);
    result
}

#[tauri::command]
async fn diagnose_installation(window: WebviewWindow, state: State<'_, GameState>, mode: GameMode) -> Result<Option<String>, String> {
    require_main(&window)?;
    let game_state = Arc::clone(state.inner());
    tauri::async_runtime::spawn_blocking(move || {
        let mut game = try_game(&game_state)?;
        game.log_event("diagnose_begin", None, None);
        let result = game.diagnose(mode);
        game.log_event(if result.is_ok() { "diagnose_ok" } else { "diagnose_failed" }, None, None);
        result
    }).await.map_err(|_| "Falha ao executar diagnóstico.".to_string())?
}

#[tauri::command]
async fn repair_shelter(window: WebviewWindow, state: State<'_, GameState>, pin: String, confirmed: bool) -> Result<String, String> {
    require_main(&window)?;
    let game_state = Arc::clone(state.inner());
    tauri::async_runtime::spawn_blocking(move || {
        let mut game = try_game(&game_state)?;
        game.log_event("repair_begin", None, None);
        let result = game.repair_shelter(&pin, confirmed);
        game.log_event(if result.is_ok() { "repair_ok" } else { "repair_failed" }, None, None);
        result
    }).await.map_err(|_| "Reparo interrompido. Confira o estado do slot.".to_string())?
}

#[tauri::command]
fn start_game(window: WebviewWindow, state: State<'_, GameState>) -> Result<GameStatus, String> {
    require_main(&window)?;
    try_game(&state)?.start()
}

#[tauri::command]
fn force_stop_game(window: WebviewWindow, state: State<'_, GameState>, confirmed: bool, run_id: String) -> Result<GameStatus, String> {
    require_main(&window)?;
    if !confirmed { return Err("Confirmação obrigatória.".into()); }
    try_game(&state)?.force_stop(&run_id)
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
            let mut game = GameProcess::new(root);
            game.log_event("launcher_ready", None, None);
            app.manage(Arc::new(Mutex::new(game)));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![game_status, select_game_mode, diagnose_installation, repair_shelter, start_game, force_stop_game])
        .on_window_event(|window, event| {
            if let tauri::WindowEvent::CloseRequested { api, .. } = event {
                let state = window.state::<GameState>();
                let allow = try_game(&state).ok().and_then(|mut game| game.is_active().ok()) == Some(false);
                if !allow { api.prevent_close(); }
            }
        })
        .run(tauri::generate_context!())
        .expect("Falha ao iniciar OzLauncher");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ui_does_not_wait_for_exclusive_disk_operation() {
        let state = Arc::new(Mutex::new(GameProcess::new(std::path::PathBuf::new())));
        let guard = try_game(&state).expect("first acquisition");
        assert!(matches!(try_game(&state), Err(message) if message.contains("andamento")));
        drop(guard);
        assert!(try_game(&state).is_ok());
    }
}
