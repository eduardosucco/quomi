use super::{account_names, read_json, Limit};

const EXPIRED: &str = "Login vencido: use o Claude Code nesta conta ou Reconectar em Configurações";
use crate::system::{self, home, Login};
use serde_json::Value;
use std::path::{Path, PathBuf};
use std::time::Duration;

const USAGE_URL: &str = "https://api.anthropic.com/api/oauth/usage";

fn config_dir(name: &str) -> PathBuf {
    home().join(if name.is_empty() { ".claude".to_string() } else { format!(".claude-{name}") })
}

fn profile(name: &str, dir: &Path) -> Option<Value> {
    let path = if name.is_empty() { home().join(".claude.json") } else { dir.join(".claude.json") };
    read_json(&path)?.get("oauthAccount").filter(|account| account.is_object()).cloned()
}

fn credentials_file(dir: &Path) -> PathBuf {
    dir.join(".credentials.json")
}

pub fn accounts() -> Vec<(String, PathBuf, bool)> {
    account_names(".claude", &[".claude.json", ".credentials.json"])
        .into_iter()
        .map(|name| {
            let dir = config_dir(&name);
            let connected = credentials_file(&dir).exists() || (cfg!(target_os = "macos") && profile(&name, &dir).is_some());
            (name, dir, connected)
        })
        .collect()
}

pub fn details(name: &str, dir: &Path) -> String {
    let email = profile(name, dir).and_then(|p| p["emailAddress"].as_str().map(String::from)).unwrap_or_default();
    let plan = read_json(&credentials_file(dir))
        .and_then(|c| c["claudeAiOauth"]["subscriptionType"].as_str().map(String::from));
    match plan {
        Some(plan) if !email.is_empty() => format!("{email} · {plan}"),
        _ => email,
    }
}

#[cfg(target_os = "macos")]
fn keychain(name: &str, dir: &Path) -> Option<Value> {
    use sha2::{Digest, Sha256};
    let mut service = "Claude Code-credentials".to_string();
    if !name.is_empty() {
        let hash = Sha256::digest(dir.to_string_lossy().as_bytes());
        let hex: String = hash.iter().map(|b| format!("{b:02x}")).collect();
        service.push('-');
        service.push_str(&hex[..8]);
    }
    let user = std::env::var("USER").unwrap_or_default();
    let output = system::hidden(std::process::Command::new("/usr/bin/security"))
        .args(["find-generic-password", "-a", &user, "-w", "-s", &service])
        .output()
        .ok()?;
    if !output.status.success() {
        return None;
    }
    serde_json::from_slice(&output.stdout).ok()
}

#[cfg(not(target_os = "macos"))]
fn keychain(_: &str, _: &Path) -> Option<Value> {
    None
}

fn token(name: &str, dir: &Path) -> Result<String, String> {
    let credentials = read_json(&credentials_file(dir)).or_else(|| keychain(name, dir));
    credentials
        .and_then(|c| c["claudeAiOauth"]["accessToken"].as_str().map(String::from))
        .ok_or_else(|| EXPIRED.to_string())
}

fn env(name: &str, dir: &Path) -> Vec<(&'static str, PathBuf)> {
    if name.is_empty() { Vec::new() } else { vec![("CLAUDE_CONFIG_DIR", dir.to_path_buf())] }
}

fn refresh_session(name: &str, dir: &Path) {
    let env = env(name, dir);
    let env: Vec<(&str, &Path)> = env.iter().map(|(k, v)| (*k, v.as_path())).collect();
    let _ = system::run("claude", &["auth", "status", "--json"], &env, 30);
}

fn request(token: &str) -> Result<Value, Option<u16>> {
    let response = ureq::get(USAGE_URL)
        .set("Authorization", &format!("Bearer {token}"))
        .set("anthropic-beta", "oauth-2025-04-20")
        .set("User-Agent", "Quomi")
        .timeout(Duration::from_secs(10))
        .call()
        .map_err(|error| match error {
            ureq::Error::Status(code, _) => Some(code),
            _ => None,
        })?;
    Ok(response.into_string().ok().and_then(|text| serde_json::from_str(&text).ok()).unwrap_or(Value::Null))
}

pub fn usage(name: &str, dir: &Path) -> Result<Vec<Limit>, String> {
    let mut data = None;
    for attempt in 0..2 {
        match request(&token(name, dir)?) {
            Ok(value) => {
                data = Some(value);
                break;
            }
            Err(Some(401)) if attempt == 0 => refresh_session(name, dir),
            Err(Some(401)) => return Err(EXPIRED.into()),
            Err(Some(429)) => return Err("Muitas consultas, aguardando".into()),
            Err(Some(code)) => return Err(format!("O Claude respondeu com erro {code}")),
            Err(None) => return Err("Sem conexão com o Claude".into()),
        }
    }
    let data = data.ok_or_else(|| EXPIRED.to_string())?;
    Ok([("5h", "five_hour"), ("7d", "seven_day")]
        .into_iter()
        .filter_map(|(label, key)| {
            let window = data.get(key).filter(|w| w.is_object())?;
            Some(Limit {
                label: label.into(),
                percent: window["utilization"].as_f64().unwrap_or(0.0),
                resets_at: window["resets_at"].clone(),
            })
        })
        .collect())
}

pub fn login(name: &str, scripts: &Path) -> Result<(), String> {
    let dir = config_dir(name);
    system::open_terminal(
        scripts,
        &Login {
            intro: "Quomi: o navegador vai abrir na página do Claude.\nSe ele já estiver logado em outra conta, troque para a conta que quer adicionar antes de autorizar.",
            env: env(name, &dir),
            command: "claude auth login",
        },
    )
}

pub fn logout(name: &str, dir: &Path) -> Result<(), String> {
    let env = env(name, dir);
    let env: Vec<(&str, &Path)> = env.iter().map(|(k, v)| (*k, v.as_path())).collect();
    system::run("claude", &["auth", "logout"], &env, 30).map(|_| ())
}
