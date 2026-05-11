import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/product_model.dart';
import 'user_session.dart';

// Model representing a cart item stored in Firestore
class CartItem {
  final String id; // Firestore document ID
  final String productName;
  final double price;
  final String imageUrl;
  final int quantity;

  CartItem({
    required this.id,
    required this.productName,
    required this.price,
    required this.imageUrl,
    required this.quantity,
  });
}

class CartService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // -- IN-MEMORY FALLBACK FOR GUESTS --
  static final List<CartItem> _memoryCart = [];
  static final StreamController<List<CartItem>> _memoryController = StreamController<List<CartItem>>.broadcast();

  String? get _firebaseUid => FirebaseAuth.instance.currentUser?.uid;
  bool get _isGuest => _firebaseUid == null;

  // Reference to this user's cart subcollection
  CollectionReference get _cartCollection {
    return _firestore.collection('users').doc(_firebaseUid).collection('cart');
  }

  // Real‑time stream of cart items
  Stream<List<CartItem>> get cartItemsStream {
    if (_isGuest) {
      // Return memory stream and immediately push current state
      Timer.run(() => _memoryController.add(List.from(_memoryCart)));
      return _memoryController.stream;
    }
    return _cartCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return CartItem(
          id: doc.id,
          productName: data['productName'],
          price: (data['price'] as num).toDouble(),
          imageUrl: data['imageUrl'],
          quantity: data['quantity'],
        );
      }).toList();
    });
  }

  // Add a product to cart (if already exists, increase quantity)
  Future<void> addToCart(Product product, {int quantity = 1}) async {
    if (_isGuest) {
      final index = _memoryCart.indexWhere((item) => item.productName == product.name);
      if (index != -1) {
        final existing = _memoryCart[index];
        _memoryCart[index] = CartItem(
          id: existing.id,
          productName: existing.productName,
          price: existing.price,
          imageUrl: existing.imageUrl,
          quantity: existing.quantity + quantity,
        );
      } else {
        _memoryCart.add(CartItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          productName: product.name,
          price: product.price,
          imageUrl: product.image,
          quantity: quantity,
        ));
      }
      _memoryController.add(List.from(_memoryCart));
      return;
    }

    final existing = await _cartCollection
        .where('productName', isEqualTo: product.name)
        .get();

    if (existing.docs.isNotEmpty) {
      // Product already in cart → update quantity
      final doc = existing.docs.first;
      final currentQty = doc['quantity'];
      await doc.reference.update({'quantity': currentQty + quantity});
    } else {
      // New product
      await _cartCollection.add({
        'productName': product.name,
        'price': product.price,
        'imageUrl': product.image,
        'quantity': quantity,
      });
    }
  }

  // Remove an item completely
  Future<void> removeFromCart(String itemId) async {
    if (_isGuest) {
      _memoryCart.removeWhere((item) => item.id == itemId);
      _memoryController.add(List.from(_memoryCart));
      return;
    }
    await _cartCollection.doc(itemId).delete();
  }

  // Update quantity of an existing item (if newQuantity < 1, remove it)
  Future<void> updateQuantity(String itemId, int newQuantity) async {
    if (_isGuest) {
      if (newQuantity < 1) {
        await removeFromCart(itemId);
      } else {
        final index = _memoryCart.indexWhere((item) => item.id == itemId);
        if (index != -1) {
          final existing = _memoryCart[index];
          _memoryCart[index] = CartItem(
            id: existing.id,
            productName: existing.productName,
            price: existing.price,
            imageUrl: existing.imageUrl,
            quantity: newQuantity,
          );
          _memoryController.add(List.from(_memoryCart));
        }
      }
      return;
    }
    if (newQuantity < 1) {
      await removeFromCart(itemId);
    } else {
      await _cartCollection.doc(itemId).update({'quantity': newQuantity});
    }
  }

  // Clear entire cart
  Future<void> clearCart() async {
    if (_isGuest) {
      _memoryCart.clear();
      _memoryController.add([]);
      return;
    }
    final snapshot = await _cartCollection.get();
    for (var doc in snapshot.docs) {
      await doc.reference.delete();
    }
  }

  // Optional: get total price (as a Future – not streamed)
  Future<double> getTotalPrice() async {
    if (_isGuest) {
      double total = 0;
      for (var item in _memoryCart) {
        total += item.price * item.quantity;
      }
      return total;
    }
    final snapshot = await _cartCollection.get();
    double total = 0;
    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      total += (data['price'] as num).toDouble() * data['quantity'];
    }
    return total;
  }
}
