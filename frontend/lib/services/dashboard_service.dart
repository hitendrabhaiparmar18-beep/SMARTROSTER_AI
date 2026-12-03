import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class DashboardService {
  static const String baseUrl = 'http://127.0.0.1:8000';
  static const Duration cacheDuration = Duration(seconds: 20);

  static Map<String, dynamic>? _cachedDashboard;
  static DateTime? _lastFetchedAt;
  static Future<Map<String, dynamic>>? _inFlightRequest;

  Future<Map<String, dynamic>> fetchDashboard({
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();

    // Return cached data when it is still fresh.
    if (!forceRefresh &&
        _cachedDashboard != null &&
        _lastFetchedAt != null &&
        now.difference(_lastFetchedAt!) < cacheDuration) {
      return Map<String, dynamic>.from(_cachedDashboard!);
    }

    // Reuse an ongoing request instead of sending duplicate requests.
    if (_inFlightRequest != null) {
      return Map<String, dynamic>.from(await _inFlightRequest!);
    }

    final request = _fetchFromApi();
    _inFlightRequest = request;

    try {
      final data = await request;
      _cachedDashboard = Map<String, dynamic>.from(data);
      _lastFetchedAt = DateTime.now();
      return Map<String, dynamic>.from(data);
    } finally {
      _inFlightRequest = null;
    }
  }

  Future<Map<String, dynamic>> _fetchFromApi() async {
    final uri = Uri.parse('$baseUrl/dashboard/stats');

    final response = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Dashboard API Error: ${response.statusCode} - ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map || decoded['status'] != 'success') {
      throw Exception('Dashboard API returned an unsuccessful response.');
    }

    final dashboard = decoded['dashboard'];

    if (dashboard is! Map) {
      throw Exception('Invalid dashboard data received.');
    }

    return Map<String, dynamic>.from(dashboard);
  }

  // Call after changes to employees, leaves, assignments or rosters.
  static void clearCache() {
    _cachedDashboard = null;
    _lastFetchedAt = null;
  }
}