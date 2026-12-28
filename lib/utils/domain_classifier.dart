enum EndpointCategory {
  backendApi('Likely Backend / API'),
  baasConfig('BaaS / Auth / Config'),
  cdnMedia('CDN / Media / Storage'),
  adsTelemetry('Ads / Analytics / Crash'),
  other('Other Domains');

  final String label;
  const EndpointCategory(this.label);
}

class DomainClassifier {
  static EndpointCategory classify(String domain) {
    final d = domain.toLowerCase();

    if (d.contains('firebase') ||
        d.contains('supabase') ||
        d.contains('cognito') ||
        d.contains('auth0') ||
        d.contains('onesignal')) {
      return EndpointCategory.baasConfig;
    }

    if (d.contains('cloudfront') ||
        d.contains('akamai') ||
        d.contains('fastly') ||
        d.contains('jsdelivr') ||
        d.contains('r2.dev') ||
        d.contains('gstatic.com') ||
        d.startsWith('cdn.') ||
        d.startsWith('img.') ||
        d.startsWith('media.')) {
      return EndpointCategory.cdnMedia;
    }

    if (d.contains('googlesyndication') ||
        d.contains('doubleclick') ||
        d.contains('admob') ||
        d.contains('app-measurement') ||
        d.contains('crashlytics') ||
        d.contains('adjust') ||
        d.contains('appsflyer') ||
        d.contains('sentry.io')) {
      return EndpointCategory.adsTelemetry;
    }

    if (d.startsWith('api.') ||
        d.startsWith('backend.') ||
        d.startsWith('sync.') ||
        d.startsWith('gateway.') ||
        d.contains('.api.')) {
      return EndpointCategory.backendApi;
    }

    return EndpointCategory.other;
  }

  static Map<EndpointCategory, List<String>> groupDomains(List<String> domains) {
    final map = <EndpointCategory, List<String>>{
      for (final c in EndpointCategory.values) c: [],
    };
    for (final d in domains) {
      map[classify(d)]!.add(d);
    }
    return map;
  }
}
