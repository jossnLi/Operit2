//! Encrypted persistence for provider account credentials.
//!
//! One file holds every provider credential so a future migration never has to
//! discover separate secret files. The legacy Codex file is read once and copied
//! here, after which this store is the only writer.

use operit_providers::chat::llmprovider::ProviderAuthModels::ProviderCredential;
use operit_providers::chat::llmprovider::CodexOAuth::CodexOAuthTokens;
use operit_providers::chat::llmprovider::ProviderAuthRegistry;
use operit_store::PreferencesDataStore::{
    stringPreferencesKey, CoreNodeSecretStore, Preferences, PreferencesDataStoreError,
};
use operit_store::RuntimeStorageHost::defaultRuntimeStorageHost;
use operit_util::OperitPaths;

use super::CodexAuthPreferences::CodexAuthPreferences;

const CREDENTIALS_KEY: &str = "provider_credentials";

/// Stores account credentials for every provider under one encrypted node file.
pub struct ProviderAuthPreferences {
    dataStore: CoreNodeSecretStore,
}

impl ProviderAuthPreferences {
    pub fn getInstance() -> Self {
        Self {
            dataStore: CoreNodeSecretStore::newWithStorage(
                defaultRuntimeStorageHost(),
                OperitPaths::PROVIDER_AUTH_PREFERENCES_PATH,
            )
            .withSchema(1, |version, _preferences| match version {
                0 => Ok(()),
                from => Err(PreferencesDataStoreError::MissingMigration {
                    from,
                    to: from + 1,
                }),
            }),
        }
    }

    /// Returns a credential without ever writing it to a log.
    #[operit_route_macros::operit_core_internal]
    pub fn load(
        &self,
        providerTypeId: &str,
        providerId: &str,
    ) -> Result<Option<ProviderCredential>, String> {
        let preferences = self
            .dataStore
            .dataFlow()
            .first()
            .map_err(|error| error.to_string())?;
        let credentials = readCredentials(&preferences)?;
        if let Some(exact) = credentials
            .iter()
            .find(|credential| ownsCredential(credential, providerTypeId, providerId))
        {
            return Ok(Some(exact.clone()));
        }
        if providerId.trim().is_empty() {
            return Ok(None);
        }
        // A credential written before provider instances existed has no owner.
        // Only the first instance of that type adopts it: once any instance of
        // that type owns a login, the others stay signed out instead of
        // borrowing somebody else's account.
        let ownerExists = credentials.iter().any(|credential| {
            credential
                .provider_type_id
                .eq_ignore_ascii_case(providerTypeId)
                && !credential.provider_id.trim().is_empty()
        });
        if ownerExists {
            return Ok(None);
        }
        Ok(credentials.into_iter().find(|credential| {
            credential
                .provider_type_id
                .eq_ignore_ascii_case(providerTypeId)
                && credential.provider_id.trim().is_empty()
        }))
    }

    /// Loads every stored credential for status lists.
    #[operit_route_macros::operit_core_internal]
    pub fn loadAll(&self) -> Result<Vec<ProviderCredential>, String> {
        let preferences = self
            .dataStore
            .dataFlow()
            .first()
            .map_err(|error| error.to_string())?;
        readCredentials(&preferences)
    }

    /// Replaces one provider credential, preserving every other provider.
    #[operit_route_macros::operit_core_internal]
    pub fn save(&self, credential: &ProviderCredential) -> Result<(), String> {
        let mut credentials = self.loadAll()?;
        // Only this instance's slot is replaced: a second account of the same
        // provider type keeps its own row instead of overwriting this one.
        credentials.retain(|existing| {
            let same_type = existing
                .provider_type_id
                .eq_ignore_ascii_case(&credential.provider_type_id);
            let same_owner = existing
                .provider_id
                .eq_ignore_ascii_case(&credential.provider_id)
                || (!credential.provider_id.trim().is_empty()
                    && existing.provider_id.trim().is_empty());
            !(same_type && same_owner)
        });
        credentials.push(credential.clone());
        self.writeAll(&credentials)
    }

    /// Removes one provider credential.
    pub fn clear(&self, providerTypeId: &str, providerId: &str) -> Result<(), String> {
        let mut credentials = self.loadAll()?;
        credentials.retain(|existing| !ownsCredential(existing, providerTypeId, providerId));
        self.writeAll(&credentials)
    }

