use std::io::Read;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Output, Stdio};
use std::thread;
use std::time::{Duration, Instant};

pub fn home() -> PathBuf {
    dirs::home_dir().unwrap_or_default()
}

#[cfg(unix)]
pub fn fix_path() {
    let shell = std::env::var("SHELL").unwrap_or_else(|_| "/bin/sh".into());
    let mut parts: Vec<String> = Vec::new();
    let output = Command::new(&shell)
        .args(["-ilc", "printf '__QUOMI__%s__QUOMI__' \"$PATH\""])
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .stdout(Stdio::piped())
        .spawn()
        .ok()
        .and_then(|child| wait_output(child, Duration::from_secs(5)).ok());
    if let Some(output) = output {
        let text = String::from_utf8_lossy(&output.stdout);
        if let Some(found) = text.split("__QUOMI__").nth(1) {
            parts.extend(found.split(':').map(String::from));
        }
    }
    if let Ok(current) = std::env::var("PATH") {
        parts.extend(current.split(':').map(String::from));
    }
    let home = home();
    for extra in [".local/bin", ".npm-global/bin", ".bun/bin", ".volta/bin", ".cargo/bin"] {
        parts.push(home.join(extra).to_string_lossy().into_owned());
    }
    parts.extend(["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"].map(String::from));
    let mut seen = std::collections::HashSet::new();
    parts.retain(|part| !part.is_empty() && seen.insert(part.clone()));
    std::env::set_var("PATH", parts.join(":"));
}

#[cfg(windows)]
pub fn fix_path() {}

pub fn find(command: &str) -> Option<PathBuf> {
    which::which(command).ok()
}

pub fn command(name: &str) -> Result<Command, String> {
    let path = find(name).ok_or_else(|| format!("Comando {name} não encontrado"))?;
    Ok(hidden(Command::new(path)))
}

pub fn hidden(mut command: Command) -> Command {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        command.creation_flags(0x0800_0000);
    }
    command.stdin(Stdio::null());
    command
}

pub fn run(name: &str, args: &[&str], env: &[(&str, &Path)], timeout: u64) -> Result<Output, String> {
    let mut command = command(name)?;
    command.args(args).stdout(Stdio::piped()).stderr(Stdio::piped());
    for (key, value) in env {
        command.env(key, value);
    }
    let child = command.spawn().map_err(|_| format!("Não foi possível rodar {name}"))?;
    wait_output(child, Duration::from_secs(timeout)).map_err(|_| format!("{name} não respondeu"))
}

fn drain(source: Option<impl Read + Send + 'static>) -> thread::JoinHandle<Vec<u8>> {
    thread::spawn(move || {
        let mut buffer = Vec::new();
        if let Some(mut source) = source {
            let _ = source.read_to_end(&mut buffer);
        }
        buffer
    })
}

pub fn wait_output(mut child: Child, timeout: Duration) -> Result<Output, ()> {
    let stdout = drain(child.stdout.take());
    let stderr = drain(child.stderr.take());
    let deadline = Instant::now() + timeout;
    loop {
        if let Ok(Some(status)) = child.try_wait() {
            return Ok(Output { status, stdout: stdout.join().unwrap_or_default(), stderr: stderr.join().unwrap_or_default() });
        }
        if Instant::now() >= deadline {
            kill_tree(&mut child);
            return Err(());
        }
        thread::sleep(Duration::from_millis(50));
    }
}

pub fn kill_tree(child: &mut Child) {
    #[cfg(windows)]
    {
        let mut taskkill = hidden(Command::new("taskkill"));
        let _ = taskkill.args(["/PID", &child.id().to_string(), "/T", "/F"]).status();
    }
    let _ = child.kill();
    let _ = child.wait();
}

pub struct Login<'a> {
    pub intro: &'a str,
    pub env: Vec<(&'a str, PathBuf)>,
    pub command: &'a str,
}

