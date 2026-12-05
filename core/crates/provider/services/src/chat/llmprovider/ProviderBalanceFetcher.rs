use operit_host_api::HostManager::defaultHttpHost;
use operit_host_api::HttpRequestData;
use operit_model::ModelConfigData::{
    ApiProviderType, ProviderCatalogEntry, ProviderOperationSpec, ProviderProfile,
};
use serde_json::Value;

use super::ApiKeyProvider::KeyGetter;
use super::ProviderHttp::{execute_with_key_getter, KeyAuthentication};

/// One provider credit balance read through the catalog's balance operation.
pub struct ProviderBalance {
    /// Amount exactly as the provider reports it, so no rounding is invented here.
    pub amount: String,
    /// Currency literal when the provider states one; the catalog often omits it.
    pub currency: Option<String>,
}

/// Reads the remaining credit or subscription balance a provider exposes over HTTP.
///
/// The catalog declares where the amount lives (`/user/balance`, `/v1/user/info`,
/// `/api/v1/credits`), so this stays a generic reader: providers without a `balance`
/// operation return `None` instead of an error, and the UI simply shows nothing.
pub struct ProviderBalanceFetcher;

impl ProviderBalanceFetcher {
    /// Fetches the declared balance, or `None` when the provider exposes no such endpoint.
    pub fn fetch(
        provider: &ProviderProfile,
        provider_catalog: &ProviderCatalogEntry,
        getter: KeyGetter,
    ) -> Result<Option<ProviderBalance>, String> {
        let operation = match provider_catalog
            .operations
            .iter()
            .find(|operation| operation.operationType == "balance")
        {
            Some(operation) => operation,
            None => return Ok(None),
        };
        let response = Self::request_json(provider, operation, getter)?;
        Self::parse(&response, operation).map(Some)
    }

    /// Executes the balance probe through the shared HTTP host, like model discovery.
    fn request_json(
        provider: &ProviderProfile,
        operation: &ProviderOperationSpec,
        getter: KeyGetter,
    ) -> Result<Value, String> {
        if operation.handlerId != "http_json" {
            return Err(format!(
                "unsupported provider operation handler: {}",
                operation.handlerId
            ));
        }
        if operation.method != "GET" {
            return Err(format!(
                "unsupported provider operation method: {}",
                operation.method
            ));
        }
        let request = Self::request(provider, operation)?;
        let getter = if operation.requiresApiKey {
            getter.required()
        } else {
            getter
        };
        let response = execute_with_key_getter(
            defaultHttpHost(),
            request,
            getter,
            Self::authentication(provider),
        )?;
        let body = String::from_utf8(response.body)
            .map_err(|error| format!("balance response body is not UTF-8: {error}"))?;
        if response.statusCode < 200 || response.statusCode >= 300 {
            return Err(format!(
                "balance request failed: {} {}",
                response.statusCode,
                truncate(&body, 200)
            ));
        }
        serde_json::from_str(&body).map_err(|error| error.to_string())
    }

    /// Builds the probe request from the provider endpoint and the catalog path.
    fn request(
        provider: &ProviderProfile,
        operation: &ProviderOperationSpec,
    ) -> Result<HttpRequestData, String> {
        Ok(HttpRequestData {
            url: Self::request_url(provider, operation)?,
            method: operation.method.clone(),
            headers: Self::request_headers(provider)?,
            body: Vec::new(),
            formFields: Vec::new(),
            fileParts: Vec::new(),
            connectTimeoutSeconds: 30,
            readTimeoutSeconds: 60,
            followRedirects: true,
            ignoreSsl: false,
            proxyHost: String::new(),
            proxyPort: 0,
        })
    }

    /// Keeps the configured endpoint's scheme and host, replacing its path.
    fn request_url(
        provider: &ProviderProfile,
        operation: &ProviderOperationSpec,
    ) -> Result<String, String> {
        let mut url = url::Url::parse(&provider.endpoint).map_err(|error| error.to_string())?;
        url.set_path(&operation.path);
        url.set_query(None);
        url.set_fragment(None);
        Ok(url.to_string())
    }