    /// Copies the legacy Codex file into the unified store exactly once.
    ///
    /// The legacy file is left untouched so a downgrade can still read it.
    #[operit_route_macros::operit_core_internal]
    pub fn migrateLegacyCodex(&self) -> Result<Option<ProviderCredential>, String> {
        let mut credentials = self.loadAll()?;
        let isCodex = |credential: &ProviderCredential| {
            credential
                .provider_type_id
                .eq_ignore_ascii_case(ProviderAuthRegistry::CODEX_PROVIDER_TYPE_ID)
        };
        // A login imported before Codex instances existed belongs to the first
        // Codex provider; later instances must start signed out instead of
        // borrowing it.
        if let Some(index) = credentials
            .iter()
            .position(|credential| isCodex(credential) && credential.provider_id.trim().is_empty())
        {
            let owner = crate::data::preferences::ModelConfigManager::ModelConfigManager::default()
                .getProviderProfiles()
                .unwrap_or_default()
                .into_iter()
                .find(|profile| {
                    profile
                        .providerTypeId
                        .eq_ignore_ascii_case(ProviderAuthRegistry::CODEX_PROVIDER_TYPE_ID)
                })
                .map(|profile| profile.id);
            if let Some(owner) = owner {
                let mut adopted = credentials[index].clone();
                adopted.provider_id = owner;
                credentials[index] = adopted.clone();
                self.writeAll(&credentials)?;
                return Ok(Some(adopted));
            }
            return Ok(Some(credentials[index].clone()));
        }
        if let Some(existing) = credentials.into_iter().find(|credential| isCodex(credential)) {
            return Ok(Some(existing));
        }
        let Some(tokens) = CodexAuthPreferences::getInstance().load()? else {
            return Ok(None);
        };
        let credential = credentialFromLegacyTokens(tokens)?;
        self.save(&credential)?;
        Ok(Some(credential))
    }

    /// Merges a refreshed ChatGPT Codex token set into the unified store.
    ///
    /// Inference refreshes tokens through the legacy token shape, so the result
    /// has to land back in this store or the next request would read a stale
    /// access token (or, after a fresh login, no credential at all).
    #[operit_route_macros::operit_core_internal]
    pub fn saveCodexTokens(&self, tokens: &CodexOAuthTokens) -> Result<(), String> {
        let mut credential = match self.load(ProviderAuthRegistry::CODEX_PROVIDER_TYPE_ID, "")? {
            Some(existing) => existing,
            None => credentialFromLegacyTokens(tokens.clone())?,
        };
        if !tokens.accessToken.is_empty() {
            credential.access_token = tokens.accessToken.clone();
        }
        if !tokens.refreshToken.is_empty() {
            credential.refresh_token = tokens.refreshToken.clone();
        }
        if !tokens.idToken.is_empty() {
            credential.id_token = tokens.idToken.clone();
        }
        if !tokens.accountId.is_empty() {
            credential.account_id = Some(tokens.accountId.clone());
            if credential.subject.is_empty() {
                credential.subject = format!("openai_chatgpt:{}", tokens.accountId);
            }
        }
        if !tokens.email.is_empty() {
            credential.email = Some(tokens.email.clone());
        }
        if tokens.expiresAtMillis > 0 {
            credential.expires_at_millis = tokens.expiresAtMillis;
        }
        credential.obtained_at_millis = operit_host_api::TimeUtils::currentTimeMillis();
        self.save(&credential)
    }

    fn writeAll(&self, credentials: &[ProviderCredential]) -> Result<(), String> {
        let encoded = serde_json::to_value(credentials).map_err(|error| error.to_string())?;
        self.dataStore
            .edit(|preferences| {
                preferences.set(&stringPreferencesKey(CREDENTIALS_KEY), encoded.clone());
            })
            .map_err(|error| error.to_string())
    }
}

/// A credential belongs to exactly one instance; an empty owner means the
/// credential predates provider instances and is matched only when no owner is
/// requested.
fn ownsCredential(credential: &ProviderCredential, providerTypeId: &str, providerId: &str) -> bool {
    credential
        .provider_type_id
        .eq_ignore_ascii_case(providerTypeId)
        && credential
            .provider_id
            .eq_ignore_ascii_case(providerId.trim())
}
fn readCredentials(preferences: &Preferences) -> Result<Vec<ProviderCredential>, String> {
    let Some(encoded) = preferences.get(&stringPreferencesKey(CREDENTIALS_KEY)) else {
        return Ok(Vec::new());
    };
    serde_json::from_value(encoded.clone()).map_err(|error| error.to_string())
}

/// Projects the old token document onto the provider-neutral credential shape.
fn credentialFromLegacyTokens(tokens: CodexOAuthTokens) -> Result<ProviderCredential, String> {
    let provider = ProviderAuthRegistry::provider(ProviderAuthRegistry::CODEX_PROVIDER_TYPE_ID)
        .map_err(|error| error.message)?;
    Ok(ProviderCredential {
        provider_type_id: provider.provider_type_id.to_string(),
        provider_id: String::new(),
        auth_mode: provider.auth_mode.to_string(),
        client_id: provider.client_id.to_string(),
        subject: if tokens.accountId.is_empty() {
            "openai_chatgpt".to_string()
        } else {
            format!("openai_chatgpt:{}", tokens.accountId)
        },
        email: (!tokens.email.is_empty()).then(|| tokens.email.clone()),
        display_name: None,
        access_token: tokens.accessToken,
        refresh_token: tokens.refreshToken,
        id_token: tokens.idToken,
        account_id: (!tokens.accountId.is_empty()).then(|| tokens.accountId.clone()),
        expires_at_millis: tokens.expiresAtMillis,
        scopes: provider
            .scopes
            .iter()
            .map(|scope| (*scope).to_string())
            .collect(),
        obtained_at_millis: operit_host_api::TimeUtils::currentTimeMillis(),
    })
}
