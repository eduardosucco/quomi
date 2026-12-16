use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::path::Path;

pub const THEMES: [&str; 7] = ["Quomi", "Dracula", "Nord", "One Dark", "Solarized Light", "GitHub Light", "Catppuccin Latte"];
pub const LEVELS: [u32; 5] = [0, 25, 50, 75, 90];
pub const MIN_INTERVAL: u32 = 5;

#[derive(Serialize, Deserialize, Clone)]
#[serde(default)]
pub struct Settings {
    pub theme: String,
    pub transparency: u32,
    pub scale: f64,
    pub interval: u32,
    pub topmost: bool,
    pub labels: BTreeMap<String, String>,
    pub gemini_account: Option<String>,
    pub position: Option<[f64; 2]>,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            theme: THEMES[0].into(),
            transparency: 25,
            scale: 1.0,
            interval: MIN_INTERVAL,
            topmost: true,
            labels: BTreeMap::new(),
            gemini_account: None,
            position: None,
        }
    }
}

pub fn clamp_scale(value: f64) -> f64 {
    (value.clamp(0.8, 2.5) * 100.0).round() / 100.0
}

impl Settings {
    pub fn load(path: &Path) -> Self {
        let mut settings: Self = std::fs::read_to_string(path)
            .ok()
            .and_then(|text| serde_json::from_str(&text).ok())
            .unwrap_or_default();
        if !THEMES.contains(&settings.theme.as_str()) {
            settings.theme = THEMES[0].into();
        }
        if !LEVELS.contains(&settings.transparency) {
            settings.transparency = 25;
        }
        settings.scale = clamp_scale(settings.scale);
        settings.interval = settings.interval.clamp(MIN_INTERVAL, 1440);
        settings
    }

    pub fn save(&self, path: &Path) {
        if let Some(parent) = path.parent() {
            let _ = std::fs::create_dir_all(parent);
        }
        if let Ok(text) = serde_json::to_string_pretty(self) {
            let _ = std::fs::write(path, text);
        }
    }

    pub fn apply(&mut self, key: &str, value: &str) -> Result<(), String> {
        let invalid = || format!("Valor inválido para {key}");
        match key {
            "theme" if THEMES.contains(&value) => self.theme = value.into(),
            "transparency" => {
                let level: u32 = value.parse().map_err(|_| invalid())?;
                if !LEVELS.contains(&level) {
                    return Err(invalid());
                }
                self.transparency = level;
            }
            "scale" => self.scale = clamp_scale(value.parse().map_err(|_| invalid())?),
            "interval" => self.interval = value.parse::<u32>().map_err(|_| invalid())?.clamp(MIN_INTERVAL, 1440),
            "topmost" => self.topmost = value == "true",
            "theme" => return Err(invalid()),
            _ => return Err(format!("Opção desconhecida: {key}")),
        }
        Ok(())
    }

    pub fn label(&self, provider: &str, name: &str) -> String {
        match self.labels.get(&format!("{provider}/{name}")) {
            Some(label) => label.clone(),
            None if name.is_empty() => "principal".into(),
            None => name.into(),
        }
    }
}
