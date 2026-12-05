//! Google account sign-in for Gemini, following the flow Gemini CLI uses.
//!
//! A Google account does not authorize the public Generative Language API:
//! Google only honours this client against the Code Assist gateway. Signing in
//! therefore means three steps — OAuth with PKCE, reading the account's email,
//! and resolving the managed Code Assist project — and the project id is stored
//! with the credential so requests know where to send traffic.

use serde_json::Value;

use super::ProviderHttp;

pub const AUTHORIZATION_ENDPOINT: &str = "https://accounts.google.com/o/oauth2/v2/auth";
pub const TOKEN_ENDPOINT: &str = "https://oauth2.googleapis.com/token";
const CODE_ASSIST_ENDPOINT: &str = "https://cloudcode-pa.googleapis.com";

/// The public client Gemini CLI ships with.
///
/// Google restricts it to the CLI and to the Code Assist gateway; pointing it
/// at the public Gemini API answers `403 restricted_client`.
pub const CLIENT_ID: &str =
    "681255809395-oo8ft2oprdrnp9e3aqf6av3hmdib135j.apps.googleusercontent.com";
/// A client secret must not be committed: GitHub push protection rejects it,
/// and a phone binary cannot keep one anyway. Google installed-app clients
/// accept the PKCE-only exchange, so the field is only sent when a build
/// supplies one.
pub const CLIENT_SECRET: Option<&str> = option_env!("OPERIT_GEMINI_CLIENT_SECRET");

/// What the CLI reports about itself so Code Assist treats this as a CLI client.
const CLIENT_METADATA: &str = r#"{"pluginType":"GEMINI_CLI","pluginVersion":"0.30.0"}"#;

/// One completed Google sign-in, without any UI-facing shape.
#[derive(Clone, Debug)]
pub struct GoogleAccount {
    pub access_token: String,
    pub refresh_token: String,
    pub id_token: String,
    pub expires_at_millis: i64,
    pub email: String,
    /// Managed Code Assist project; empty when provisioning did not finish.
    pub project_id: String,
}

/// Exchanges the loopback callback code for tokens and resolves the project.
pub async fn exchange_code(
    code: &str,
    code_verifier: &str,
    redirect_uri: &str,
) -> Result<GoogleAccount, String> {
    let mut form = vec![
        ("grant_type", "authorization_code"),
        ("client_id", CLIENT_ID),
        ("code", code),
        ("code_verifier", code_verifier),
        ("redirect_uri", redirect_uri),
    ];
    if let Some(secret) = CLIENT_SECRET {
        form.push(("client_secret", secret));
    }
    let (status, body) = ProviderHttp::auth_post_form(TOKEN_ENDPOINT, &form)
    .await
    .map_err(|error| format!("换码请求失败：{error}"))?;
    if !(200..300).contains(&status) {
        return Err(format!("换码被拒绝（HTTP {status}）：{}", truncate(&body)));
    }
    let json: Value =
        serde_json::from_str(&body).map_err(|_| "换码响应不是合法 JSON".to_string())?;
    let access_token = string_field(&json, "access_token")
        .ok_or_else(|| "换码响应缺少 access_token".to_string())?;
    let expires_in = json
        .get("expires_in")
        .and_then(Value::as_i64)
        .unwrap_or(3600);
    let refresh_token = string_field(&json, "refresh_token").unwrap_or_default();
    let id_token = string_field(&json, "id_token").unwrap_or_default();

    let email = email_from_id_token(&id_token);
    // Provisioning can take a few seconds on a fresh account; a missing project
    // must not fail the sign-in, it only defers the first request.
    let project_id = discover_project(&access_token).await.unwrap_or_default();

    Ok(GoogleAccount {
        access_token,
        refresh_token,
        id_token,
        expires_at_millis: operit_host_api::TimeUtils::currentTimeMillis()
            .saturating_add(expires_in.saturating_mul(1000)),
        email,
        project_id,
    })
}

/// Renews an access token from a refresh token.
pub async fn refresh(refresh_token: &str) -> Result<(String, i64), String> {
    let mut form = vec![
        ("grant_type", "refresh_token"),
        ("client_id", CLIENT_ID),
        ("refresh_token", refresh_token),
    ];
    if let Some(secret) = CLIENT_SECRET {
        form.push(("client_secret", secret));
    }
    let (status, body) = ProviderHttp::auth_post_form(TOKEN_ENDPOINT, &form)
    .await
    .map_err(|error| format!("续期请求失败：{error}"))?;
    if !(200..300).contains(&status) {
        return Err(format!("续期被拒绝（HTTP {status}）：{}", truncate(&body)));
    }
    let json: Value =
        serde_json::from_str(&body).map_err(|_| "续期响应不是合法 JSON".to_string())?;
    let access_token =
        string_field(&json, "access_token").ok_or_else(|| "续期响应缺少 access_token".to_string())?;
    let expires_in = json
        .get("expires_in")
        .and_then(Value::as_i64)
        .unwrap_or(3600);
    Ok((
        access_token,
        operit_host_api::TimeUtils::currentTimeMillis()
            .saturating_add(expires_in.saturating_mul(1000)),
    ))
}

