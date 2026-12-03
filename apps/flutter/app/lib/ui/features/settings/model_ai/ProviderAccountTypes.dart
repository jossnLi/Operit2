// ignore_for_file: file_names

/// Maps a catalog provider type to the account flow that serves it.
///
/// Anthropic ships several catalog types but one Claude Code account flow, so
/// the catalog id (`ANTHROPIC`, `ANTHROPIC_GENERIC`) and the stored credential's
/// id (`ANTHROPIC_CLAUDE`) differ. Every account lookup goes through here so a
/// signed-in Claude account is recognised by all of them.
const Map<String, String> _accountTypeAliases = <String, String>{
  'ANTHROPIC': 'ANTHROPIC_CLAUDE',
  'ANTHROPIC_GENERIC': 'ANTHROPIC_CLAUDE',
};

/// Returns the account flow id for a catalog provider type.
String accountProviderTypeId(String providerTypeId) =>
    _accountTypeAliases[providerTypeId.toUpperCase()] ?? providerTypeId;

/// Returns the catalog type an account-created draft should prefill.
String catalogProviderTypeId(String accountTypeId) {
  final upper = accountTypeId.toUpperCase();
  for (final entry in _accountTypeAliases.entries) {
    if (entry.value == upper) {
      return entry.key;
    }
  }
  return accountTypeId;
}

/// Whether two provider ids are served by the same account flow.
bool sharesAccountFlow(String left, String right) =>
    accountProviderTypeId(left).toUpperCase() ==
    accountProviderTypeId(right).toUpperCase();
