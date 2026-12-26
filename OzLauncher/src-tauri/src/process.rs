mod repair;
use serde::{Deserialize, Serialize};
use crate::lifecycle;
use sha2::{Digest, Sha256};
use std::io::Read;
use std::{
    fs, io, path::{Path, PathBuf}, process::{Child, Command, Stdio},
};

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Phase { Missing, Available, Running, Stopping, Exited, RecoveryRequired }

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum GameMode { Foundation, World, Outbreak, Survival, Shelter }
impl GameMode {
    fn slot(self) -> &'static str {
        match self { Self::Foundation => "foundation", Self::World => "world-dev", Self::Outbreak => "outbreak-dev", Self::Survival => "survival-dev", Self::Shelter => "shelter-dev" }
    }
}

#[derive(Clone, Debug, Serialize)]
pub struct GameStatus {
    pub phase: Phase,
    pub mode: GameMode,
    pub exit_code: Option<i32>,
    pub pid: Option<u32>,
    pub run_id: Option<String>,
    pub installation_error: Option<String>,
    pub repair_pending: bool,
    pub repair_source: String,
    pub install_path: String,
    pub diagnostics_path: String,
    pub recovery_marker: String,
    pub diagnostics_warning: Option<String>,
}

pub struct GameProcess {
    data_root: PathBuf,
    mode: GameMode,
    child: Option<Child>,
    generation: u64,
    stopping: bool,
    exited: bool,
    exit_code: Option<i32>,
    diagnostics_warning: Option<String>,
}

impl GameProcess {
    pub fn new(data_root: PathBuf) -> Self {
        Self { data_root, mode: GameMode::Foundation, child: None, generation: 0, stopping: false, exited: false, exit_code: None, diagnostics_warning: None }
    }

    fn install_dir(&self) -> PathBuf { self.data_root.join("versions").join(self.mode.slot()) }

    fn executable(&self) -> PathBuf {
        self.install_dir().join(if cfg!(windows) { "OzGame.exe" } else { "OzGame" })
    }

    fn validated_file(&self, path: &Path, root: &Path) -> Result<PathBuf, String> {
        for component in [self.data_root.join("versions"), self.install_dir(), path.to_path_buf()] {
            let metadata = fs::symlink_metadata(&component).map_err(|_| format!("Arquivo ou diretório ausente: {}", path.file_name().unwrap_or_default().to_string_lossy()))?;
            if metadata.file_type().is_symlink() {
                return Err("Links simbólicos não são permitidos na instalação.".into());
            }
        }
        let resolved = path.canonicalize().map_err(|_| "Arquivo indisponível.".to_string())?;
        let expected = root.join("versions").join(self.mode.slot()).join(path.file_name().ok_or("Nome inválido.")?);
        if resolved != expected || !resolved.is_file() {
            return Err("Instalação fora do caminho permitido.".into());
        }
        if fs::metadata(&resolved).map_err(|_| "Arquivo indisponível.")?.len() == 0 {
            return Err("Arquivo de instalação vazio.".into());
        }
        Ok(resolved)
    }

