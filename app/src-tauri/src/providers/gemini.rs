use super::{Limit, EXPIRED};
use crate::settings::Settings;
use crate::system::{self, home, Login};
use serde_json::{Map, Value};
use std::path::{Path, PathBuf};

fn status() -> Option<(bool, String)> {
    let output = system::run("agy", &["login", "--status"], &[], 20).ok()?;
    let text = String::from_utf8_lossy(&output.stdout).into_owned() + &String::from_utf8_lossy(&output.stderr);
    Some((output.status.success(), text))
}

pub fn accounts(settings: &Settings) -> Vec<(String, PathBuf, bool)> {
    let Some(name) = settings.gemini_account.clone() else { return Vec::new() };
    let connected = status().map(|(ok, _)| ok).unwrap_or(false);
    vec![(name, home().join(".gemini"), connected)]
}

fn email(text: &str) -> Option<String> {
    text.split(|c: char| c.is_whitespace() || "()<>[]\"',;".contains(c))
        .map(|word| word.trim_end_matches('.'))
        .find(|word| {
            let mut parts = word.split('@');
            matches!((parts.next(), parts.next(), parts.next()), (Some(user), Some(domain), None) if !user.is_empty() && domain.contains('.'))
        })
        .map(String::from)
}

pub fn details() -> String {
    status().and_then(|(_, text)| email(&text)).unwrap_or_else(|| "Conta do Antigravity CLI".into())
}

fn short_label(title: &str) -> String {
    let lower = title.to_lowercase();
    if lower.contains("week") {
        return "7d".into();
    }
    if lower.contains("month") {
        return "30d".into();
    }
    if lower.contains("dai") || lower.contains("day") {
        return "24h".into();
    }
    let chars: Vec<char> = lower.chars().collect();
    let mut index = 0;
    while index < chars.len() {
        if !chars[index].is_ascii_digit() {
            index += 1;
            continue;
        }
        let start = index;
        while index < chars.len() && chars[index].is_ascii_digit() {
            index += 1;
        }
        let digits: String = chars[start..index].iter().collect();
        let mut next = index;
        while next < chars.len() && chars[next] == ' ' {
            next += 1;
        }
        if chars.get(next) == Some(&'h') {
            return format!("{digits}h");
        }
    }
    title.into()
}

fn title(node: &Map<String, Value>, fallback: &str) -> String {
    ["display_name", "displayName", "model_group", "name", "model_id"]
        .iter()
        .find_map(|key| node.get(*key).and_then(Value::as_str))
        .unwrap_or(fallback)
        .to_string()
}

fn find_quotas(node: &Value, fallback: &str, found: &mut Vec<Limit>) {
    match node {
        Value::Object(map) => {
            if let Some(remaining) = map.get("remaining_fraction").and_then(Value::as_f64) {
                found.push(Limit {
                    label: short_label(&title(map, fallback)),
                    percent: 100.0 * (1.0 - remaining),
                    resets_at: map.get("reset_time").cloned().unwrap_or(Value::Null),
                });
            }
            for (key, value) in map {
                find_quotas(value, key, found);
            }
        }
        Value::Array(items) => items.iter().for_each(|item| find_quotas(item, fallback, found)),
        _ => {}
    }
}

pub fn usage() -> Result<Vec<Limit>, String> {
    let output = system::run("agy", &["usage", "--json"], &[], 60)?;
    let stdout = String::from_utf8_lossy(&output.stdout).into_owned();
    let all = stdout.clone() + &String::from_utf8_lossy(&output.stderr);
    if all.to_lowercase().contains("sign in") {
        return Err(EXPIRED.into());
    }
    let start = stdout.find(['{', '[']).unwrap_or(0);
    let data: Value = serde_json::from_str(&stdout[start..]).map_err(|_| "Formato de cota ainda não reconhecido".to_string())?;
    let mut found = Vec::new();
    find_quotas(&data, "cota", &mut found);
    if found.is_empty() {
        return Err("Formato de cota ainda não reconhecido".into());
    }
    Ok(found)
}

pub fn login(scripts: &Path) -> Result<(), String> {
    system::open_terminal(
        scripts,
        &Login {
            intro: "Quomi: o navegador vai abrir para entrar no Antigravity.\nUse a conta Google que você quer acompanhar.",
            env: Vec::new(),
            command: "agy login",
        },
    )
}

pub fn logout() -> Result<(), String> {
    system::run("agy", &["logout"], &[], 30).map(|_| ())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn labels() {
        assert_eq!(short_label("Weekly Limit Remaining"), "7d");
        assert_eq!(short_label("Daily quota"), "24h");
        assert_eq!(short_label("5 h window"), "5h");
        assert_eq!(short_label("Pro"), "Pro");
    }

    #[test]
    fn parses_quota() {
        let data: Value = serde_json::from_str(r#"{"quotas":[{"display_name":"Weekly Limit","remaining_fraction":0.25,"reset_time":"2026-12-20T00:00:00Z"}]}"#).unwrap();
        let mut found = Vec::new();
        find_quotas(&data, "cota", &mut found);
        assert_eq!(found.len(), 1);
        assert_eq!(found[0].label, "7d");
        assert!((found[0].percent - 75.0).abs() < 1e-9);
    }

    #[test]
    fn finds_email() {
        assert_eq!(email("Signed in as ana.b@gmail.com."), Some("ana.b@gmail.com".into()));
        assert_eq!(email("not signed in"), None);
    }
}