pub fn open_terminal(scripts: &Path, login: &Login) -> Result<(), String> {
    std::fs::create_dir_all(scripts).map_err(|e| e.to_string())?;
    launch(scripts, login).map_err(|e| format!("Não foi possível abrir o terminal: {e}"))
}

#[cfg(windows)]
fn launch(scripts: &Path, login: &Login) -> std::io::Result<()> {
    use std::os::windows::process::CommandExt;
    let mut lines = vec!["@echo off".to_string(), "chcp 65001 >nul".into(), "title Quomi".into()];
    for (key, value) in &login.env {
        lines.push(format!("set \"{key}={}\"", value.display()));
    }
    for line in login.intro.lines() {
        lines.push(if line.is_empty() { "echo.".into() } else { format!("echo {line}") });
    }
    lines.push("echo.".into());
    lines.push(format!("call {}", login.command));
    lines.push("echo.".into());
    lines.push("echo Pode fechar esta janela.".into());
    lines.push("pause >nul".into());
    let path = scripts.join("quomi-login.cmd");
    std::fs::write(&path, lines.join("\r\n"))?;
    let mut command = hidden(Command::new("cmd"));
    command.raw_arg(format!("/c start \"Quomi\" \"{}\"", path.display())).spawn()?;
    Ok(())
}

#[cfg(unix)]
fn quote(value: &str) -> String {
    format!("'{}'", value.replace('\'', "'\\''"))
}

#[cfg(unix)]
fn write_script(path: &Path, login: &Login) -> std::io::Result<()> {
    use std::os::unix::fs::PermissionsExt;
    let mut lines = vec!["#!/bin/sh".to_string(), format!("export PATH={}", quote(&std::env::var("PATH").unwrap_or_default()))];
    for (key, value) in &login.env {
        lines.push(format!("export {key}={}", quote(&value.to_string_lossy())));
    }
    for line in login.intro.lines() {
        lines.push(format!("echo {}", quote(line)));
    }
    lines.push("echo".into());
    lines.push(login.command.to_string());
    lines.push("echo".into());
    lines.push("echo 'Pode fechar esta janela.'".into());
    lines.push("read _".into());
    std::fs::write(path, lines.join("\n") + "\n")?;
    std::fs::set_permissions(path, std::fs::Permissions::from_mode(0o755))
}

#[cfg(target_os = "macos")]
fn launch(scripts: &Path, login: &Login) -> std::io::Result<()> {
    let path = scripts.join("quomi-login.command");
    write_script(&path, login)?;
    Command::new("open").args(["-a", "Terminal"]).arg(&path).spawn()?;
    Ok(())
}

#[cfg(all(unix, not(target_os = "macos")))]
fn launch(scripts: &Path, login: &Login) -> std::io::Result<()> {
    let path = scripts.join("quomi-login.sh");
    write_script(&path, login)?;
    let script = path.to_string_lossy().into_owned();
    let mut candidates: Vec<(String, Vec<&str>)> = Vec::new();
    if let Ok(terminal) = std::env::var("TERMINAL") {
        candidates.push((terminal, vec!["-e"]));
    }
    for (name, flag) in [
        ("x-terminal-emulator", vec!["-e"]),
        ("gnome-terminal", vec!["--"]),
        ("konsole", vec!["-e"]),
        ("xfce4-terminal", vec!["-x"]),
        ("mate-terminal", vec!["-x"]),
        ("tilix", vec!["-e"]),
        ("kitty", vec![]),
        ("alacritty", vec!["-e"]),
        ("wezterm", vec!["start", "--"]),
        ("foot", vec![]),
        ("xterm", vec!["-e"]),
    ] {
        candidates.push((name.into(), flag));
    }
    for (name, flag) in candidates {
        if let Some(path) = find(&name) {
            if Command::new(path).args(flag).arg(&script).stdin(Stdio::null()).spawn().is_ok() {
                return Ok(());
            }
        }
    }
    Err(std::io::Error::new(std::io::ErrorKind::NotFound, format!("rode no seu terminal: {script}")))
}
