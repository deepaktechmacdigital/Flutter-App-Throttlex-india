import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class OrderDetailPage extends StatelessWidget {
  final Map<String, dynamic> order;
  final String? customerEmail;

  const OrderDetailPage({
    super.key,
    required this.order,
    this.customerEmail,
  });

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _formatShortDate(String? iso) {
    final dt = iso != null ? DateTime.tryParse(iso)?.toLocal() : null;
    if (dt == null) return '';
    return '${dt.day} ${_months[dt.month - 1]}';
  }

  String _formatDateTime(String? iso) {
    final dt = iso != null ? DateTime.tryParse(iso)?.toLocal() : null;
    if (dt == null) return '';
    final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'pm' : 'am';
    return '${dt.day} ${_months[dt.month - 1]} at $hour12:$minute $period';
  }

  String _formatAmount(double amount, String code, {bool includeCode = false}) {
    final isNegative = amount < 0;
    final absAmount = amount.abs();
    final parts = absAmount.toStringAsFixed(2).split('.');
    final intPart = parts[0];
    final decPart = parts[1];

    final buffer = StringBuffer();
    int count = 0;
    for (int i = intPart.length - 1; i >= 0; i--) {
      buffer.write(intPart[i]);
      count++;
      if (count == 3 && i != 0) {
        buffer.write(',');
      } else if (count > 3 && (count - 3) % 2 == 0 && i != 0) {
        buffer.write(',');
      }
    }
    final formattedInt = buffer.toString().split('').reversed.join();
    final symbol = code == 'INR' ? '₹' : '$code ';
    final sign = isNegative ? '-' : '';
    final base = '$sign$symbol$formattedInt.$decPart';
    return includeCode ? '$code $base' : base;
  }

  String _formatMoney(dynamic moneyObj, {bool includeCode = false}) {
    if (moneyObj is! Map) return '₹0.00';
    final rawAmount =
        double.tryParse(moneyObj['amount']?.toString() ?? '0') ?? 0.0;
    final code = moneyObj['currencyCode']?.toString() ?? 'INR';
    return _formatAmount(rawAmount, code, includeCode: includeCode);
  }

  double _amountOf(dynamic moneyObj) {
    if (moneyObj is! Map) return 0.0;
    return double.tryParse(moneyObj['amount']?.toString() ?? '0') ?? 0.0;
  }

  String _mapShipmentStatus(String? shipmentStatus, String? fulfillmentStatus) {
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

    switch ((fulfillmentStatus ?? '').toUpperCase()) {
      case 'FULFILLED':
        return 'Fulfilled';
      case 'PARTIALLY_FULFILLED':
        return 'Partially fulfilled';
      case 'IN_PROGRESS':
        return 'In progress';
      case 'UNFULFILLED':
        return 'Confirmed';
      default:
        return 'Confirmed';
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderTitle = (order['name']?.toString().isNotEmpty ?? false)
        ? 'Order ${order['name']}'
        : 'Order #${order['orderNumber'] ?? ''}';
    final shortDate = _formatShortDate(order['processedAt']?.toString());

    final fulfillmentStatus = order['fulfillmentStatusText']?.toString();
    final financialStatus =
    (order['financialStatusText'] ?? order['financialStatus'])?.toString();

    final fulfillments = (order['fulfillments']?['nodes'] as List?) ?? [];
    final latestFulfillment = fulfillments.isNotEmpty
        ? Map<String, dynamic>.from(fulfillments.first as Map)
        : null;

    final events = (latestFulfillment?['events']?['nodes'] as List?) ?? [];
    Map<String, dynamic>? latestEvent;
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
      latestEvent = sorted.first;
    }

    final shipmentStatus =
        latestFulfillment?['latestShipmentStatus']?.toString() ??
            latestEvent?['status']?.toString();

    final statusTitle = _mapShipmentStatus(shipmentStatus, fulfillmentStatus);
    final statusTimestamp =
        latestEvent?['happenedAt']?.toString() ??
            latestFulfillment?['updatedAt']?.toString() ??
            order['processedAt']?.toString();
    final statusDateText = _formatDateTime(statusTimestamp);

    final trackingList =
        (latestFulfillment?['trackingInformation'] as List?) ?? [];
    final tracking = trackingList.isNotEmpty
        ? Map<String, dynamic>.from(trackingList.first as Map)
        : null;
    final trackingCompany = tracking?['company']?.toString() ?? '';
    final trackingNumber = tracking?['number']?.toString() ?? '';
    final trackingUrl = tracking?['url']?.toString() ?? '';

    final lineItems = (order['lineItems']?['nodes'] as List?) ?? [];
    final totalPrice = order['totalPrice'];
    final totalShipping = order['totalShipping'] ?? order['totalShippingPrice'];
    final totalTax = order['totalTax'];

    final currencyCode =
        (totalPrice is Map ? totalPrice['currencyCode']?.toString() : null) ??
            'INR';

    int totalItemCount = 0;
    double itemsSum = 0.0;
    double allocatedDiscount = 0.0;
    final Set<String> discountLabels = {};

    for (final rawItem in lineItems) {
      if (rawItem is! Map) continue;
      final qty = (rawItem['quantity'] as num?)?.toInt() ?? 1;
      totalItemCount += qty;

      final itemPrice = rawItem['totalPrice'] ?? rawItem['originalTotalPrice'];
      if (itemPrice != null) {
        itemsSum += _amountOf(itemPrice);
      }

      final allocations = (rawItem['discountAllocations'] as List?) ?? const [];
      for (final alloc in allocations) {
        if (alloc is! Map) continue;
        allocatedDiscount += _amountOf(alloc['allocatedAmount']);
        final app = alloc['discountApplication'];
        if (app is Map) {
          final label = (app['code'] ?? app['title'])?.toString().trim();
          if (label != null && label.isNotEmpty) {
            discountLabels.add(label);
          }
        }
      }
    }

    final orderDiscounts =
        (order['discountApplications']?['nodes'] as List?) ?? const [];
    for (final app in orderDiscounts) {
      if (app is Map) {
        final label = (app['code'] ?? app['title'])?.toString().trim();
        if (label != null && label.isNotEmpty) {
          discountLabels.add(label);
        }
      }
    }

    final subtotalAmount = itemsSum > 0
        ? itemsSum
        : _amountOf(order['subtotal'] ?? order['subtotalPrice'] ?? totalPrice);
    final shippingAmount = _amountOf(totalShipping);
    final taxAmount = _amountOf(totalTax);
    final totalAmount = _amountOf(totalPrice);

    double discountAmount = allocatedDiscount;
    if (discountAmount <= 0 &&
        (subtotalAmount + shippingAmount) > totalAmount + 0.01) {
      discountAmount = (subtotalAmount + shippingAmount) - totalAmount;
    }

    final discountLabel =
    discountLabels.isNotEmpty ? discountLabels.join(', ') : 'Discount';

    final shippingLineTitle =
    order['shippingLine']?['title']?.toString().trim();
    final shippingMethodTitle =
    (shippingLineTitle != null && shippingLineTitle.isNotEmpty)
        ? shippingLineTitle
        : (shippingAmount <= 0 ? 'Free Shipping' : 'Standard Shipping');

    final isPaid = (financialStatus ?? '').toUpperCase() == 'PAID';
    final paidAmount = isPaid ? totalAmount : 0.0;

    final addr = order['shippingAddress'] as Map<String, dynamic>?;
    final fullName = [
      addr?['firstName']?.toString() ?? '',
      addr?['lastName']?.toString() ?? '',
    ].where((s) => s.trim().isNotEmpty).join(' ');

    final addressLines = [
      if (fullName.isNotEmpty) fullName,
      if ((addr?['address1'] ?? '').toString().isNotEmpty)
        addr!['address1'].toString(),
      if ((addr?['address2'] ?? '').toString().isNotEmpty)
        addr!['address2'].toString(),
      [
        addr?['zip']?.toString() ?? '',
        addr?['city']?.toString() ?? '',
        addr?['province']?.toString() ?? '',
      ].where((s) => s.trim().isNotEmpty).join(' '),
      if ((addr?['country'] ?? '').toString().isNotEmpty)
        addr!['country'].toString(),
      if ((addr?['phoneNumber'] ?? '').toString().isNotEmpty)
        addr!['phoneNumber'].toString(),
    ].where((s) => s.trim().isNotEmpty).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              orderTitle,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Colors.black,
              ),
            ),
            if (shortDate.isNotEmpty)
              Text(
                'Confirmed $shortDate',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: Colors.black54,
                ),
              ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Real Backend Status + Tracking Card
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (statusDateText.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              statusDateText,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if ((financialStatus ?? '').isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3ED),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFFFD5C2)),
                        ),
                        child: Text(
                          financialStatus!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFF4D00),
                          ),
                        ),
                      ),
                  ],
                ),
                if (trackingNumber.isNotEmpty || trackingUrl.isNotEmpty) ...[
                  const Divider(height: 22, color: Color(0xFFEEEEEE)),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (trackingCompany.isNotEmpty)
                              Text(
                                trackingCompany,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black54,
                                ),
                              ),
                            if (trackingNumber.isNotEmpty)
                              Text(
                                'Tracking: $trackingNumber',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (trackingUrl.isNotEmpty)
                        OutlinedButton(
                          onPressed: () async {
                            final uri = Uri.tryParse(trackingUrl);
                            if (uri != null) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFFF4D00),
                            side: const BorderSide(color: Color(0xFFFF4D00)),
                          ),
                          child: const Text('Track'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. Items & Summary Card (Subtotal, Discount, Shipping, Total, Paid)
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...lineItems.map((rawItem) {
                  final item = Map<String, dynamic>.from(rawItem as Map);
                  final title = item['title']?.toString() ?? 'Item';
                  final variant = item['variantTitle']?.toString() ?? '';
                  final qty = item['quantity'] ?? 1;
                  final imgUrl = item['image']?['url']?.toString();
                  final itemPrice =
                      item['totalPrice'] ?? item['originalTotalPrice'];

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFE5E7EB),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: (imgUrl != null && imgUrl.isNotEmpty)
                                  ? Image.network(imgUrl, fit: BoxFit.cover)
                                  : const Icon(
                                Icons.inventory_2_outlined,
                                color: Colors.black38,
                              ),
                            ),
                            Positioned(
                              top: -6,
                              right: -6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: const BoxDecoration(
                                  color: Colors.black87,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$qty',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (variant.isNotEmpty &&
                                  variant.toLowerCase() != 'default title')
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    variant,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (itemPrice != null)
                          Text(
                            _formatMoney(itemPrice),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 20, color: Color(0xFFEEEEEE)),
                _summaryRow(
                  label: 'Subtotal',
                  middleText:
                  '$totalItemCount ${totalItemCount == 1 ? 'item' : 'items'}',
                  amountText: _formatAmount(subtotalAmount, currencyCode),
                ),
                if (discountAmount > 0 || discountLabels.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _summaryRow(
                    label: 'Discount',
                    middleText: discountLabel,
                    amountText: _formatAmount(-discountAmount, currencyCode),
                  ),
                ],
                const SizedBox(height: 10),
                _summaryRow(
                  label: 'Shipping',
                  middleText: shippingMethodTitle,
                  amountText: _formatAmount(shippingAmount, currencyCode),
                ),
                const SizedBox(height: 12),
                _summaryRow(
                  label: 'Total',
                  middleText: '',
                  amountText: _formatAmount(totalAmount, currencyCode),
                  isBold: true,
                ),
                if (taxAmount > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Including ${_formatMoney(totalTax)} in taxes',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
                const Divider(height: 24, thickness: 1, color: Color(0xFFEEEEEE)),
                _summaryRow(
                  label: 'Paid',
                  middleText: '',
                  amountText: _formatAmount(paidAmount, currencyCode),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. Contact, Shipping Address & Method Card
          _card(
            child: Column(
              children: [
                if (customerEmail != null && customerEmail!.isNotEmpty)
                  _infoRow('Contact', customerEmail!),
                if (addressLines.isNotEmpty) ...[
                  if (customerEmail != null && customerEmail!.isNotEmpty)
                    const Divider(height: 24, color: Color(0xFFEEEEEE)),
                  _infoRow('Ship to', addressLines.join('\n')),
                ],
                const Divider(height: 24, color: Color(0xFFEEEEEE)),
                _infoRow('Method', shippingMethodTitle),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: child,
    );
  }

  Widget _summaryRow({
    required String label,
    required String middleText,
    required String amountText,
    bool isBold = false,
  }) {
    final style = TextStyle(
      fontSize: 13.5,
      fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
      color: Colors.black87,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(label, style: style),
        ),
        Expanded(
          child: Text(
            middleText,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
              color: Colors.black54,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(amountText, style: style),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black54,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}