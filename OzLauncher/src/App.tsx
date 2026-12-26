import { useEffect, useRef, useState } from "react";
import { invoke } from "@tauri-apps/api/core";

type Phase = "missing" | "available" | "running" | "stopping" | "exited" | "recovery_required";
type GameMode = "foundation" | "world" | "outbreak" | "survival" | "shelter";
const modeLabels: Record<GameMode, string> = { foundation: "Foundation", world: "World DEV", outbreak: "Outbreak DEV", survival: "Survival DEV", shelter: "Shelter DEV" };
type GameStatus = { repair_pending: boolean; repair_source: string; phase: Phase; mode: GameMode; exit_code: number | null; pid: number | null; run_id: string | null; installation_error: string | null; install_path: string; diagnostics_path: string; recovery_marker: string; diagnostics_warning: string | null };
const labels: Record<Phase, string> = {
  missing: "Instalação local ausente ou inválida",
  available: "Arquivos locais encontrados",
  running: "OzGame em execução",
  stopping: "Encerrando OzGame",
  exited: "OzGame encerrado",
  recovery_required: "Recuperação manual necessária",
};

export default function App() {
  const [showTools, setShowTools] = useState(false);
  const [status, setStatus] = useState<GameStatus | null>(null);
  const [error, setError] = useState("");
  const [diagnosis, setDiagnosis] = useState("");
  const [pin, setPin] = useState("");
  const [confirmed, setConfirmed] = useState(false);
  const [repairMessage, setRepairMessage] = useState("");
  const [busy, setBusy] = useState(false);
  const [working, setWorking] = useState("");
  const [slow, setSlow] = useState(false);
  const [confirmStop, setConfirmStop] = useState<string | null>(null);
  const gate = useRef(false);
  const alive = useRef(false);
  const pending = useRef<Promise<void> | null>(null);
  const interactiveGate = useRef(false);

  async function request(command: string, args?: Record<string, unknown>, interactive = false) {
    if (interactive) {
      if (interactiveGate.current) return;
      interactiveGate.current = true;
      setRepairMessage("");
      setConfirmed(false);
      setDiagnosis("");
      setError("");
      setBusy(true);
      setSlow(false);
      const operation = command === "diagnose_installation" ? "Verificando arquivos…" : command === "repair_shelter" ? "Reparando Shelter DEV…" : "Processando solicitação…";
      setWorking(pending.current ? "Aguardando consulta anterior…" : operation);
      await pending.current;
      if (alive.current) setWorking(operation);
    } else if (gate.current || interactiveGate.current) {
      return;
    }
    if (!alive.current) { interactiveGate.current = false; return; }
    gate.current = true;
    const task = (async () => {
      try {
        if (command === "repair_shelter") {
          const message = await invoke<string>(command, args);
          if (alive.current) setRepairMessage(message);
          return;
        }
        if (command === "diagnose_installation" && status) {
          const revision = await invoke<string | null>(command, args);
          if (alive.current) setDiagnosis(revision === null
            ? "Foundation — executável e pacote presentes. Sem manifesto SHA-256."
            : `Última verificação de ${modeLabels[status.mode]} — SHA-256 confere com o manifesto local. Revisão ${revision.slice(0, 12)}. Origem sem autenticação.`);
          return;
        }
        const next = await invoke<GameStatus>(command, args);
        if (alive.current) {
          if (next.installation_error || next.phase === "recovery_required") setDiagnosis("");
          setStatus(next);
          if (interactive) setError("");
        }
      } catch (err) {
        if (alive.current) setError(String(err));
      } finally {
        gate.current = false;
        if (interactive) {
          interactiveGate.current = false;
          if (alive.current) { setBusy(false); setWorking(""); setSlow(false); }
        }
      }
    })();
    pending.current = task;
    await task;
    if (pending.current === task) pending.current = null;
  }

  useEffect(() => {
    alive.current = true;
    void request("game_status");
    const timer = window.setInterval(() => { void request("game_status"); }, 750);
    return () => { alive.current = false; window.clearInterval(timer); };
  }, []);

  useEffect(() => {
    if (!busy) return;
    const timer = window.setTimeout(() => setSlow(true), 10000);
    return () => window.clearTimeout(timer);
  }, [busy]);

  const active = status?.phase === "running" || status?.phase === "stopping";
  const canStart = status?.phase === "available" || status?.phase === "exited";
  useEffect(() => {
    if (confirmStop !== null && status?.run_id !== confirmStop) setConfirmStop(null);
  }, [status?.run_id, confirmStop]);

  const needsAttention = Boolean(error || status?.repair_pending || status?.diagnostics_warning || status?.phase === "recovery_required");
  useEffect(() => {
    if (needsAttention) setShowTools(true);
  }, [needsAttention]);

  return (
    <main className="launcher">
      <button className="gear secondary" aria-label="Ferramentas e modos de jogo" aria-expanded={showTools} aria-controls="launcher-tools" onClick={() => setShowTools(!showTools)}><span aria-hidden="true">⚙</span></button>
      <h1 className="game-title"><span className="hazard" aria-hidden="true">☣︎</span><span>OUTBREAK</span><span className="title-red">ZONES</span></h1>
      <div className="local-status" role="status"><span>ESTADO LOCAL</span><strong>{status ? labels[status.phase] : "Consultando ambiente..."}</strong>{status?.repair_pending && <span>Reparo pendente</span>}{busy && !showTools && <span>{working}{slow ? " Ainda aguardando…" : ""}</span>}{error && <span className="error">Falha — consulte ferramentas</span>}</div>
      <div className="play-area">
        <img className="shiba-logo" src={new URL("./assets/shiba-logo-hd.png", import.meta.url).href} width={512} height={512} alt="Emblema oficial do OzLauncher" />
        <button className="play-button" disabled={busy || !canStart || status?.repair_pending} onClick={() => void request("start_game", undefined, true)}><span>{status ? modeLabels[status.mode] : "OzGame"}</span><strong>{active ? "EM EXECUÇÃO" : "JOGAR"}</strong><span aria-hidden="true" className="play-arrow">↗</span></button>
      </div>
      <section id="launcher-tools" className="tools-panel" hidden={!showTools} aria-label="Ferramentas e modos de jogo">
        <div className="tools-heading"><h2>Modo de jogo</h2><button className="secondary close-tools" onClick={() => setShowTools(false)} aria-label="Fechar ferramentas">×</button></div>
        <div className="mode-picker" role="group" aria-label="Modo de jogo">
          {(["foundation", "world", "outbreak", "survival", "shelter"] as const).map((mode) => (
            <button key={mode} className={status?.mode === mode ? "" : "secondary"}
              aria-pressed={status?.mode === mode}
              disabled={busy || !status || active || status.phase === "recovery_required"}
              onClick={() => void request("select_game_mode", { mode }, true)}>
              {modeLabels[mode]}
            </button>
          ))}
        </div>
        <p>{status?.mode === "shelter" ? "Preview Shelter: construção, bases, energia, agricultura e água. Save independente. Identidade e SHA-256 conferidos antes de iniciar. Sem assinatura de produção." : status?.mode === "survival" ? "Preview Survival: inventário, necessidades, ferimentos, sono e clima. Saves independentes. SHA-256 conferido antes de iniciar. Sem assinatura de produção." : status?.mode === "outbreak" ? "Preview Outbreak: infecção, NPCs, combate e saves separados. SHA-256 conferido antes de iniciar. Sem assinatura de produção." : status?.mode === "world" ? "Preview do mundo: SHA-256 conferido antes de iniciar. Sem assinatura de produção." : "Cenário Foundation: arquivos locais sem verificação de assinatura."}</p>
        <div className="status" role="status">
          <strong>{status ? labels[status.phase] : "Consultando ambiente..."}</strong>
          {status?.pid != null && <p>Processo: {status.pid}</p>}
          {status?.exit_code != null && <p>Código de saída: {status.exit_code}</p>}
          {status?.installation_error && <p>{status.installation_error}</p>}
          {status?.phase === "recovery_required" && <p>Uma sessão anterior não foi encerrada de forma confirmada. O início está bloqueado. Consulte o guia de recuperação; não encerre processos por PID.</p>}
          {status?.diagnostics_warning && <p role="alert">{status.diagnostics_warning}</p>}
        </div>
        {busy && <p role="status">{working}{slow ? " Ainda aguardando o Launcher; não reinicie ou force o encerramento durante o reparo." : ""}</p>}
        {diagnosis && <p role="status">{diagnosis}</p>}
        {error && <p role="alert" className="error">{error} <button className="secondary" onClick={() => setError("")}>Dispensar</button></p>}
        <div className="actions">
          <button className="secondary" disabled={busy || !status || active || status.phase === "recovery_required"}
            onClick={() => status && void request("diagnose_installation", { mode: status.mode }, true)}>Verificar arquivos</button>
          <button className="secondary" disabled={busy || !active || status?.phase === "stopping"} onClick={() => setConfirmStop(status?.run_id ?? null)}>Forçar encerramento</button>
        </div>
        {status?.mode === "shelter" && <>
          {status.repair_pending && <p role="alert">Reparo interrompido. Retome a operação antes de iniciar.</p>}
          <details>
            <summary>{status.repair_pending ? "Retomar reparo" : "Reparar Shelter DEV"}</summary>
            <p>Feche o jogo. Coloque os seis arquivos verificados da mesma revisão nesta pasta local</p>
            <code>{status.repair_source}</code>
            <p>O histórico guarda apenas a instalação anterior. Arquivos extras no slot bloqueiam a troca. Mantenha uma cópia separada dos saves, configurações e mods.</p>
            <p>Use o hash de SHA256SUMS.txt obtido de uma cópia confiável independente. O Launcher não autentica o publicador.</p>
            <label>SHA-256 do manifesto
              <input style={{ width: "100%", padding: 8 }} value={pin} disabled={busy}
                onChange={e => { setPin(e.target.value.trim()); setConfirmed(false); }} />
            </label>
            <p><label><input type="checkbox" checked={confirmed} disabled={busy}
              onChange={e => setConfirmed(e.target.checked)} /> Conferi a origem e autorizo a troca ou restauração do slot Shelter.</label></p>
            <button disabled={busy || active || status.phase === "recovery_required" || !confirmed || !/^[a-f0-9]{64}$/i.test(pin)}
              onClick={() => void request("repair_shelter", { pin, confirmed }, true)}>
              {status.repair_pending ? "Retomar reparo" : "Confirmar reparo"}
            </button>
          </details>
          {repairMessage && <p role="status" style={{ overflowWrap: "anywhere" }}>{repairMessage}</p>}
        </>}
        {confirmStop && <div className="confirmation" role="group" aria-label="Confirmar encerramento">
          <p>Forçar o encerramento pode perder progresso. Prefira fechar o jogo normalmente.</p>
          <button disabled={busy || !active || status?.run_id !== confirmStop} onClick={() => { const runId = confirmStop; setConfirmStop(null); void request("force_stop_game", { confirmed: true, runId }, true); }}>Confirmar</button>
          <button className="secondary" onClick={() => setConfirmStop(null)}>Cancelar</button>
        </div>}
        {status && <details><summary>Caminho local de desenvolvimento</summary><code>{status.install_path}</code><p>Log local</p><code>{status.diagnostics_path}</code>{status.phase === "recovery_required" && <><p>Marcador de recuperação</p><code>{status.recovery_marker}</code></>}</details>}
        <p className="note">Instalação manual de desenvolvimento. Reparo local manual apenas em Shelter. Sem downloads ou atualização automática. Feche OzGame antes de fechar o launcher.</p>
      </section>
    </main>
  );
}
