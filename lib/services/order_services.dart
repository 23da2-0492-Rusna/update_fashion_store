import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class OrderItem {
  final String productName;
  final double price;
  final int quantity;
  final String imageUrl;

  OrderItem({
    required this.productName,
    required this.price,
    required this.quantity,
    required this.imageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'productName': productName,
      'price': price,
      'quantity': quantity,
      'imageUrl': imageUrl,
    };
  }

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      productName: map['productName'],
      price: (map['price'] as num).toDouble(),
      quantity: map['quantity'],
      imageUrl: map['imageUrl'],
    );
  }
}

class Order {
  final String id;
  final DateTime date;
  final double total;
  final String
  status; // "pending", "confirmed", "shipped", "delivered", "cancelled"
  final String? trackingNumber;
  final List<OrderItem> items;

  Order({
    required this.id,
    required this.date,
    required this.total,
    required this.status,
    this.trackingNumber,
    required this.items,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(date),
      'total': total,
      'status': status,
      'trackingNumber': trackingNumber,
      'items': items.map((i) => i.toMap()).toList(),
    };
  }

  factory Order.fromMap(String id, Map<String, dynamic> map) {
    return Order(
      id: id,
      date: (map['date'] as Timestamp).toDate(),
      total: (map['total'] as num).toDouble(),
      status: map['status'],
      trackingNumber: map['trackingNumber'],
      items: (map['items'] as List)
          .map((item) => OrderItem.fromMap(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  // Reference to user's orders subcollection
  CollectionReference get _ordersCollection {
    return _firestore.collection('users').doc(_userId).collection('orders');
  }

  // Stream of all orders (newest first)
  Stream<List<Order>> getAllOrdersStream() {
    if (_userId == null) return Stream.value([]);
    return _ordersCollection
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) =>
                    Order.fromMap(doc.id, doc.data() as Map<String, dynamic>),
              )
              .toList(),
        );
  }

  // Stream of current orders (not delivered or cancelled)
  Stream<List<Order>> getCurrentOrdersStream() {
    if (_userId == null) return Stream.value([]);
    return _ordersCollection
        .where('status', whereIn: ['pending', 'confirmed', 'shipped'])
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) =>
                    Order.fromMap(doc.id, doc.data() as Map<String, dynamic>),
              )
              .toList(),
        );
  }

  // Stream of past orders (delivered or cancelled)
  Stream<List<Order>> getPastOrdersStream() {
    if (_userId == null) return Stream.value([]);
    return _ordersCollection
        .where('status', whereIn: ['delivered', 'cancelled'])
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) =>
                    Order.fromMap(doc.id, doc.data() as Map<String, dynamic>),
              )
              .toList(),
        );
  }

  // Add a new order
  Future<void> addOrder(Order order) async {
    if (_userId == null) throw Exception('User not logged in');
    await _ordersCollection.doc(order.id).set(order.toMap());
  }

  // Update order status (and optionally tracking number)
  Future<void> updateOrderStatus(
    String orderId,
    String newStatus, {
    String? trackingNumber,
  }) async {
    if (_userId == null) return;
    final data = <String, dynamic>{'status': newStatus};
    if (trackingNumber != null) data['trackingNumber'] = trackingNumber;
    await _ordersCollection.doc(orderId).update(data);
  }

  // Get a single order by ID (if needed)
  Future<Order?> getOrder(String orderId) async {
    if (_userId == null) return null;
    final doc = await _ordersCollection.doc(orderId).get();
    if (!doc.exists) return null;
    return Order.fromMap(doc.id, doc.data() as Map<String, dynamic>);
  }

  // Cancel an order (only if status is pending or confirmed)
  Future<void> cancelOrder(String orderId) async {
    final order = await getOrder(orderId);
    if (order != null &&
        (order.status == 'pending' || order.status == 'confirmed')) {
      await updateOrderStatus(orderId, 'cancelled');
    } else {
      throw Exception('Order cannot be cancelled');
    }
  }
}
