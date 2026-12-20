//! H07b: local Shelter DEV repair. All names below are backend constants.
use super::{GameMode, GameProcess};
use std::{fs, io, path::Path, time::{SystemTime, UNIX_EPOCH}};

type Result<T> = std::result::Result<T, String>;
const FILES: [&str; 6] = [
    if cfg!(windows) { "OzGame.exe" } else { "OzGame" },
    "OzGame.pck", "DEV-REVISION.txt", "DEV-MODE.txt", "LEIA-ME.txt", "SHA256SUMS.txt",
];

fn error(e: io::Error) -> String { format!("Falha no reparo local: {e}") }

fn present(path: &Path) -> Result<bool> {
    match fs::symlink_metadata(path) {
        Ok(meta) => {
            #[cfg(windows)]
            {
                use std::os::windows::fs::MetadataExt;
                if meta.file_attributes() & 0x400 != 0 {
                    return Err("Ponto de nova análise recusado.".into());
                }
            }
            if meta.is_symlink() { return Err("Link recusado no reparo.".into()); }
            Ok(true)
        }
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(false),
        Err(e) => Err(error(e)),
    }
}

fn directory(path: &Path) -> Result<()> {
    if !present(path)? || !path.is_dir() {
        return Err(format!("Diretório ausente ou inválido: {}", path.display()));
    }
    Ok(())
}

// Never displace a directory containing user content, links or special files.
fn inventory(slot: &Path) -> Result<()> {
    directory(slot)?;
    for item in fs::read_dir(slot).map_err(error)? {
        let path = item.map_err(error)?.path();
        let name = path.file_name().and_then(|s| s.to_str()).ok_or("Nome inválido.")?;
        if !FILES.contains(&name) || !present(&path)? || !path.is_file() {
            return Err("Conteúdo inesperado no slot. Preserve os arquivos e revise a pasta.".into());
        }
    }
    Ok(())
}

fn shelter(root: &Path) -> GameProcess {
    let mut game = GameProcess::new(root.to_owned());
    game.mode = GameMode::Shelter;
    game
}

fn pinned(game: &GameProcess, pin: &str) -> Result<String> {
    let slot = game.install_dir();
    directory(&game.data_root)?;
    directory(&game.data_root.join("versions"))?;
    inventory(&slot)?;
    let manifest = slot.join("SHA256SUMS.txt");
    if fs::metadata(&manifest).map_err(error)?.len() > 4096 ||
        GameProcess::digest_file(&manifest)? != pin {
        return Err("Manifesto diferente da referência confiável.".into());
    }
    game.checked_installation()?.1.ok_or_else(|| "Revisão ausente.".into())
}

fn archive(work: &Path) -> Result<String> {
    let stamp = SystemTime::now().duration_since(UNIX_EPOCH).map_err(|_| "Relógio inválido.")?.as_nanos();
    let dest = work.with_file_name(format!("shelter-history-{stamp}"));
    if present(&dest)? { return Err("Histórico já existente.".into()); }
    fs::rename(work, &dest).map_err(error)?;
    Ok(dest.display().to_string())
}

pub(super) fn copy_payload(from: &Path, to: &Path) -> io::Result<()> {
    let mut input = fs::File::open(from)?;
    let mut output = fs::File::create_new(to)?;
    io::copy(&mut input, &mut output)?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let mode = if to.file_name().is_some_and(|s| s == "OzGame") { 0o700 } else { 0o600 };
        output.set_permissions(fs::Permissions::from_mode(mode))?;
    }
    output.sync_all()
}

impl GameProcess {
    pub(super) fn repair_work(&self) -> std::path::PathBuf {
        self.data_root.join("versions").join(".shelter-repair")
    }

    pub(super) fn repair_pending(&self) -> bool {
        self.mode == GameMode::Shelter && present(&self.repair_work()).unwrap_or(true)
    }

    pub fn repair_shelter(&self, pin: &str, confirmed: bool) -> Result<String> {
        self.transaction(pin, confirmed, copy_payload, fs_move)
    }

