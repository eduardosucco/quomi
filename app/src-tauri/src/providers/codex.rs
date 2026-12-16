use super::{account_names, read_json, Limit};
use crate::system::{self, home, Login};
use base64::Engine;
use serde_json::{json, Value};
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, Stdio};
use std::sync::mpsc::{self, Receiver};
use std::time::{Duration, Instant};

fn codex_home(name: &str) -> PathBuf {
    home().join(if name.is_empty() { ".codex".to_string() } else { format!(".codex-{name}") })
}

pub fn accounts() -> Vec<(String, PathBuf, bool)> {
    account_names(".codex", &["auth.json", ".quomi"])
        .into_iter()
        .map(|name| {
            let dir = codex_home(&name);
            let connected = dir.join("auth.json").exists();
            (name, dir, connected)
        })
        .collect()
}

pub fn details(dir: &Path) -> String {
    let claims = read_json(&dir.join("auth.json")).and_then(|auth| {
        let token = auth["tokens"]["id_token"].as_str()?.split('.').nth(1)?.to_string();
        let bytes = base64::engine::general_purpose::URL_SAFE_NO_PAD.decode(token.trim_end_matches('=')).ok()?;
        serde_json::from_slice::<Value>(&bytes).ok()
    });
    let Some(claims) = claims else { return String::new() };
    let email = claims["email"].as_str().unwrap_or_default();
    match claims["https://api.openai.com/auth"]["chatgpt_plan_type"].as_str() {
        Some(plan) => format!("{email} · {plan}"),
        None => email.into(),
    }
}

struct Server {
    child: Child,
    stdin: Option<ChildStdin>,
    lines: Receiver<String>,
}

impl Server {
    fn start(dir: &Path) -> Result<Self, String> {
        std::fs::create_dir_all(dir).map_err(|e| e.to_string())?;
        let mut command = system::command("codex")?;
        let mut child = command
            .arg("app-server")
            .env("CODEX_HOME", dir)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|_| "O Codex não iniciou".to_string())?;
        let stdout = child.stdout.take().ok_or("O Codex não iniciou")?;
        let (sender, lines) = mpsc::channel();
        std::thread::spawn(move || {
            for line in BufReader::new(stdout).lines().map_while(Result::ok) {
                if sender.send(line).is_err() {
                    break;
                }
            }
        });
        let mut server = Self { stdin: child.stdin.take(), child, lines };
        server.send(json!({ "id": 1, "method": "initialize", "params": { "clientInfo": { "name": "quomi", "version": env!("CARGO_PKG_VERSION") } } }))?;
        server.wait(1).map_err(|_| "O Codex não iniciou".to_string())?;
        server.send(json!({ "method": "initialized" }))?;
        Ok(server)
    }

    fn send(&mut self, message: Value) -> Result<(), String> {
        let stdin = self.stdin.as_mut().ok_or("O Codex fechou")?;
        writeln!(stdin, "{message}").and_then(|_| stdin.flush()).map_err(|_| "O Codex fechou".to_string())
    }

    fn wait(&self, id: i64) -> Result<Value, String> {
        let deadline = Instant::now() + Duration::from_secs(20);
        loop {
            let left = deadline.saturating_duration_since(Instant::now());
            let line = self.lines.recv_timeout(left).map_err(|_| "O Codex não respondeu".to_string())?;
            let Ok(message) = serde_json::from_str::<Value>(&line) else { continue };
            if message["id"].as_i64() != Some(id) {
                continue;
            }
            if let Some(error) = message.get("error") {
                return Err(error["message"].as_str().unwrap_or("Erro no Codex").to_string());
            }
            return Ok(message["result"].clone());
        }
    }

    fn request(dir: &Path, method: &str) -> Result<Value, String> {
        let mut server = Self::start(dir)?;
        server.send(json!({ "id": 2, "method": method }))?;
        server.wait(2)
    }
}

impl Drop for Server {
    fn drop(&mut self) {
        self.stdin.take();
        system::kill_tree(&mut self.child);
    }
}

fn label(minutes: f64) -> String {
    if minutes >= 1440.0 {
        format!("{}d", (minutes / 1440.0).round())
    } else {
        format!("{}h", (minutes / 60.0).round())
    }
}

pub fn usage(dir: &Path) -> Result<Vec<Limit>, String> {
    let result = Server::request(dir, "account/rateLimits/read")?;
    let limits = &result["rateLimits"];
    Ok(["primary", "secondary"]
        .into_iter()
        .filter_map(|key| {
            let window = limits.get(key).filter(|w| w.is_object())?;
            Some(Limit {
                label: label(window["windowDurationMins"].as_f64().unwrap_or(0.0)),
                percent: window["usedPercent"].as_f64().unwrap_or(0.0),
                resets_at: window["resetsAt"].as_i64().map(|seconds| json!(seconds * 1000)).unwrap_or(Value::Null),
            })
        })
        .collect())
}

pub fn login(name: &str, scripts: &Path) -> Result<(), String> {
    let dir = codex_home(name);
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    if !name.is_empty() {
        let _ = std::fs::write(dir.join(".quomi"), "");
    }
    system::open_terminal(
        scripts,
        &Login {
            intro: "Quomi: o navegador vai abrir na página do ChatGPT.\nSe ele já estiver logado em outra conta, copie o link abaixo e abra numa janela anônima.",
            env: vec![("CODEX_HOME", dir)],
            command: "codex login",
        },
    )
}

pub fn logout(dir: &Path) -> Result<(), String> {
    Server::request(dir, "account/logout").map(|_| ())
}
