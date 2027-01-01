@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:auracare/core/api.dart';

/// Live integration test against the running AuraCare API.
///
/// Skipped automatically when the API is not reachable, so `flutter test`
/// stays green offline while still proving the Flutter client works end to end.
void main() {
  late bool apiUp;

  setUpAll(() async {
    try {
      final res = await http
          .get(Uri.parse('${ApiClient.baseUrl}/health'))
          .timeout(const Duration(seconds: 3));
      apiUp = res.statusCode == 200;
    } catch (_) {
      apiUp = false;
    }
    if (!apiUp) {
      stdout.writeln(
        'SKIPPING live tests: API not reachable at ${ApiClient.baseUrl}',
      );
    }
  });

  test('Flutter client signs in against the real API', () async {
    if (!apiUp) return;

    final tokens = TokenStore(backend: MemoryTokenBackend());
    final api = ApiClient(tokens: tokens);

    final result = await api.login('aria@example.com', 'AuraCare!Demo1');
    expect(result.user.email, 'aria@example.com');
    expect(result.user.displayName, isNotEmpty);
    expect(tokens.accessToken, isNotNull);

    // Dashboard parses into our typed model
    final dashboard = await api.dashboard();
    expect(dashboard.circlesJoined, greaterThan(0));
    expect(dashboard.pricingLabel, 'Pricing to be announced');

    // Feed respects support preferences
    final feed = await api.feed();
    expect(feed.items, isNotEmpty);
    for (final post in feed.items) {
      expect([
        'listen',
        'suggestions',
        'resources',
      ], contains(post.supportPreference));
    }

    // Communities are shared by every member
    final communities = await api.communities();
    expect(communities, isNotEmpty);

    // Membership reflects the honest pricing state
    final membership = await api.membership();
    expect(membership.pricingLabel, 'Pricing to be announced');

    // Specialist directory labels demo profiles
    final specialists = await api.specialists();
    expect(specialists.bookingsEnabled, isFalse);
    expect(specialists.items.any((s) => s.isDemo), isTrue);

    await api.logout();
  });

  test('adults and minors receive the same shared communities', () async {
    if (!apiUp) return;

    final adultTokens = TokenStore(backend: MemoryTokenBackend());
    final adultApi = ApiClient(tokens: adultTokens);
    await adultApi.login('aria@example.com', 'AuraCare!Demo1');
    final adultCommunities = await adultApi.communities();
    await adultApi.logout();

    final teenTokens = TokenStore(backend: MemoryTokenBackend());
    final teenApi = ApiClient(tokens: teenTokens);
    await teenApi.login('diya@example.com', 'AuraCare!Demo1');
    final teenCommunities = await teenApi.communities();

    expect(teenCommunities, isNotEmpty);
    expect(
      teenCommunities.map((c) => c.slug).toSet(),
      equals(adultCommunities.map((c) => c.slug).toSet()),
      reason: 'communities are shared by adults and minors',
    );

    await teenApi.logout();
  });

  test(
    'journal content round-trips through Flutter encryption boundary',
    () async {
      if (!apiUp) return;

      final tokens = TokenStore(backend: MemoryTokenBackend());
      final api = ApiClient(tokens: tokens);
      await api.login('aria@example.com', 'AuraCare!Demo1');

      const secret = 'flutter-journal-roundtrip-marker';
      await api.createJournal(title: 'Flutter check', body: secret);

      final entries = await api.journals();
      expect(
        entries.any((e) => e.body.contains(secret)),
        isTrue,
        reason: 'Owner should read their own decrypted entry',
      );

      await api.logout();
    },
  );
}
