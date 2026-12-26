import 'package:flutter/material.dart';
import '../../services/shopify_service.dart';
import '../auth/auth_manager.dart';
import 'order_detail_page.dart';

const Color _brandOrange = Color(0xFFFF4D00);

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  JsonList _orders = [];
  bool _isLoadingOrders = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders({bool isRefresh = false}) async {
    if (!isRefresh && mounted) {
      setState(() {
        _isLoadingOrders = true;
        _errorMessage = null;
      });
    }

    await AuthManager.instance.refreshTokenIfNeeded();
    final token = AuthManager.instance.accessToken;
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() => _isLoadingOrders = false);
      return;
    }

    try {
      final list = await ShopifyService.getCustomerOrders(accessToken: token);
      if (!mounted) return;
      setState(() {
        _orders = list;
        _errorMessage = null;
        _isLoadingOrders = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoadingOrders = false;
      });
    }
  }

  String _readableOrderStatus(Map<String, dynamic> order) {
    final fulfillments = (order['fulfillments']?['nodes'] as List?) ?? [];
    String? shipmentStatus;
    if (fulfillments.isNotEmpty) {
      final firstFulfillment = fulfillments.first as Map;
      shipmentStatus = firstFulfillment['latestShipmentStatus']?.toString();

      if (shipmentStatus == null || shipmentStatus.isEmpty) {
        final events = (firstFulfillment['events']?['nodes'] as List?) ?? [];
        if (events.isNotEmpty) {
          final sorted = events
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
            ..sort((a, b) {
              final da = DateTime.tryParse(a['happenedAt']?.toString() ?? '');
              final db = DateTime.tryParse(b['happenedAt']?.toString() ?? '');
              if (da == null || db == null) return 0;
              return db.compareTo(da);
            });
          shipmentStatus = sorted.first['status']?.toString();
        }
      }
    }

    switch ((shipmentStatus ?? '').toUpperCase()) {
      case 'DELIVERED':
        return 'Delivered';
      case 'OUT_FOR_DELIVERY':
        return 'Out for delivery';
      case 'IN_TRANSIT':
        return 'In transit';
      case 'ATTEMPTED_DELIVERY':
        return 'Attempted delivery';
      case 'READY_FOR_PICKUP':
        return 'Ready for pickup';
      case 'PICKED_UP':
        return 'Picked up';
      case 'DELAYED':
        return 'Delayed';
      case 'FAILURE':
        return 'Delivery failed';
      case 'LABEL_PRINTED':
      case 'LABEL_PURCHASED':
      case 'CONFIRMED':
        return 'Shipped';
    }

    final fulfillment =
    (order['fulfillmentStatusText']?.toString() ?? '').toUpperCase();
    switch (fulfillment) {
      case 'FULFILLED':
        return 'Fulfilled';
      case 'PARTIALLY_FULFILLED':
        return 'Partially fulfilled';
      case 'IN_PROGRESS':
        return 'In progress';
      case 'UNFULFILLED':
        return 'Unfulfilled';
      default:
        return fulfillment.isNotEmpty ? fulfillment : 'Processing';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F7),
      appBar: AppBar(
        title: const Text(
          'My Orders',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: RefreshIndicator(
        color: _brandOrange,
        onRefresh: () => _loadOrders(isRefresh: true),
        child: _isLoadingOrders
            ? const Center(
          child: CircularProgressIndicator(color: _brandOrange),
        )
            : _errorMessage != null
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 120),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _loadOrders,
                    child: const Text(
                      'Retry',
                      style: TextStyle(
                        color: _brandOrange,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        )
            : _orders.isEmpty
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 150),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'No order has been received yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ),
          ],
        )
            : ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: _orders.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final order = _orders[index];
            final orderName = order['name']?.toString() ?? '';
            final orderNo =
                order['orderNumber']?.toString() ?? '';
            final orderTitle = orderName.isNotEmpty
                ? 'Order $orderName'
                : 'Order #$orderNo';
            final status = _readableOrderStatus(order);
            final priceMap = order['totalPrice'] as Map? ?? {};
            final amount = priceMap['amount']?.toString() ?? '0';
            final currency =
                priceMap['currencyCode']?.toString() ?? 'INR';

            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderDetailPage(
                        order: order,
                        customerEmail: AuthManager.instance.email,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFEEEEEE),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text(
                            orderTitle,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Status: $status',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Text(
                            '${currency == 'INR' ? '₹' : '$currency '}${(double.tryParse(amount.toString()) ?? 0).toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: _brandOrange,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right,
                            color: Colors.black38,
                            size: 20,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}