    /// Reuses the provider's configured headers; credentials are added by the transport.
    fn request_headers(provider: &ProviderProfile) -> Result<Vec<(String, String)>, String> {
        let mut headers = vec![("Content-Type".to_string(), "application/json".to_string())];
        let custom: Value =
            serde_json::from_str(&provider.customHeaders).map_err(|error| error.to_string())?;
        let Value::Object(custom) = custom else {
            return Err("customHeaders is not a JSON object".to_string());
        };
        for (name, value) in custom {
            let Some(value) = value.as_str() else {
                return Err(format!("customHeaders value for {name} is not a string"));
            };
            if name.eq_ignore_ascii_case("Authorization") && value.trim().is_empty() {
                continue;
            }
            headers.retain(|(existing, _)| !existing.eq_ignore_ascii_case(&name));
            headers.push((name, value.to_string()));
        }
        Ok(headers)
    }

    /// Declares where the shared transport must put the credential for this provider.
    fn authentication(provider: &ProviderProfile) -> KeyAuthentication {
        match provider.providerType {
            ApiProviderType::GOOGLE | ApiProviderType::GEMINI_GENERIC => {
                KeyAuthentication::Query("key".into())
            }
            ApiProviderType::ANTHROPIC | ApiProviderType::ANTHROPIC_GENERIC => {
                KeyAuthentication::AnthropicMessages
            }
            _ => KeyAuthentication::Bearer,
        }
    }

    /// Reads the catalog-declared amount and currency from the response body.
    fn parse(
        response: &Value,
        operation: &ProviderOperationSpec,
    ) -> Result<ProviderBalance, String> {
        let amount_path = operation
            .result
            .amountJsonPath
            .as_deref()
            .ok_or_else(|| "balance operation missing amountJsonPath".to_string())?;
        let amount = select_json_path(response, amount_path)
            .and_then(json_value_string)
            .ok_or_else(|| format!("balance amount not found: {amount_path}"))?;
        let currency = operation
            .result
            .amountCurrencyJsonPath
            .as_deref()
            .and_then(|path| select_json_path(response, path))
            .and_then(json_value_string);
        Ok(ProviderBalance { amount, currency })
    }
}

/// Selects a JSON value using the catalog's dot-and-index path syntax (`$.a.b[0].c`).
fn select_json_path<'a>(value: &'a Value, path: &str) -> Option<&'a Value> {
    if path == "$" {
        return Some(value);
    }
    let mut current = value;
    let path = path.strip_prefix("$.")?;
    for segment in path.split('.') {
        current = select_segment(current, segment)?;
    }
    Some(current)
}

/// Selects one named or indexed segment from a JSON value.
fn select_segment<'a>(value: &'a Value, segment: &str) -> Option<&'a Value> {
    let mut current = value;
    let mut rest = segment;
    let name_end = rest.find('[').unwrap_or(rest.len());
    let name = &rest[..name_end];
    if !name.is_empty() {
        current = current.get(name)?;
    }
    rest = &rest[name_end..];
    while !rest.is_empty() {
        let end = rest.find(']')?;
        let index = rest[1..end].parse::<usize>().ok()?;
        current = current.as_array()?.get(index)?;
        rest = &rest[end + 1..];
    }
    Some(current)
}

/// Converts scalar JSON values into the strings the catalog readers hand to the UI.
fn json_value_string(value: &Value) -> Option<String> {
    match value {
        Value::String(value) => Some(value.clone()),
        Value::Number(value) => Some(value.to_string()),
        Value::Bool(value) => Some(value.to_string()),
        _ => None,
    }
}

/// Keeps provider error bodies short enough to surface in one row.
fn truncate(value: &str, limit: usize) -> String {
    value.chars().take(limit).collect()
}
