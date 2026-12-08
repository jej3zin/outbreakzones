use serde::Serialize;
use std::{
    fs, io, path::{Path, PathBuf}, process::{Child, Command, Stdio},
};

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Phase { Missing, Available, Running, Stopping, Exited }

#[derive(Clone, Debug, Serialize)]
pub struct GameStatus {
    pub phase: Phase,
    pub exit_code: Option<i32>,
    pub pid: Option<u32>,
    pub install_path: String,
}

pub struct GameProcess {
    data_root: PathBuf,
    child: Option<Child>,
    stopping: bool,
    exited: bool,
    exit_code: Option<i32>,
}

impl GameProcess {
    pub fn new(data_root: PathBuf) -> Self {
        Self { data_root, child: None, stopping: false, exited: false, exit_code: None }
    }

    fn install_dir(&self) -> PathBuf { self.data_root.join("versions").join("foundation") }

    fn executable(&self) -> PathBuf {
        self.install_dir().join(if cfg!(windows) { "OzGame.exe" } else { "OzGame" })
    }

    // Local developer trust boundary: fixed path, regular file, no link in the
    // version subtree. This is not signature verification or sandboxing.
    fn validated_executable(&self) -> Result<PathBuf, String> {
        let root = self.data_root.canonicalize().map_err(|_| "Diretório de dados indisponível.".to_string())?;
        let path = self.executable();
        for component in [self.data_root.join("versions"), self.install_dir(), path.clone()] {
            let metadata = fs::symlink_metadata(&component).map_err(|_| "OzGame não está instalado no caminho de desenvolvimento.".to_string())?;
            if metadata.file_type().is_symlink() {
                return Err("Links simbólicos não são permitidos na instalação.".into());
            }
        }
        let resolved = path.canonicalize().map_err(|_| "Executável indisponível.".to_string())?;
        let expected = root.join("versions").join("foundation").join(path.file_name().ok_or("Nome inválido.")?);
        if resolved != expected || !resolved.is_file() {
            return Err("Instalação fora do caminho permitido.".into());
        }
        Ok(resolved)
    }

    fn reap(&mut self) -> Result<(), String> {
        if let Some(child) = self.child.as_mut() {
            if let Some(status) = child.try_wait().map_err(|e| format!("Falha ao consultar processo: {e}"))? {
                self.exit_code = status.code();
                self.child = None;
                self.stopping = false;
                self.exited = true;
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
        let phase = if self.child.is_some() {
            if self.stopping { Phase::Stopping } else { Phase::Running }
        } else if self.validated_executable().is_err() {
            Phase::Missing
        } else if self.exited { Phase::Exited } else { Phase::Available };
        Ok(GameStatus {
            phase, exit_code: self.exit_code, pid: self.child.as_ref().map(Child::id),
            install_path: self.executable().display().to_string(),
        })
    }

    fn spawn_command(&mut self, mut command: Command) -> Result<(), String> {
        if self.is_active()? { return Err("OzGame já está em execução.".into()); }
        let child = command.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null())
            .spawn().map_err(|e| format!("Não foi possível iniciar OzGame: {e}"))?;
        self.child = Some(child);
        self.stopping = false;
        self.exited = false;
        self.exit_code = None;
        Ok(())
    }

    pub fn start(&mut self) -> Result<GameStatus, String> {
        if self.is_active()? { return Err("OzGame já está em execução.".into()); }
        let executable = self.validated_executable()?;
        let directory = executable.parent().ok_or("Diretório inválido.")?;
        let mut command = Command::new(&executable);
        command.current_dir(directory);
        self.spawn_command(command)?;
        self.status()
    }

    pub fn force_stop(&mut self) -> Result<GameStatus, String> {
        self.reap()?;
        if let Some(child) = self.child.as_mut() {
            if !self.stopping {
                match child.kill() {
                    Ok(()) => self.stopping = true,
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
        assert_eq!(game.status().unwrap().phase, Phase::Available);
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
        game.force_stop().unwrap();
        until_exited(&mut game);
        assert!(game.status().unwrap().pid.is_none());
        game.force_stop().unwrap();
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
}