/// Reads the account email out of the id token instead of calling userinfo:
/// one less round trip, and the token is already in hand.
fn email_from_id_token(id_token: &str) -> String {
    use base64::Engine as _;
    let payload = match id_token.split('.').nth(1) {
        Some(payload) => payload,
        None => return String::new(),
    };
    let decoded = match base64::engine::general_purpose::URL_SAFE_NO_PAD.decode(payload) {
        Ok(bytes) => bytes,
        Err(_) => return String::new(),
    };
    let json: Value = match serde_json::from_slice(&decoded) {
        Ok(json) => json,
        Err(_) => return String::new(),
    };
    string_field(&json, "email").unwrap_or_default()
}
/// Resolves the managed Code Assist project, provisioning one when needed.
///
/// The first call reports the project an onboarded account already has; a fresh
/// free-tier account gets one through `onboardUser`, which is polled because the
/// operation starts asynchronously.
pub async fn discover_project(access_token: &str) -> Result<String, String> {
    if let Some(project) = load_project(access_token).await? {
        return Ok(project);
    }
    onboard(access_token).await?;
    for _ in 0..10 {
        if let Some(project) = load_project(access_token).await? {
            return Ok(project);
        }
        operit_host_api::HostManager::defaultHostRuntimeTaskSchedulerHost()
            .scheduleHostRuntimeAsyncTask("gemini-project-wait", Box::new(|| {
                Box::pin(async {
                    tokio::time::sleep(std::time::Duration::from_millis(1500)).await;
                })
            }))
            .ok();
    }
    Err("账号已登录，但还没有可用的 Code Assist 项目".to_string())
}

/// One `loadCodeAssist` call; `None` means the account has no project yet.
async fn load_project(access_token: &str) -> Result<Option<String>, String> {
    let json = call_code_assist(
        "loadCodeAssist",
        access_token,
        &serde_json::json!({ "metadata": metadata() }),
    )
    .await?;
    let project = json.get("cloudaicompanionProject");
    let id = match project {
        Some(Value::String(value)) => value.clone(),
        Some(Value::Object(map)) => map
            .get("id")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .to_string(),
        _ => String::new(),
    };
    Ok((!id.trim().is_empty()).then_some(id))
}

/// Asks Code Assist to provision the free tier for this account.
async fn onboard(access_token: &str) -> Result<(), String> {
    call_code_assist(
        "onboardUser",
        access_token,
        &serde_json::json!({ "tierId": "free-tier", "metadata": metadata() }),
    )
    .await
    .map(|_| ())
}

/// Posts one Code Assist management call with the account's bearer token.
async fn call_code_assist(
    method: &str,
    access_token: &str,
    body: &Value,
) -> Result<Value, String> {
    let url = format!("{CODE_ASSIST_ENDPOINT}/v1internal:{method}");
    let bearer = format!("Bearer {access_token}");
    let (status, response) = ProviderHttp::auth_post_json(
        &url,
        body,
        &[
            ("Authorization", bearer.as_str()),
            ("Content-Type", "application/json"),
        ],
    )
    .await
    .map_err(|error| format!("{method} 请求失败：{error}"))?;
    if !(200..300).contains(&status) {
        return Err(format!(
            "{method} 被拒绝（HTTP {status}）：{}",
            truncate(&response)
        ));
    }
    serde_json::from_str(&response).map_err(|_| format!("{method} 响应不是合法 JSON"))
}

fn metadata() -> Value {
    serde_json::from_str(CLIENT_METADATA).unwrap_or_else(|_| serde_json::json!({}))
}

fn string_field(json: &Value, key: &str) -> Option<String> {
    json.get(key)
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .map(str::to_string)
}

/// Keeps provider error bodies out of the UI at a readable length.
fn truncate(body: &str) -> String {
    let trimmed = body.trim();
    if trimmed.chars().count() <= 200 {
        return trimmed.to_string();
    }
    let mut clipped: String = trimmed.chars().take(200).collect();
    clipped.push('…');
    clipped
}
