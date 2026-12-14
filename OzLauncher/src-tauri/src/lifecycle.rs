//! Per-data-directory launcher exclusion and conservative crash recovery.
use std::{fs::{self, File, OpenOptions}, io::{self, Seek, SeekFrom, Write}, path::{Path, PathBuf}, time::{SystemTime, UNIX_EPOCH}};

pub struct InstanceGuard { _lock: File }
impl InstanceGuard {
    pub fn acquire(root: &Path) -> io::Result<Self> {
        fs::create_dir_all(root)?;
        let path = root.join("launcher.lock");
        regular_or_absent(&path)?;
        let lock = OpenOptions::new().read(true).write(true).create(true).truncate(false).open(path)?;
        lock.try_lock().map_err(|e| io::Error::other(format!("Outra instância ou bloqueio indisponível: {e}")))?;
        Ok(Self { _lock: lock })
    }
}

impl Drop for InstanceGuard {
    fn drop(&mut self) {
        // Explicitly release before closing. On Unix, a transient duplicated
        // descriptor (including a concurrent fork before exec) can otherwise
        // keep the flock alive after this File is dropped. Closing remains the
        // fallback if unlock fails. Never remove the persistent session marker.
        if let Err(error) = self._lock.unlock() {
            eprintln!("Falha ao liberar bloqueio do launcher: {error}");
        }
    }
}

fn regular_or_absent(path: &Path) -> io::Result<()> {
    match fs::symlink_metadata(path) {
        Ok(m) if m.file_type().is_file() => Ok(()),
        Ok(_) => Err(io::Error::new(io::ErrorKind::InvalidData, "Arquivo de controle inválido")),
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(()),
        Err(e) => Err(e),
    }
}

pub fn marker(root: &Path) -> PathBuf { root.join("game-session.pending") }

pub fn pending(root: &Path) -> io::Result<bool> {
    match fs::symlink_metadata(marker(root)) {
        Ok(_) => Ok(true),
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(false),
        Err(e) => Err(e),
    }
}

// Reserve before spawn. Do not remove an unknown preexisting marker.
pub fn reserve(root: &Path) -> io::Result<()> {
    fs::create_dir_all(root)?;
    let mut file = OpenOptions::new().write(true).create_new(true).open(marker(root))?;
    file.write_all(b"OZ_SESSION_V1\n")?;
    file.sync_all()?;
    #[cfg(unix)]
    File::open(root)?.sync_all()?;
    Ok(())
}

// Only called by the manager that reserved this marker after known exit or spawn failure.
pub fn release(root: &Path) -> io::Result<()> {
    fs::remove_file(marker(root))?;
    #[cfg(unix)]
    File::open(root)?.sync_all()?;
    Ok(())
}

const LOG_LIMIT: u64 = 128 * 1024;
// Only fixed event names and numerical status are logged. No game output,
// credentials, user paths, process arguments or network. Best-effort logging.
pub fn log(root: &Path, event: &str, pid: Option<u32>, code: Option<i32>) -> io::Result<()> {
    fs::create_dir_all(root)?;
    let path = root.join("launcher-events.log");
    regular_or_absent(&path)?;
    let time = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs();
    let line = format!("{time} {event} pid={pid:?} exit={code:?}\n");
    let mut file = OpenOptions::new().write(true).create(true).truncate(false).open(path)?;
    if file.metadata()?.len().saturating_add(line.len() as u64) > LOG_LIMIT {
        file.set_len(0)?;
    }
    file.seek(SeekFrom::End(0))?;
    file.write_all(line.as_bytes())?;
    file.flush()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU64, Ordering};
    static NEXT: AtomicU64 = AtomicU64::new(0);
    struct Temp(PathBuf);
    impl Temp {
        fn new() -> Self {
            let p = std::env::temp_dir().join(format!("oz-life-{}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
            fs::create_dir(&p).unwrap();
            Self(p)
        }
    }
    impl Drop for Temp { fn drop(&mut self) { let _ = fs::remove_dir_all(&self.0); } }

    #[test]
    fn second_instance_is_excluded_and_lock_releases() {
        let dir = Temp::new();
        let first = InstanceGuard::acquire(&dir.0).unwrap();
        assert!(InstanceGuard::acquire(&dir.0).is_err());
        drop(first);
        assert!(InstanceGuard::acquire(&dir.0).is_ok());
    }
    #[cfg(unix)]
    #[test]
    fn explicit_unlock_releases_even_with_duplicated_descriptor() {
        let dir = Temp::new();
        let first = InstanceGuard::acquire(&dir.0).unwrap();
        let inherited = first._lock.try_clone().unwrap();
        reserve(&dir.0).unwrap();
        assert!(InstanceGuard::acquire(&dir.0).is_err());
        drop(first);
        let second = InstanceGuard::acquire(&dir.0).unwrap();
        assert!(pending(&dir.0).unwrap());
        assert!(reserve(&dir.0).is_err());
        drop(inherited);
        // Closing the old clone must not unlock the new owner's lock.
        assert!(InstanceGuard::acquire(&dir.0).is_err());
        release(&dir.0).unwrap();
        drop(second);
        assert!(InstanceGuard::acquire(&dir.0).is_ok());
    }
    #[test]
    fn marker_survives_lock_release_and_blocks_reservation() {
        let dir = Temp::new();
        let first = InstanceGuard::acquire(&dir.0).unwrap();
        reserve(&dir.0).unwrap();
        drop(first);
        let _second = InstanceGuard::acquire(&dir.0).unwrap();
        assert!(pending(&dir.0).unwrap());
        assert!(reserve(&dir.0).is_err());
        release(&dir.0).unwrap();
        assert!(!pending(&dir.0).unwrap());
    }
    #[test]
    fn log_is_bounded() {
        let dir = Temp::new();
        let p = dir.0.join("launcher-events.log");
        fs::write(&p, vec![b'x'; LOG_LIMIT as usize]).unwrap();
        log(&dir.0, "game_exit", None, Some(0)).unwrap();
        let content = fs::read_to_string(p).unwrap();
        assert!(content.contains("game_exit"));
        assert!((content.len() as u64) <= LOG_LIMIT);
    }
}