    // Dev trust boundary: exported binary and companion pack must both exist.
    // No signature verification; same-user file replacement is out of scope.
    fn validated_executable(&self) -> Result<PathBuf, String> {
        let root = self.data_root.canonicalize().map_err(|_| "Diretório de dados indisponível.".to_string())?;
        let executable = self.validated_file(&self.executable(), &root)?;
        self.validated_file(&self.install_dir().join("OzGame.pck"), &root)?;
        if self.mode != GameMode::Foundation {
            for name in ["SHA256SUMS.txt", "DEV-REVISION.txt", "LEIA-ME.txt"] {
                self.validated_file(&self.install_dir().join(name), &root)?;
            }
            if self.mode == GameMode::Shelter {
                self.validated_file(&self.install_dir().join("DEV-MODE.txt"), &root)?;
            }
        }
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let permissions = fs::metadata(&executable).map_err(|_| "Executável indisponível.")?.permissions();
            if permissions.mode() & 0o111 == 0 {
                return Err("OzGame não possui permissão de execução.".into());
            }
        }
        Ok(executable)
    }

    // Hashes are checked on launch or explicit diagnosis, not on the 750 ms status poll. The
    // manifest is local DEV evidence, not an authenticated signature.
    fn digest_file(path: &Path) -> Result<String, String> {
        let mut file = fs::File::open(path).map_err(|_| "Arquivo indisponível para verificar hash.".to_string())?;
        let mut hash = Sha256::new();
        let mut buffer = [0u8; 65536];
        loop {
            let n = file.read(&mut buffer).map_err(|_| "Falha ao ler arquivo para hash.".to_string())?;
            if n == 0 { break; }
            hash.update(&buffer[..n]);
        }
        Ok(hash.finalize().iter().map(|b| format!("{b:02x}")).collect::<Vec<_>>().join(""))
    }

    fn read_small(path: &Path, limit: u64) -> Result<String, String> {
        let mut text = String::new();
        fs::File::open(path).map_err(|_| "Manifesto indisponível.".to_string())?
            .take(limit + 1).read_to_string(&mut text)
            .map_err(|_| "Manifesto ilegível.".to_string())?;
        if text.len() as u64 > limit { return Err("Manifesto excede limite.".into()); }
        Ok(text)
    }

    fn verify_preview_integrity(&self) -> Result<String, String> {
        let root = self.data_root.canonicalize().map_err(|_| "Diretório de dados indisponível.".to_string())?;
        let exe = if cfg!(windows) { "OzGame.exe" } else { "OzGame" };
        let mut expected = vec![exe, "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt"];
        if self.mode == GameMode::Shelter {
            expected.push("DEV-MODE.txt");
            // The dedicated DEV slot is a closed inventory. Never allow an older
            // four-mode package or extra payloads to masquerade as Shelter.
            let entries = fs::read_dir(self.install_dir()).map_err(|_| "Instalação indisponível.".to_string())?;
            let mut names = std::collections::BTreeSet::new();
            for entry in entries {
                let entry = entry.map_err(|_| "Instalação indisponível.".to_string())?;
                let name = entry.file_name().into_string().map_err(|_| "Nome de arquivo inválido.".to_string())?;
                if name != "SHA256SUMS.txt" && !expected.contains(&name.as_str()) {
                    return Err("Arquivo inesperado no slot Shelter.".into());
                }
                names.insert(name);
            }
            if names.len() != expected.len() + 1 { return Err("Inventário Shelter incompleto.".into()); }
        }
        let manifest = self.validated_file(&self.install_dir().join("SHA256SUMS.txt"), &root)?;
        let content = Self::read_small(&manifest, 4096)?;
        let mut seen = std::collections::BTreeSet::new();
        for line in content.lines() {
            let (digest, name) = line.split_once("  ").ok_or("Formato SHA-256 inválido.")?;
            if digest.len() != 64 || !digest.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
                || !expected.contains(&name) || !seen.insert(name) {
                return Err("Inventário SHA-256 inválido.".into());
            }
            let file = self.validated_file(&self.install_dir().join(name), &root)?;
            if Self::digest_file(&file)? != digest {
                return Err(format!("Integridade SHA-256 inválida: {name}"));
            }
        }
        if seen.len() != expected.len() { return Err("Inventário SHA-256 incompleto.".into()); }
        let revision = self.validated_file(&self.install_dir().join("DEV-REVISION.txt"), &root)?;
        let revision = Self::read_small(&revision, 128)?;
        let revision = revision.strip_suffix('\n').unwrap_or(&revision).strip_suffix('\r').unwrap_or(revision.strip_suffix('\n').unwrap_or(&revision));
        if revision.len() != 40 || !revision.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b)) {
            return Err("Revisão DEV inválida.".into());
        }
        if self.mode == GameMode::Shelter {
            let mode_file = self.validated_file(&self.install_dir().join("DEV-MODE.txt"), &root)?;
            let mode_text = Self::read_small(&mode_file, 128)?;
            if mode_text != format!("shelter-dev\n{revision}\n") {
                return Err("Identidade ou revisão do preview Shelter incompatível.".into());
            }
        }
        Ok(revision.to_owned())
    }

    // Foundation has no DEV manifest. Both paths enforce identical launch checks.
    fn checked_installation(&self) -> Result<(PathBuf, Option<String>), String> {
        let executable = self.validated_executable()?;
        let revision = match self.mode {
            GameMode::Foundation => None,
            _ => Some(self.verify_preview_integrity()?),
        };
        Ok((executable, revision))
    }

    pub fn diagnose(&self, mode: GameMode) -> Result<Option<String>, String> {
        if self.mode != mode {
            return Err("Modo alterado. Repita a verificação.".into());
        }
        if self.child.is_some() || self.recovery_needed() {
            return Err("Feche OzGame e resolva qualquer recuperação antes de verificar.".into());
        }
        if self.repair_pending() { return Err("Retome o reparo pendente.".into()); }
        self.checked_installation().map(|(_, revision)| revision)
    }

    fn log_event(&mut self, event: &str, pid: Option<u32>, code: Option<i32>) {
        if lifecycle::log(&self.data_root, event, pid, code).is_err() {
            self.diagnostics_warning = Some("Não foi possível gravar o log local.".into());
        }
    }

    fn recovery_needed(&self) -> bool {
        lifecycle::pending(&self.data_root).unwrap_or(true)
    }

    fn reap(&mut self) -> Result<(), String> {
        if let Some(child) = self.child.as_mut() {
            if let Some(status) = child.try_wait().map_err(|e| format!("Falha ao consultar processo: {e}"))? {
                let pid = child.id();
                self.exit_code = status.code();
                self.child = None;
                self.stopping = false;
                self.exited = true;
                if lifecycle::release(&self.data_root).is_err() {
                    self.diagnostics_warning = Some("Falha ao limpar marcador de sessão; verifique a recuperação.".into());
                }
                self.log_event("game_exit", Some(pid), self.exit_code);
            }
        }
        Ok(())
    }

    pub fn is_active(&mut self) -> Result<bool, String> {
        self.reap()?;
        Ok(self.child.is_some())
    }

    pub fn status(&mut self) -> Result<GameStatus, String> {
        self.reap()?;
        let installation_error = if self.child.is_none() { self.validated_executable().err() } else { None };
        let recovery = self.child.is_none() && self.recovery_needed();
        let phase = if self.child.is_some() {
            if self.stopping { Phase::Stopping } else { Phase::Running }
        } else if recovery { Phase::RecoveryRequired
        } else if installation_error.is_some() {
            Phase::Missing
        } else if self.exited { Phase::Exited } else { Phase::Available };
        Ok(GameStatus {
            phase, mode: self.mode, exit_code: self.exit_code, pid: self.child.as_ref().map(Child::id),
            run_id: self.child.as_ref().map(|_| self.generation.to_string()),
            installation_error,
            repair_pending: self.repair_pending(),
            repair_source: self.data_root.join("repair-source/versions/shelter-dev").display().to_string(),
            install_path: self.executable().display().to_string(),
            diagnostics_path: self.data_root.join("launcher-events.log").display().to_string(),
            recovery_marker: lifecycle::marker(&self.data_root).display().to_string(),
            diagnostics_warning: self.diagnostics_warning.clone(),
        })
    }

    fn spawn_command(&mut self, mut command: Command) -> Result<(), String> {
        if self.is_active()? { return Err("OzGame já está em execução.".into()); }
        let generation = self.generation.checked_add(1).ok_or("Limite de execuções desta sessão atingido.")?;
        lifecycle::reserve(&self.data_root).map_err(|_| "Sessão anterior pendente ou marcador indisponível. Início bloqueado.".to_string())?;
        let child = match command.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn() {
            Ok(child) => child,
            Err(e) => {
                if lifecycle::release(&self.data_root).is_err() {
                    self.diagnostics_warning = Some("Falha ao limpar marcador após erro de início.".into());
                }
                self.log_event("spawn_failed", None, None);
                return Err(format!("Não foi possível iniciar OzGame: {e}"));
            }
        };
        let pid = child.id();
        self.child = Some(child);
        self.generation = generation;
        self.stopping = false;
        self.exited = false;
        self.exit_code = None;
        self.log_event("game_start", Some(pid), None);
        Ok(())
    }

    pub fn select_mode(&mut self, mode: GameMode) -> Result<GameStatus, String> {
        if self.is_active()? || self.recovery_needed() {
            return Err("Feche OzGame e resolva qualquer recuperação antes de trocar de modo.".into());
        }
        if self.mode != mode {
            self.mode = mode;
            self.exited = false;
            self.exit_code = None;
        }
        self.status()
    }

    // Only the backend chooses executable and user arguments.
    // Engine arguments are an internal test seam, never accepted from IPC.
    fn game_command(&self, engine_args: &[&str]) -> Result<Command, String> {
        if self.repair_pending() { return Err("Retome o reparo pendente.".into()); }
        let (executable, _) = self.checked_installation()?;
        let directory = executable.parent().ok_or("Diretório inválido.")?;
        let mut command = Command::new(&executable);
        command.current_dir(directory).args(engine_args);
        match self.mode {
            GameMode::Foundation => {},
            GameMode::World => { command.args(["--", "--oz-world"]); },
            GameMode::Outbreak => { command.args(["--", "--oz-outbreak"]); },
            GameMode::Survival => { command.args(["--", "--oz-outbreak", "--oz-survival"]); },
            // Keep the Shelter flags so pre-menu exports still open the original preview.
            GameMode::Shelter => { command.args(["--", "--oz-outbreak", "--oz-shelter", "--oz-menu"]); },
        }
        Ok(command)
    }

    pub fn start(&mut self) -> Result<GameStatus, String> {
        if self.is_active()? { return Err("OzGame já está em execução.".into()); }
        let command = self.game_command(&[])?;
        self.spawn_command(command)?;
        self.status()
    }

    pub fn force_stop(&mut self, expected_run_id: &str) -> Result<GameStatus, String> {
        self.reap()?;
        if self.child.is_none() || self.generation.to_string() != expected_run_id {
            return Err("A execução mudou ou já terminou. Confirme novamente.".into());
        }
        if let Some(child) = self.child.as_mut() {
            if !self.stopping {
                match child.kill() {
                    Ok(()) => {
                        let pid = child.id();
                        self.stopping = true;
                        self.log_event("force_stop", Some(pid), None);
                    },
                    Err(error) if error.kind() == io::ErrorKind::InvalidInput => {
                        // Process may have exited between try_wait and kill.
                        self.reap()?;
                        if self.child.is_some() { return Err(error.to_string()); }
                    }
                    Err(error) => return Err(format!("Falha ao encerrar OzGame: {error}")),
                }
            }
        }
        self.status()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{env, sync::atomic::{AtomicU64, Ordering}, thread, time::{Duration, Instant}};
    static NEXT: AtomicU64 = AtomicU64::new(0);

    struct Temp(PathBuf);
    impl Temp {
        fn new() -> Self {
            let path = env::temp_dir().join(format!("oz-fixture-{}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
            fs::create_dir(&path).unwrap();
            Self(path)
        }
    }
    impl Drop for Temp { fn drop(&mut self) { let _ = fs::remove_dir_all(&self.0); } }

    // Spawn the test binary itself, never an external shell or installed game.
    #[test]
    #[ignore = "child process fixture"]
    fn child_fixture() {
        match env::var("OZ_TEST_CHILD").as_deref() {
            Ok("long") => thread::sleep(Duration::from_secs(30)),
            Ok("short") => (),
            _ => panic!("fixture must be explicitly selected"),
        }
    }

    fn fixture(mode: &str) -> Command {
        let mut cmd = Command::new(env::current_exe().unwrap());
        cmd.args(["--ignored", "child_fixture"]).env("OZ_TEST_CHILD", mode);
        cmd
    }

    fn until_exited(game: &mut GameProcess) {
        let deadline = Instant::now() + Duration::from_secs(5);
        while game.is_active().unwrap() {
            assert!(Instant::now() < deadline, "child did not exit");
            thread::sleep(Duration::from_millis(10));
        }
    }

    fn install_fixture(game: &GameProcess) {
        fs::create_dir_all(game.install_dir()).unwrap();
        fs::write(game.executable(), b"fixture binary").unwrap();
        fs::write(game.install_dir().join("OzGame.pck"), b"fixture pack").unwrap();
        if game.mode != GameMode::Foundation {
            let folder = game.install_dir();
            fs::write(folder.join("DEV-REVISION.txt"), format!("{}\n", "a".repeat(40))).unwrap();
            fs::write(folder.join("LEIA-ME.txt"), b"fixture readme").unwrap();
            let exe = game.executable();
            let exe = exe.file_name().unwrap().to_str().unwrap();
            if game.mode == GameMode::Shelter {
                fs::write(folder.join("DEV-MODE.txt"), format!("shelter-dev\n{}\n", "a".repeat(40))).unwrap();
            }
            fixture_manifest(game, exe);
        }
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(game.executable(), fs::Permissions::from_mode(0o700)).unwrap();
        }
    }

    fn fixture_manifest(game: &GameProcess, exe: &str) {
        let folder = game.install_dir();
        let mut names = vec![exe, "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt"];
        if game.mode == GameMode::Shelter { names.push("DEV-MODE.txt"); }
        let mut manifest = String::new();
        for name in names {
            manifest.push_str(&format!("{}  {name}\n", GameProcess::digest_file(&folder.join(name)).unwrap()));
        }
        fs::write(folder.join("SHA256SUMS.txt"), manifest).unwrap();
    }

    fn repair_fixture() -> (Temp, GameProcess, GameProcess, String) {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.mode = GameMode::Shelter;
        let mut source = GameProcess::new(temp.0.join("repair-source"));
        source.mode = GameMode::Shelter;
        install_fixture(&game);
        install_fixture(&source);
        let pin = GameProcess::digest_file(&source.install_dir().join("SHA256SUMS.txt")).unwrap();
        fs::write(game.install_dir().join("OzGame.pck"), b"damaged").unwrap();
        (temp, game, source, pin)
    }

    // Synthetic files only. No test resolves a real user profile.
    fn user_data(root: &Path) -> Vec<(PathBuf, Vec<u8>)> {
        let mut sentinels = Vec::new();
        for (i, name) in [
            "user/shelter-play/v1/outbreak-00000001.ozsave",
            "user/shelter-play/v1/outbreak-00000002.ozsave",
            "user/survival-play/v1/slot.ozsave",
            "config/settings.cfg", "mods/local/content.pck",
            "versions/shelter-history-1/previous/OzGame.pck",
            "versions/foundation/OzGame.pck", "versions/world-dev/OzGame.pck",
            "versions/outbreak-dev/OzGame.pck", "versions/survival-dev/OzGame.pck",
        ].iter().enumerate() {
            let file = root.join(name);
            let bytes = vec![0, i as u8, 255, 13, 10];
            fs::create_dir_all(file.parent().unwrap()).unwrap();
            fs::write(&file, &bytes).unwrap();
            sentinels.push((file, bytes));
        }
        sentinels
    }

    fn assert_preserved(files: &[(PathBuf, Vec<u8>)]) {
        for (path, bytes) in files {
            assert_eq!(&fs::read(path).unwrap(), bytes, "{}", path.display());
        }
    }

    #[test]
    fn repair_preserves_profiles_through_success_and_repeat() {
        let (temp, game, _, pin) = repair_fixture();
        let files = user_data(&temp.0);
        for _ in 0..2 {
            game.repair_shelter(&pin, true).unwrap();
            assert_preserved(&files);
        }
    }

    #[test]
    fn repair_blocks_foreign_data_before_recovery_or_archive() {
        for name in ["versions/mods/test.pck", "versions/shelter-dev/settings.cfg",
                     "versions/shelter-dev/saves/test.ozsave", "previous/mods/data.pck"] {
            let (_temp, game, _, pin) = repair_fixture();
            let work = game.repair_work();
            fs::create_dir(&work).unwrap();
            fs::rename(game.install_dir(), work.join("previous")).unwrap();
            let file = work.join(name);
            fs::create_dir_all(file.parent().unwrap()).unwrap();
            fs::write(&file, b"personal").unwrap();
            assert!(game.repair_shelter(&pin, true).is_err());
            assert!(game.repair_pending());
            assert!(!game.install_dir().exists());
            assert_eq!(fs::read(file).unwrap(), b"personal");
            assert_eq!(fs::read(work.join("previous/OzGame.pck")).unwrap(), b"damaged");
        }
    }

    #[test]
    fn repair_never_cleans_up_a_colliding_payload() {
        let (_temp, game, _, pin) = repair_fixture();
        let collision = game.repair_work().join("versions/shelter-dev/OzGame.pck");
        let result = game.transaction(&pin, true, |from, output| {
            fs::write(&collision, b"personal")?;
            repair::copy_payload(from, output)
        }, |_, _| panic!("unexpected promotion"));
        assert!(result.is_err());
        assert_eq!(fs::read(collision).unwrap(), b"personal");
        assert!(game.repair_pending());
        assert_eq!(fs::read(game.install_dir().join("OzGame.pck")).unwrap(), b"damaged");
    }

    #[test]
    fn repair_rechecks_mod_added_during_copy() {
        let (_temp, game, _, pin) = repair_fixture();
        let file = game.install_dir().join("custom.pck");
        let result = game.transaction(&pin, true, |from, output| {
            if from.ends_with("SHA256SUMS.txt") { fs::write(&file, b"personal")?; }
            repair::copy_payload(from, output)
        }, |_, _| panic!("unexpected promotion"));
        assert!(result.is_err());
        assert_eq!(fs::read(file).unwrap(), b"personal");
        assert!(!game.repair_pending());
    }

    #[test]
    fn repair_preserves_previous_and_other_data() {
        let (temp, game, _, pin) = repair_fixture();
        let other = GameProcess::new(temp.0.clone());
        install_fixture(&other);
        fs::write(temp.0.join("save"), b"save").unwrap();
        game.repair_shelter(&pin, true).unwrap();
        assert!(game.diagnose(GameMode::Shelter).is_ok());
        assert_eq!(fs::read(other.executable()).unwrap(), b"fixture binary");
        assert_eq!(fs::read(temp.0.join("save")).unwrap(), b"save");
        let history = fs::read_dir(temp.0.join("versions")).unwrap().flatten()
            .find(|e| e.file_name().to_string_lossy().starts_with("shelter-history-")).unwrap();
        assert_eq!(fs::read(history.path().join("previous/OzGame.pck")).unwrap(), b"damaged");
        assert!(game.repair_shelter(&pin, true).unwrap().contains("Nenhuma"));
        assert!(!game.repair_pending());
    }

    #[test]
    fn repair_fails_closed_before_swap() {
        let (temp, mut game, source, pin) = repair_fixture();
        assert!(game.repair_shelter(&pin, false).is_err());
        assert!(game.repair_shelter(&"0".repeat(64), true).is_err());
        game.mode = GameMode::World;
        assert!(game.repair_shelter(&pin, true).is_err());
        game.mode = GameMode::Shelter;
        lifecycle::reserve(&temp.0).unwrap();
        assert!(game.repair_shelter(&pin, true).is_err());
        lifecycle::release(&temp.0).unwrap();
        let extra = game.install_dir().join("mod");
        fs::write(&extra, b"mine").unwrap();
        assert!(game.repair_shelter(&pin, true).is_err());
        assert_eq!(fs::read(&extra).unwrap(), b"mine");
        fs::remove_file(extra).unwrap();
        fs::write(source.install_dir().join("OzGame.pck"), b"bad").unwrap();
        assert!(game.repair_shelter(&pin, true).is_err());
        assert_eq!(fs::read(game.install_dir().join("OzGame.pck")).unwrap(), b"damaged");
        assert!(!game.repair_pending());
    }

    #[test]
    fn repair_rolls_back_write_swap_and_verification_failures() {
        let (_temp, game, _, pin) = repair_fixture();
        let files = user_data(&_temp.0);
        for fault in 0..4 {
            assert_preserved(&files);
            let result = game.transaction(&pin, true, |from, to| {
                if fault == 0 && from.ends_with("OzGame.pck") {
                    return Err(io::ErrorKind::StorageFull.into());
                }
                if fault == 1 && from.ends_with("OzGame.pck") {
                    return to.set_len(3);
                }
                repair::copy_payload(from, to)?;
                Ok(())
            }, |from, to| {
                if fault == 2 { return Err(io::Error::other("swap")); }
                fs::rename(from, to)?;
                if fault == 3 { fs::write(to.join("OzGame.pck"), b"bad")?; }
                Ok(())
            });
            assert!(result.is_err());
            assert_preserved(&files);
            assert_eq!(fs::read(game.install_dir().join("OzGame.pck")).unwrap(), b"damaged");
            assert!(!game.repair_pending());
        }
    }

    #[test]
    fn repair_resumes_both_rename_boundaries() {
        for promoted in [false, true] {
            let (_temp, game, _, pin) = repair_fixture();
            let files = user_data(&_temp.0);
            let work = game.repair_work();
            fs::create_dir(&work).unwrap();
            fs::rename(game.install_dir(), work.join("previous")).unwrap();
            if promoted { install_fixture(&game); }
            assert!(game.game_command(&[]).is_err());
            game.repair_shelter(&pin, true).unwrap();
            assert!(!game.repair_pending());
            assert_eq!(game.diagnose(GameMode::Shelter).is_ok(), promoted);
            assert_preserved(&files);
        }
    }

    #[cfg(unix)]
    #[test]
    fn repair_refuses_linked_source() {
        let (temp, game, source, pin) = repair_fixture();
        fs::rename(&source.data_root, temp.0.join("real")).unwrap();
        std::os::unix::fs::symlink(temp.0.join("real"), &source.data_root).unwrap();
        assert!(game.repair_shelter(&pin, true).is_err());
        assert!(!game.repair_pending());
    }

    #[test]
    fn manual_diagnosis_checks_each_slot_without_launching() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        for mode in [GameMode::Foundation, GameMode::World, GameMode::Outbreak,
                     GameMode::Survival, GameMode::Shelter] {
            game.select_mode(mode).unwrap();
            assert!(game.diagnose(mode).is_err());
            install_fixture(&game);
            let expected = (mode != GameMode::Foundation).then(|| "a".repeat(40));
            assert_eq!(game.diagnose(mode).unwrap(), expected);
            let pack = game.install_dir().join("OzGame.pck");
            if mode != GameMode::Foundation {
                fs::write(&pack, b"changed").unwrap();
                assert!(game.diagnose(mode).unwrap_err().contains("OzGame.pck"));
                assert!(game.game_command(&[]).is_err());
                assert_eq!(fs::read(&pack).unwrap(), b"changed");
            }
            fs::remove_file(pack).unwrap();
            assert!(game.diagnose(mode).is_err());
            assert!(game.child.is_none());
            assert!(!lifecycle::pending(&temp.0).unwrap());
        }
    }

    #[test]
    fn manual_diagnosis_respects_session_and_mode() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        install_fixture(&game);
        assert!(game.diagnose(GameMode::Shelter).is_err());
        game.spawn_command(fixture("long")).unwrap();
        let token = game.status().unwrap().run_id.unwrap();
        assert!(game.diagnose(GameMode::Foundation).is_err());
        game.force_stop(&token).unwrap();
        until_exited(&mut game);
        lifecycle::reserve(&temp.0).unwrap();
        assert!(game.diagnose(GameMode::Foundation).is_err());
        assert!(lifecycle::pending(&temp.0).unwrap());
        lifecycle::release(&temp.0).unwrap();
    }

    #[test]
    fn modes_have_fixed_independent_paths_and_arguments() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        install_fixture(&game);
        let foundation = game.executable();
        assert_eq!(game.status().unwrap().mode, GameMode::Foundation);
        assert_eq!(game.game_command(&[]).unwrap().get_args().count(), 0);
        assert_eq!(game.select_mode(GameMode::World).unwrap().phase, Phase::Missing);
        assert!(game.start().is_err());
        assert_eq!(game.install_dir(), temp.0.join("versions").join("world-dev"));
        install_fixture(&game);
        let command = game.game_command(&[]).unwrap();
        let args: Vec<_> = command.get_args().map(|a| a.to_string_lossy().into_owned()).collect();
        assert_eq!(args, vec!["--".to_string(), "--oz-world".to_string()]);
        assert_ne!(game.executable(), foundation);
        assert_eq!(game.select_mode(GameMode::Foundation).unwrap().phase, Phase::Available);
        assert_eq!(game.executable(), foundation);
    }

    #[test]
    fn outbreak_slot_and_integrity_are_independent() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        install_fixture(&game);
        let foundation = game.executable();
        game.select_mode(GameMode::World).unwrap();
        install_fixture(&game);
        let world = game.executable();
        assert_eq!(game.select_mode(GameMode::Outbreak).unwrap().phase, Phase::Missing);
        assert!(game.start().is_err());
        assert_eq!(game.install_dir(), temp.0.join("versions").join("outbreak-dev"));
        install_fixture(&game);
        let outbreak = game.executable();
        assert_ne!(outbreak, foundation);
        assert_ne!(outbreak, world);
        let command = game.game_command(&[]).unwrap();
        let args: Vec<_> = command.get_args().map(|a| a.to_string_lossy().into_owned()).collect();
        assert_eq!(args, vec!["--".to_string(), "--oz-outbreak".to_string()]);
        fs::write(game.install_dir().join("OzGame.pck"), b"tampered").unwrap();
        assert!(game.start().is_err());
        assert!(!lifecycle::pending(&temp.0).unwrap());
        install_fixture(&game);
        let sums = game.install_dir().join("SHA256SUMS.txt");
        let original = fs::read_to_string(&sums).unwrap();
        fs::write(&sums, format!("{original}{}\n", original.lines().next().unwrap())).unwrap();
        assert!(game.game_command(&[]).is_err());
        install_fixture(&game);
        fs::remove_file(&sums).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
        assert_eq!(game.select_mode(GameMode::World).unwrap().phase, Phase::Available);
        assert_eq!(game.executable(), world);
        assert!(game.game_command(&[]).is_ok());
        assert_eq!(game.select_mode(GameMode::Foundation).unwrap().phase, Phase::Available);
        assert_eq!(game.executable(), foundation);
    }

    #[test]
    fn survival_slot_integrity_and_shared_guard() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        install_fixture(&game);
        let foundation = game.executable();
        game.select_mode(GameMode::World).unwrap();
        install_fixture(&game);
        let world = game.executable();
        game.select_mode(GameMode::Outbreak).unwrap();
        install_fixture(&game);
        let outbreak = game.executable();
        assert_eq!(game.select_mode(GameMode::Survival).unwrap().phase, Phase::Missing);
        assert!(game.start().is_err());
        assert_eq!(game.install_dir(), temp.0.join("versions").join("survival-dev"));
        install_fixture(&game);
        assert_ne!(game.executable(), foundation);
        assert_ne!(game.executable(), world);
        assert_ne!(game.executable(), outbreak);
        let command = game.game_command(&[]).unwrap();
        let args: Vec<_> = command.get_args().map(|a| a.to_string_lossy().into_owned()).collect();
        assert_eq!(args, vec!["--", "--oz-outbreak", "--oz-survival"]);
        fs::write(game.install_dir().join("OzGame.pck"), b"tampered").unwrap();
        assert!(game.start().is_err());
        assert!(!lifecycle::pending(&temp.0).unwrap());
        install_fixture(&game);
        game.spawn_command(fixture("long")).unwrap();
        for mode in [GameMode::Foundation, GameMode::World, GameMode::Outbreak, GameMode::Survival, GameMode::Shelter] {
            assert!(game.select_mode(mode).is_err());
        }
        assert!(game.start().is_err());
        let token = game.status().unwrap().run_id.unwrap();
        game.force_stop(&token).unwrap();
        until_exited(&mut game);
        lifecycle::reserve(&temp.0).unwrap();
        assert!(game.select_mode(GameMode::Outbreak).is_err());
        assert!(game.select_mode(GameMode::Survival).is_err());
        lifecycle::release(&temp.0).unwrap();
        assert_eq!(game.select_mode(GameMode::Outbreak).unwrap().phase, Phase::Available);
        assert_eq!(game.executable(), outbreak);
        assert_eq!(game.select_mode(GameMode::Survival).unwrap().mode, GameMode::Survival);
    }

    #[test]
    fn shelter_slot_identity_and_integrity() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        let mut original = Vec::new();
        for mode in [GameMode::Foundation, GameMode::World, GameMode::Outbreak, GameMode::Survival] {
            game.select_mode(mode).unwrap();
            install_fixture(&game);
            original.push((mode, game.executable(), fs::read(game.executable()).unwrap()));
        }
        assert_eq!(game.select_mode(GameMode::Shelter).unwrap().phase, Phase::Missing);
        assert_eq!(game.install_dir(), temp.0.join("versions/shelter-dev"));
        assert!(game.start().is_err());
        install_fixture(&game);
        let command = game.game_command(&[]).unwrap();
        assert_eq!(command.get_args().map(|a| a.to_str().unwrap()).collect::<Vec<_>>(),
                   vec!["--", "--oz-outbreak", "--oz-shelter", "--oz-menu"]);
        let folder = game.install_dir();
        let executable = game.executable();
        let exe = executable.file_name().unwrap().to_str().unwrap();
        let mode_file = folder.join("DEV-MODE.txt");
        let sums = folder.join("SHA256SUMS.txt");
        // Negative tests also recompute checksums to exercise identity separately.
        fs::write(&mode_file, format!("survival-dev\n{}\n", "a".repeat(40))).unwrap();
        fixture_manifest(&game, exe);
        assert!(game.game_command(&[]).unwrap_err().contains("Identidade"));
        fs::write(&mode_file, format!("shelter-dev\n{}\n", "b".repeat(40))).unwrap();
        fixture_manifest(&game, exe);
        assert!(game.start().is_err());
        install_fixture(&game);
        fs::write(folder.join("OzGame.pck"), b"tampered").unwrap();
        assert!(game.start().is_err());
        install_fixture(&game);
        let original_sums = fs::read_to_string(&sums).unwrap();
        fs::write(&sums, format!("{original_sums}{}\n", original_sums.lines().next().unwrap())).unwrap();
        assert!(game.start().is_err());
        install_fixture(&game);
        fs::write(folder.join("unexpected.dll"), b"unexpected").unwrap();
        assert!(game.start().is_err());
        fs::remove_file(folder.join("unexpected.dll")).unwrap();
        fs::remove_file(&mode_file).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
        // Copy the complete, internally valid Survival package into the wrong slot.
        for item in fs::read_dir(temp.0.join("versions/survival-dev")).unwrap() {
            let item = item.unwrap();
            fs::copy(item.path(), folder.join(item.file_name())).unwrap();
        }
        assert!(game.start().is_err());
        assert!(!lifecycle::pending(&temp.0).unwrap());
        install_fixture(&game);
        game.spawn_command(fixture("long")).unwrap();
        assert!(game.select_mode(GameMode::Survival).is_err());
        assert!(game.select_mode(GameMode::Shelter).is_err());
        let token = game.status().unwrap().run_id.unwrap();
        game.force_stop(&token).unwrap();
        until_exited(&mut game);
        lifecycle::reserve(&temp.0).unwrap();
        assert!(game.select_mode(GameMode::Shelter).is_err());
        lifecycle::release(&temp.0).unwrap();
        for (mode, path, bytes) in original {
            assert_eq!(game.select_mode(mode).unwrap().phase, Phase::Available);
            assert_eq!(game.executable(), path);
            assert_eq!(fs::read(&path).unwrap(), bytes);
            assert!(game.game_command(&[]).is_ok());
        }
    }

    #[cfg(unix)]
    #[test]
    fn shelter_identity_symlink_is_rejected() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.select_mode(GameMode::Shelter).unwrap();
        install_fixture(&game);
        let mode = game.install_dir().join("DEV-MODE.txt");
        let outside = temp.0.join("outside-mode.txt");
        fs::rename(&mode, &outside).unwrap();
        std::os::unix::fs::symlink(&outside, &mode).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
        assert!(game.start().is_err());
    }

    #[test]
    fn outbreak_switch_obeys_shared_session_guard() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.spawn_command(fixture("long")).unwrap();
        assert!(game.select_mode(GameMode::Outbreak).is_err());
        let token = game.status().unwrap().run_id.unwrap();
        game.force_stop(&token).unwrap();
        until_exited(&mut game);
        lifecycle::reserve(&temp.0).unwrap();
        assert!(game.select_mode(GameMode::Outbreak).is_err());
        assert!(lifecycle::pending(&temp.0).unwrap());
        lifecycle::release(&temp.0).unwrap();
        game.select_mode(GameMode::Outbreak).unwrap();
        assert_eq!(game.status().unwrap().mode, GameMode::Outbreak);
        install_fixture(&game);
        game.spawn_command(fixture("long")).unwrap();
        assert!(game.select_mode(GameMode::Foundation).is_err());
        assert!(game.select_mode(GameMode::World).is_err());
        assert!(game.start().is_err());
        let token = game.status().unwrap().run_id.unwrap();
        game.force_stop(&token).unwrap();
        until_exited(&mut game);
        assert!(!lifecycle::pending(&temp.0).unwrap());
    }

    #[test]
    fn world_integrity_rejects_tampering_and_invalid_inventory() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.select_mode(GameMode::World).unwrap();
        install_fixture(&game);
        assert!(game.game_command(&[]).is_ok());
        let folder = game.install_dir();
        let sums = folder.join("SHA256SUMS.txt");
        let original = fs::read_to_string(&sums).unwrap();
        fs::write(folder.join("OzGame.pck"), b"tampered").unwrap();
        assert!(game.start().is_err());
        assert!(!lifecycle::pending(&temp.0).unwrap());
        install_fixture(&game);
        fs::write(&sums, format!("{original}{}", original.lines().next().unwrap())).unwrap();
        assert!(game.game_command(&[]).is_err());
        fs::write(&sums, format!("{}  ../outside\n", "a".repeat(64))).unwrap();
        assert!(game.game_command(&[]).is_err());
        fs::write(&sums, "a".repeat(4097)).unwrap();
        assert!(game.game_command(&[]).is_err());
        fs::remove_file(&sums).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
    }

    #[test]
    fn active_or_abandoned_session_blocks_mode_change() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.spawn_command(fixture("long")).unwrap();
        assert!(game.select_mode(GameMode::World).is_err());
        assert_eq!(game.status().unwrap().mode, GameMode::Foundation);
        let token = game.status().unwrap().run_id.unwrap();
        game.force_stop(&token).unwrap();
        until_exited(&mut game);
        lifecycle::reserve(&temp.0).unwrap();
        assert!(game.select_mode(GameMode::World).is_err());
        assert!(lifecycle::pending(&temp.0).unwrap());
        lifecycle::release(&temp.0).unwrap();
        assert_eq!(game.select_mode(GameMode::World).unwrap().mode, GameMode::World);
    }

    #[test]
    #[ignore = "requires verified integrated World export"]
    fn real_world_mode_lifecycle() {
        real_modes(&[
            (GameMode::Foundation, "OZ_CORE_READY", "foundation"),
            (GameMode::World, "OZ_WORLD_READY", "world"),
        ]);
    }

    #[test]
    #[ignore = "requires verified integrated Outbreak export"]
    fn real_outbreak_mode_lifecycle() {
        real_modes(&[
            (GameMode::Foundation, "OZ_CORE_READY", "foundation"),
            (GameMode::World, "OZ_WORLD_READY", "world"),
            (GameMode::Outbreak, "OZ_OUTBREAK_READY", "outbreak"),
        ]);
    }

    #[test]
    #[ignore = "requires verified integrated Survival export"]
    fn real_survival_mode_lifecycle() {
        real_modes(&[
            (GameMode::Foundation, "OZ_CORE_READY", "foundation"),
            (GameMode::World, "OZ_WORLD_READY", "world"),
            (GameMode::Outbreak, "OZ_OUTBREAK_READY", "outbreak"),
            (GameMode::Survival, "OZ_SURVIVAL_READY", "survival"),
        ]);
    }

    #[test]
    #[ignore = "requires verified legacy and dedicated Shelter exports"]
    fn real_shelter_mode_lifecycle() {
        real_modes(&[
            (GameMode::Foundation, "OZ_CORE_READY", "foundation"),
            (GameMode::World, "OZ_WORLD_READY", "world"),
            (GameMode::Outbreak, "OZ_OUTBREAK_READY", "outbreak"),
            (GameMode::Survival, "OZ_SURVIVAL_READY", "survival"),
            (GameMode::Shelter, "OZ_MAIN_MENU_READY", "shelter"),
        ]);
    }

    // Exercise the same backend as the UI against disposable copies of the
    // verified native preview. Never write to the downloaded export.
    fn exercise_export_repair(game: &GameProcess, source: &Path) -> String {
        let reference = source.join("SHA256SUMS.txt");
        let pin = GameProcess::digest_file(&reference).unwrap();
        let revision = game.diagnose(GameMode::Shelter).unwrap().unwrap();
        let cache = game.data_root.join("repair-source/versions/shelter-dev");
        fs::create_dir_all(&cache).unwrap();
        for entry in fs::read_dir(source).unwrap() {
            let entry = entry.unwrap();
            assert!(entry.file_type().unwrap().is_file());
            fs::copy(entry.path(), cache.join(entry.file_name())).unwrap();
        }
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(cache.join("OzGame"), fs::Permissions::from_mode(0o700)).unwrap();
        }
        let pack = game.install_dir().join("OzGame.pck");
        let original = GameProcess::digest_file(&source.join("OzGame.pck")).unwrap();
        assert_eq!(GameProcess::digest_file(&pack).unwrap(), original);
        fs::write(&pack, b"R5 damaged copy").unwrap();
        assert!(game.diagnose(GameMode::Shelter).unwrap_err().contains("OzGame.pck"));
        assert!(game.game_command(&[]).is_err());
        assert!(!lifecycle::pending(&game.data_root).unwrap());
        assert!(game.repair_shelter(&"0".repeat(64), true).is_err());
        let failure = game.transaction(&pin, true, repair::copy_payload, |_, _| {
            Err(io::Error::other("R5 simulated promotion failure"))
        }).unwrap_err();
        assert!(failure.contains("R5 simulated promotion failure"), "{failure}");
        assert_eq!(fs::read(&pack).unwrap(), b"R5 damaged copy");
        assert!(!game.repair_pending());
        game.repair_shelter(&pin, true).unwrap();
        assert_eq!(game.diagnose(GameMode::Shelter).unwrap().unwrap(), revision);
        assert_eq!(GameProcess::digest_file(&pack).unwrap(), original);
        assert_eq!(GameProcess::digest_file(&reference).unwrap(), pin);
        assert_eq!(GameProcess::digest_file(&source.join("OzGame.pck")).unwrap(), original);
        assert!(!game.repair_pending());
        println!("OZ_H07B_R5_REPAIR_PASS {revision} {pin}");
        pin
    }

    fn real_modes(modes: &[(GameMode, &str, &str)]) {
        struct Owned(GameProcess);
        impl Drop for Owned {
            fn drop(&mut self) {
                if let Some(mut child) = self.0.child.take() {
                    let _ = child.kill();
                    let _ = child.wait();
                }
            }
        }
        let source = PathBuf::from(env::var_os("OZ_TEST_GAME_DIR").expect("verified export directory required"));
        assert!(source.is_absolute());
        let temp = Temp::new();
        let _guard = lifecycle::InstanceGuard::acquire(&temp.0).unwrap();
        let mut owned = Owned(GameProcess::new(temp.0.clone()));
        let game = &mut owned.0;
        for &(mode, marker, name) in modes {
            let shelter_source;
            let source = if mode == GameMode::Shelter {
                shelter_source = PathBuf::from(env::var_os("OZ_TEST_SHELTER_DIR").expect("verified Shelter export directory required"));
                assert!(shelter_source.is_absolute());
                &shelter_source
            } else { &source };
            game.select_mode(mode).unwrap();
            fs::create_dir_all(game.install_dir()).unwrap();
            let filename = game.executable().file_name().unwrap().to_owned();
            fs::copy(source.join(&filename), game.executable()).unwrap();
            fs::copy(source.join("OzGame.pck"), game.install_dir().join("OzGame.pck")).unwrap();
            if mode != GameMode::Foundation {
                for name in ["SHA256SUMS.txt", "DEV-REVISION.txt", "LEIA-ME.txt"] {
                    fs::copy(source.join(name), game.install_dir().join(name)).unwrap();
                }
                if mode == GameMode::Shelter {
                    fs::copy(source.join("DEV-MODE.txt"), game.install_dir().join("DEV-MODE.txt")).unwrap();
                }
            }
            #[cfg(unix)]
            {
                use std::os::unix::fs::PermissionsExt;
                fs::set_permissions(game.executable(), fs::Permissions::from_mode(0o700)).unwrap();
            }
            let repair_pin = (mode == GameMode::Shelter).then(|| exercise_export_repair(game, source));
            let log = temp.0.join(format!("{name}.log"));
            let profile = temp.0.join(format!("{name}-profile"));
            fs::create_dir_all(&profile).unwrap();
            let mut cmd = game.game_command(&["--headless", "--max-fps", "60", "--quit-after", "120", "--log-file", log.to_str().unwrap()]).unwrap();
            cmd.env("XDG_DATA_HOME", &profile).env("XDG_CONFIG_HOME", &profile)
                .env("APPDATA", &profile).env("LOCALAPPDATA", &profile);
            game.spawn_command(cmd).unwrap();
            if let Some(pin) = repair_pin {
                assert!(game.repair_shelter(&pin, true).is_err());
                assert!(!game.repair_pending());
                println!("OZ_H07B_R5_ACTIVE_GUARD_PASS");
            }
            let deadline = Instant::now() + Duration::from_secs(30);
            while game.is_active().unwrap() {
                assert!(Instant::now() < deadline, "real mode timed out");
                thread::sleep(Duration::from_millis(10));
            }
            let status = game.status().unwrap();
            assert_eq!(status.mode, mode);
            assert_eq!(status.exit_code, Some(0));
            assert!(!lifecycle::pending(&temp.0).unwrap());
            let content = fs::read_to_string(log).unwrap();
            assert!(content.lines().any(|line| line.trim() == marker), "{name}: {content}");
            assert!(!content.lines().any(|line| line.trim() == "OZ_SHELTER_READY"), "Shelter must open the menu before beginning gameplay");
            assert_eq!(content.lines().any(|line| line.trim() == "OZ_MAIN_MENU_READY"), mode == GameMode::Shelter);
            assert_eq!(content.lines().any(|line| line.trim() == "OZ_SURVIVAL_READY"), mode == GameMode::Survival);
            assert!(!content.contains("SCRIPT ERROR:") && !content.lines().any(|line| line.starts_with("ERROR:")));
            println!("OZ_REAL_MODE_PASS {name}");
        }
    }

    #[test]
    fn missing_installation_is_not_launchable() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
        assert!(game.start().is_err());
        assert!(!game.is_active().unwrap());
    }

    #[test]
    fn fixed_regular_file_can_be_discovered() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        fs::create_dir_all(game.install_dir()).unwrap();
        fs::write(game.executable(), b"fixture, not executable").unwrap();
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(game.executable(), fs::Permissions::from_mode(0o700)).unwrap();
        }
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
        fs::write(game.install_dir().join("OzGame.pck"), b"fixture pack").unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Available);
        fs::write(game.install_dir().join("OzGame.pck"), b"").unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
    }

    #[cfg(unix)]
    #[test]
    fn symlink_is_rejected() {
        let temp = Temp::new();
        let game = GameProcess::new(temp.0.clone());
        fs::create_dir_all(game.install_dir()).unwrap();
        let target = temp.0.join("outside");
        fs::write(&target, b"fixture").unwrap();
        std::os::unix::fs::symlink(target, game.executable()).unwrap();
        assert!(game.validated_executable().is_err());
    }

    #[test]
    fn duplicate_launch_and_explicit_stop() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.spawn_command(fixture("long")).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Running);
        let pid = game.status().unwrap().pid;
        assert!(game.spawn_command(fixture("long")).is_err());
        assert_eq!(game.status().unwrap().pid, pid);
        let run_id = game.status().unwrap().run_id.unwrap();
        game.force_stop(&run_id).unwrap();
        until_exited(&mut game);
        assert!(game.status().unwrap().pid.is_none());
        assert!(game.force_stop(&run_id).is_err());
    }

    #[test]
    fn observes_normal_exit_and_allows_restart() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.spawn_command(fixture("short")).unwrap();
        until_exited(&mut game);
        assert_eq!(game.status().unwrap().exit_code, Some(0));
        game.spawn_command(fixture("short")).unwrap();
        until_exited(&mut game);
        assert_eq!(game.status().unwrap().exit_code, Some(0));
    }
    #[cfg(unix)]
    #[test]
    fn missing_execute_permission_and_pack_symlink_are_rejected() {
        use std::os::unix::fs::{PermissionsExt, symlink};
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        fs::create_dir_all(game.install_dir()).unwrap();
        fs::write(game.executable(), b"binary").unwrap();
        fs::set_permissions(game.executable(), fs::Permissions::from_mode(0o600)).unwrap();
        let pack = game.install_dir().join("OzGame.pck");
        fs::write(&pack, b"pack").unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
        fs::set_permissions(game.executable(), fs::Permissions::from_mode(0o700)).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Available);
        fs::remove_file(&pack).unwrap();
        let outside = temp.0.join("outside-pack");
        fs::write(&outside, b"pack").unwrap();
        symlink(outside, &pack).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::Missing);
    }

    #[test]
    fn stale_stop_cannot_kill_next_execution() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        game.spawn_command(fixture("long")).unwrap();
        let first = game.status().unwrap().run_id.unwrap();
        game.force_stop(&first).unwrap();
        until_exited(&mut game);
        game.spawn_command(fixture("long")).unwrap();
        let second = game.status().unwrap().run_id.unwrap();
        assert_ne!(first, second);
        assert!(game.force_stop(&first).is_err());
        assert_eq!(game.status().unwrap().run_id.as_deref(), Some(second.as_str()));
        game.force_stop(&second).unwrap();
        until_exited(&mut game);
    }

    #[test]
    fn abandoned_session_blocks_start_and_preserves_marker() {
        let temp = Temp::new();
        lifecycle::reserve(&temp.0).unwrap();
        let mut game = GameProcess::new(temp.0.clone());
        assert_eq!(game.status().unwrap().phase, Phase::RecoveryRequired);
        assert!(game.spawn_command(fixture("short")).is_err());
        assert!(lifecycle::pending(&temp.0).unwrap());
        assert!(!game.is_active().unwrap());
    }

    #[test]
    fn failed_spawn_releases_owned_marker() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        assert!(game.spawn_command(Command::new(temp.0.join("nonexistent-executable"))).is_err());
        assert!(!lifecycle::pending(&temp.0).unwrap());
        game.spawn_command(fixture("short")).unwrap();
        until_exited(&mut game);
        assert!(!lifecycle::pending(&temp.0).unwrap());
    }

    #[test]
    fn repeated_twenty_cycles_leave_no_marker() {
        let temp = Temp::new();
        let mut game = GameProcess::new(temp.0.clone());
        for i in 0..20 {
            game.spawn_command(fixture("short")).unwrap();
            until_exited(&mut game);
            assert_eq!(game.status().unwrap().exit_code, Some(0), "cycle {i}");
            assert!(!lifecycle::pending(&temp.0).unwrap(), "cycle {i}");
        }
    }

    // Explicit opt-in: CI provides a verified native export, never a user's install.
    #[test]
    #[ignore = "requires verified OzGame export"]
    fn real_export_lifecycle() {
        struct Owned(GameProcess);
        impl Drop for Owned {
            fn drop(&mut self) {
                // Only our own Child handle, including on assertion failure.
                if let Some(mut child) = self.0.child.take() {
                    let _ = child.kill();
                    let _ = child.wait();
                }
            }
        }
        fn command(game: &GameProcess, finite: bool) -> Command {
            let executable = game.validated_executable().unwrap();
            let mut cmd = Command::new(&executable);
            cmd.current_dir(executable.parent().unwrap())
                .args(["--headless", "--max-fps", "60"])
                .env("XDG_DATA_HOME", game.data_root.join("game-data"))
                .env("XDG_CONFIG_HOME", game.data_root.join("game-config"))
                .env("APPDATA", game.data_root.join("game-data"))
                .env("LOCALAPPDATA", game.data_root.join("game-data"));
            if finite { cmd.args(["--quit-after", "15"]); }
            cmd
        }
        let source = PathBuf::from(env::var_os("OZ_TEST_GAME_DIR").expect("verified export directory required"));
        assert!(source.is_absolute());
        let temp = Temp::new();
        let _guard = lifecycle::InstanceGuard::acquire(&temp.0).unwrap();
        let mut owned = Owned(GameProcess::new(temp.0.clone()));
        let game = &mut owned.0;
        fs::create_dir_all(game.install_dir()).unwrap();
        let filename = game.executable().file_name().unwrap().to_owned();
        fs::copy(source.join(&filename), game.executable()).unwrap();
        fs::copy(source.join("OzGame.pck"), game.install_dir().join("OzGame.pck")).unwrap();
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(game.executable(), fs::Permissions::from_mode(0o700)).unwrap();
        }
        assert_eq!(game.status().unwrap().phase, Phase::Available);
        let overall = Instant::now();
        for cycle in 1..=20 {
            let before = Instant::now();
            let cmd = command(game, true);
            game.spawn_command(cmd).unwrap();
            let deadline = Instant::now() + Duration::from_secs(15);
            while game.is_active().unwrap() {
                assert!(Instant::now() < deadline, "real export timed out");
                thread::sleep(Duration::from_millis(10));
            }
            let status = game.status().unwrap();
            assert_eq!(status.phase, Phase::Exited);
            assert_eq!(status.exit_code, Some(0), "cycle {cycle}");
            assert!(status.pid.is_none());
            assert!(!lifecycle::pending(&temp.0).unwrap());
            assert!(status.diagnostics_warning.is_none());
            println!("OZ_REAL_CYCLE {cycle} {} ms", before.elapsed().as_millis());
        }
        let cmd = command(game, false);
        game.spawn_command(cmd).unwrap();
        thread::sleep(Duration::from_millis(750));
        let status = game.status().unwrap();
        assert_eq!(status.phase, Phase::Running);
        let token = status.run_id.unwrap();
        assert!(game.start().is_err());
        assert!(game.force_stop("stale").is_err());
        assert_eq!(game.status().unwrap().run_id.as_deref(), Some(token.as_str()));
        assert!(lifecycle::InstanceGuard::acquire(&temp.0).is_err());
        game.force_stop(&token).unwrap();
        until_exited(game);
        assert!(!lifecycle::pending(&temp.0).unwrap());
        let log = fs::read_to_string(temp.0.join("launcher-events.log")).unwrap();
        assert_eq!(log.lines().filter(|line| line.contains(" game_start ")).count(), 21);
        assert_eq!(log.lines().filter(|line| line.contains(" game_exit ")).count(), 21);
        assert_eq!(log.lines().filter(|line| line.contains(" force_stop ")).count(), 1);
        // Simulate an abandoned marker, without leaving any live orphan process.
        lifecycle::reserve(&temp.0).unwrap();
        assert_eq!(game.status().unwrap().phase, Phase::RecoveryRequired);
        assert!(game.start().is_err());
        assert!(lifecycle::pending(&temp.0).unwrap());
        lifecycle::release(&temp.0).unwrap(); // test-owned marker only
        assert_eq!(game.status().unwrap().phase, Phase::Exited);
        println!("OZ_REAL_LIFECYCLE_PASS {} ms", overall.elapsed().as_millis());
    }

}