    pub(super) fn transaction(
        &self, pin: &str, confirmed: bool,
        copy: impl Fn(&Path, &Path) -> io::Result<()>,
        promote: impl Fn(&Path, &Path) -> io::Result<()>,
    ) -> Result<String> {
        if !confirmed || self.mode != GameMode::Shelter || self.child.is_some() || self.recovery_needed() {
            return Err("Confirme o reparo de Shelter com o jogo fechado e sem sessão pendente.".into());
        }
        if pin.len() != 64 || !pin.bytes().all(|b| b.is_ascii_hexdigit()) {
            return Err("Informe o SHA-256 de referência do manifesto.".into());
        }
        let pin = pin.to_ascii_lowercase();
        directory(&self.data_root)?;
        directory(&self.data_root.join("versions"))?;
        let target = self.install_dir();
        let work = self.repair_work();
        let old = work.join("previous");
        let stage = shelter(&work);
        let candidate = stage.install_dir();

        // A previous process may have stopped between either rename and commit.
        if present(&work)? {
            directory(&work)?;
            for entry in fs::read_dir(&work).map_err(error)? {
                let item = entry.map_err(error)?;
                if !matches!(item.file_name().to_str(), Some("versions" | "previous")) {
                    return Err("Pasta de reparo com dados desconhecidos. Revise manualmente.".into());
                }
                directory(&item.path())?;
            }
            if present(&old)? {
                inventory(&old)?;
                if !present(&target)? {
                    fs::rename(&old, &target).map_err(error)?;
                    archive(&work)?;
                    return Ok("Instalação anterior restaurada. Verifique os arquivos antes de tentar novamente.".into());
                }
                inventory(&target)?;
                if pinned(self, &pin).is_err() {
                    if present(&candidate)? || pinned(&shelter(&self.data_root.join("repair-source")), &pin).is_err() {
                        return Err("Recuperação pendente. Verifique a referência e a origem.".into());
                    }
                    directory(&work.join("versions"))?;
                    fs::rename(&target, &candidate).map_err(error)?;
                    fs::rename(&old, &target).map_err(error)?;
                    archive(&work)?;
                    return Err("Cópia promovida inválida. Instalação anterior restaurada.".into());
                }
                let history = archive(&work)?;
                return Ok(format!("Reparo retomado e verificado. Cópia anterior em {history}/previous"));
            }
            // The old slot was never moved or has already been restored.
            inventory(&target)?;
            archive(&work)?;
        }

        inventory(&target)?;
        let source = shelter(&self.data_root.join("repair-source"));
        let revision = pinned(&source, &pin)?;
        let identity = target.join("DEV-REVISION.txt");
        let installed_manifest = target.join("SHA256SUMS.txt");
        let same_revision = Self::read_small(&identity, 128)
            .is_ok_and(|s| s.trim_end_matches(['\r', '\n']) == revision);
        if !same_revision && !(fs::metadata(&installed_manifest).is_ok_and(|m| m.len() <= 4096)
            && Self::digest_file(&installed_manifest)? == pin) {
            return Err("Não foi possível confirmar a mesma revisão. Atualização recusada.".into());
        }
        if pinned(self, &pin).is_ok() {
            return Ok("Arquivos conferidos. Nenhuma alteração necessária.".into());
        }

        fs::create_dir(&work).map_err(error)?;
        let prepare = || -> Result<()> {
            fs::create_dir(work.join("versions")).map_err(error)?;
            fs::create_dir(&candidate).map_err(error)?;
            for name in FILES {
                copy(&source.install_dir().join(name), &candidate.join(name)).map_err(error)?;
            }
            pinned(&stage, &pin)?;
            inventory(&target)?;
            if self.recovery_needed() { return Err("Sessão pendente.".into()); }
            fs::rename(&target, &old).map_err(error)
        };
        if let Err(reason) = prepare() {
            // Only discard files we created in this fresh staging directory.
            for name in FILES { let _ = fs::remove_file(candidate.join(name)); }
            let _ = fs::remove_dir(&candidate);
            let _ = fs::remove_dir(work.join("versions"));
            let _ = fs::remove_dir(&work);
            return Err(reason);
        }
        let install = promote(&candidate, &target).map_err(error)
            .and_then(|_| pinned(self, &pin).map(|_| ()));
        if let Err(reason) = install {
            if present(&target)? {
                inventory(&target)?;
                if present(&candidate)? { return Err("Troca ambígua. Cópia anterior preservada.".into()); }
                fs::rename(&target, &candidate).map_err(error)?;
            }
            fs::rename(&old, &target).map_err(error)?;
            archive(&work)?;
            return Err(format!("{reason} Instalação anterior restaurada."));
        }
        let history = archive(&work)?;
        Ok(format!("Shelter reparado e verificado. Cópia anterior em {history}/previous"))
    }
}

fn fs_move(from: &Path, to: &Path) -> io::Result<()> { fs::rename(from, to) }
