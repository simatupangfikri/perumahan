import '../../../data/go_client.dart';

class SubscriptionService {
  SubscriptionService(this.api);
  final GoClient api;
  Future<List<RowData>> plans() => api.rows('/plans');
  Future<String> requestSubscription(String planId) async =>
      (await api.post('/subscriptions', {'plan_id': planId}))['id'] as String;
  Future<String> submitPayment(
      {required String subscriptionId,
      required String paymentReference,
      String paymentMethod = 'manual_transfer'}) async {
    if (paymentMethod != 'manual_transfer') {
      throw const ApiError('Metode pembayaran belum tersedia.');
    }
    return (await api.post('/subscriptions/${segment(subscriptionId)}/payments',
        {'payment_reference': paymentReference}))['id'] as String;
  }

  Future<RowData?> getSubscription() async {
    final account = await api.get('/me/access');
    final String? estate = account['estate']?['id'];
    if (estate == null) return null;
    return (await api.rows('${estatePath(estate)}/subscriptions')).firstOrNull;
  }
}
