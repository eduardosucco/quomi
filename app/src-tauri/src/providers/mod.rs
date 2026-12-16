mod claude;
mod codex;
mod gemini;

use crate::settings::Settings;
use crate::system::{self, home};
use serde::Serialize;
use serde_json::Value;
use std::path::{Path, PathBuf};

pub struct Provider {
    pub id: &'static str,
    pub label: &'static str,
    pub command: &'static str,
    pub install: &'static str,
    pub multi: bool,
    pub warning: Option<&'static str>,
    pub logo: &'static str,
}

pub const PROVIDERS: [Provider; 3] = [
    Provider {
        id: "claude",
        label: "Claude",
        command: "claude",
        install: "https://code.claude.com/docs/en/setup",
        multi: true,
        warning: None,
        logo: include_str!("../../../ui/logos/claude.svg"),
    },
    Provider {
        id: "codex",
        label: "ChatGPT",
        command: "codex",
        install: "https://developers.openai.com/codex/cli",
        multi: true,
        warning: None,
        logo: include_str!("../../../ui/logos/codex.svg"),
    },
    Provider {
        id: "gemini",
        label: "Gemini",
        command: "agy",
        install: "https://antigravity.google/docs/cli/install",
        multi: false,
        warning: Some("O Quomi vai consultar a cota pelo Antigravity CLI. O Google diz que usar o Antigravity em apps de terceiros não é suportado nos planos pessoais. Continuar?"),
        logo: include_str!("../../../ui/logos/gemini.svg"),
    },
];

pub fn provider(id: &str) -> Option<&'static Provider> {
    PROVIDERS.iter().find(|provider| provider.id == id)
}

pub fn ready(provider: &Provider) -> bool {
    system::find(provider.command).is_some()
}

#[derive(Serialize, Clone)]
pub struct Account {
    pub provider: String,
    pub name: String,
    pub label: String,
    pub connected: bool,
    #[serde(skip)]
    pub dir: PathBuf,
}

#[derive(Serialize)]
pub struct Limit {
    pub label: String,
    pub percent: f64,
    pub resets_at: Value,
}

pub const EXPIRED: &str = "Sessão expirada: use Reconectar em Configurações";

pub fn account_names(prefix: &str, markers: &[&str]) -> Vec<String> {
    let mut names = vec![String::new()];
    let Ok(entries) = std::fs::read_dir(home()) else { return names };
    let mut found: Vec<String> = entries
        .flatten()
        .filter(|entry| entry.path().is_dir())
        .filter_map(|entry| {
            let file = entry.file_name().to_string_lossy().into_owned();
            let name = file.strip_prefix(prefix)?.strip_prefix('-')?.to_string();
            let path = entry.path();
            (valid_name(&name) && !name.is_empty() && markers.iter().any(|marker| path.join(marker).exists())).then_some(name)
        })
        .collect();
    found.sort();
    names.extend(found);
    names
}

pub fn valid_name(name: &str) -> bool {
    name.len() <= 20 && name.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

pub fn read_json(path: &Path) -> Option<Value> {
    serde_json::from_str(&std::fs::read_to_string(path).ok()?).ok()
}

pub fn accounts(id: &str, settings: &Settings) -> Vec<Account> {
    let found = match id {
        "claude" => claude::accounts(),
        "codex" => codex::accounts(),
        "gemini" => gemini::accounts(settings),
        _ => Vec::new(),
    };
    found
        .into_iter()
        .map(|(name, dir, connected)| Account { provider: id.into(), label: settings.label(id, &name), name, connected, dir })
        .collect()
}

pub fn find_account(id: &str, name: &str, settings: &Settings) -> Option<Account> {
    accounts(id, settings).into_iter().find(|account| account.name == name)
}

pub fn details(account: &Account) -> String {
    match account.provider.as_str() {
        "claude" => claude::details(&account.name, &account.dir),
        "codex" => codex::details(&account.dir),
        "gemini" => gemini::details(),
        _ => String::new(),
    }
}

pub fn usage(account: &Account) -> Result<Vec<Limit>, String> {
    match account.provider.as_str() {
        "claude" => claude::usage(&account.name, &account.dir),
        "codex" => codex::usage(&account.dir),
        "gemini" => gemini::usage(),
        _ => Err("Provedor desconhecido".into()),
    }
}

pub fn login(id: &str, name: &str, scripts: &Path) -> Result<(), String> {
    match id {
        "claude" => claude::login(name, scripts),
        "codex" => codex::login(name, scripts),
        "gemini" => gemini::login(scripts),
        _ => Err("Provedor desconhecido".into()),
    }
}

pub fn logout(account: &Account) -> Result<(), String> {
    match account.provider.as_str() {
        "claude" => claude::logout(&account.name, &account.dir),
        "codex" => codex::logout(&account.dir),
        "gemini" => gemini::logout(),
        _ => Err("Provedor desconhecido".into()),
    }
}

pub fn remove_dir(account: &Account) -> Result<(), String> {
    if account.name.is_empty() || account.connected || !account.dir.exists() {
        return Ok(());
    }
    trash::delete(&account.dir).map_err(|_| "Não foi possível mover a pasta da conta para a Lixeira".into())
}
