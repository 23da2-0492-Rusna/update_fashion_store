import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/cart_service.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final CartService cartService = CartService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String? _userId = FirebaseAuth.instance.currentUser?.uid;

  // ---------- Form keys & controllers ----------
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _zipController = TextEditingController();
  final _phoneController = TextEditingController();
  final _promoController = TextEditingController();

  // ---------- Checkout options ----------
  String _shippingMethod = "standard"; // standard / express
  String _paymentMethod = "cod"; // cod / card / upi
  bool _useSameAddressForBilling = true;
  bool _isGuestCheckout = false;
  bool _saveAddressForFuture = false;
  double _discountPercent = 0.0;
  String? _appliedPromoCode;
  String? _promoError;
  bool _isPlacingOrder = false;

  // ---------- Computed values from cart items ----------
  double _subtotal = 0.0;
  double _shippingCost = 5.0;
  double _discountAmount = 0.0;
  double _grandTotal = 0.0;

  // ---------- Apply promo code ----------
  void _applyPromo() {
    final code = _promoController.text.trim().toUpperCase();
    if (code == "SAVE10") {
      setState(() {
        _discountPercent = 10.0;
        _appliedPromoCode = code;
        _promoError = null;
        _updateTotals();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("10% discount applied!")));
    } else if (code == "SAVE20") {
      setState(() {
        _discountPercent = 20.0;
        _appliedPromoCode = code;
        _promoError = null;
        _updateTotals();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("20% discount applied!")));
    } else if (code.isNotEmpty) {
      setState(() {
        _promoError = "Invalid promo code";
      });
    } else {
      setState(() {
        _promoError = null;
      });
    }
  }

  void _updateTotals() {
    _discountAmount = _subtotal * (_discountPercent / 100);
    _grandTotal = _subtotal + _shippingCost - _discountAmount;
  }

  // ---------- Place order to Firestore ----------
  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isPlacingOrder = true);

    try {
      // Get current cart items from stream (we'll pass the latest items)
      final cartSnapshot = await cartService.cartItemsStream.first;
      if (cartSnapshot.isEmpty) {
        throw Exception("Cart is empty");
      }

      // Prepare order data
      final orderData = {
        'userId': _userId,
        'orderDate': FieldValue.serverTimestamp(),
        'customer': {
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'email': _isGuestCheckout
              ? null
              : FirebaseAuth.instance.currentUser?.email,
        },
        'shippingAddress': {
          'address': _addressController.text.trim(),
          'city': _cityController.text.trim(),
          'zip': _zipController.text.trim(),
        },
        'billingAddress': _useSameAddressForBilling
            ? {
                'address': _addressController.text.trim(),
                'city': _cityController.text.trim(),
                'zip': _zipController.text.trim(),
              }
            : null,
        'shippingMethod': _shippingMethod,
        'paymentMethod': _paymentMethod,
        'promoCode': _appliedPromoCode,
        'discountPercent': _discountPercent,
        'items': cartSnapshot.map((item) {
          return {
            'productName': item.productName,
            'price': item.price,
            'imageUrl': item.imageUrl,
            'quantity': item.quantity,
            'subtotal': item.price * item.quantity,
          };
        }).toList(),
        'subtotal': _subtotal,
        'shippingCost': _shippingCost,
        'discountAmount': _discountAmount,
        'grandTotal': _grandTotal,
        'status':
            'pending', // pending, confirmed, shipped, delivered, cancelled
      };

      // Save order to Firestore
      await _firestore.collection('orders').add(orderData);

      // Optionally save address for future
      if (_saveAddressForFuture && _userId != null) {
        await _firestore.collection('users').doc(_userId).set({
          'savedAddress': {
            'address': _addressController.text.trim(),
            'city': _cityController.text.trim(),
            'zip': _zipController.text.trim(),
          },
        }, SetOptions(merge: true));
      }

      // Clear cart after successful order
      await cartService.clearCart();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Order placed successfully!")),
        );
        // Navigate to home and clear all previous routes
        Navigator.popUntil(context, (route) => route.isFirst);
        Navigator.pushReplacementNamed(context, '/home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error placing order: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPlacingOrder = false);
    }
  }

  // ---------- Build UI ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Checkout"),
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_cart),
            onPressed: () => Navigator.pop(context),
            tooltip: "Edit Cart",
          ),
        ],
      ),
      body: StreamBuilder<List<CartItem>>(
        stream: cartService.cartItemsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }
          final cartItems = snapshot.data ?? [];
          if (cartItems.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shopping_cart, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text("Your cart is empty", style: TextStyle(fontSize: 18)),
                ],
              ),
            );
          }

          // Calculate totals from actual cart items
          _subtotal = 0;
          for (var item in cartItems) {
            _subtotal += item.price * item.quantity;
          }
          _shippingCost = _shippingMethod == "standard" ? 5.0 : 10.0;
          _discountAmount = _subtotal * (_discountPercent / 100);
          _grandTotal = _subtotal + _shippingCost - _discountAmount;

          return Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---------- Progress Indicator ----------
                  const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green),
                      SizedBox(width: 4),
                      Text(
                        "Cart",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(width: 20),
                      Icon(Icons.location_on, color: Colors.blue),
                      SizedBox(width: 4),
                      Text(
                        "Shipping",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(width: 20),
                      Icon(Icons.payment, color: Colors.grey),
                      SizedBox(width: 4),
                      Text("Payment"),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ---------- Order Summary ----------
                  const Text(
                    "Order Summary",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: cartItems.length,
                    itemBuilder: (context, index) {
                      final item = cartItems[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: Image.network(
                            item.imageUrl,
                            width: 50,
                            height: 50,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.image),
                          ),
                          title: Text(item.productName),
                          subtitle: Text(
                            "Qty: ${item.quantity}   \$${item.price} each",
                          ),
                          trailing: Text(
                            "\$${(item.price * item.quantity).toStringAsFixed(2)}",
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      );
                    },
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Subtotal:", style: TextStyle(fontSize: 16)),
                      Text(
                        "\$${_subtotal.toStringAsFixed(2)}",
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // ---------- Shipping Method ----------
                  const Text(
                    "Shipping Method",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text("Standard (\$5)"),
                          subtitle: const Text("3-5 business days"),
                          value: "standard",
                          groupValue: _shippingMethod,
                          onChanged: (val) {
                            setState(() {
                              _shippingMethod = val!;
                              _shippingCost = _shippingMethod == "standard"
                                  ? 5.0
                                  : 10.0;
                              _updateTotals();
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text("Express (\$10)"),
                          subtitle: const Text("1-2 business days"),
                          value: "express",
                          groupValue: _shippingMethod,
                          onChanged: (val) {
                            setState(() {
                              _shippingMethod = val!;
                              _shippingCost = _shippingMethod == "standard"
                                  ? 5.0
                                  : 10.0;
                              _updateTotals();
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ---------- Shipping Details ----------
                  const Text(
                    "Shipping Details",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: "Full Name",
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? "Enter full name" : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressController,
                    decoration: const InputDecoration(
                      labelText: "Address",
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? "Enter address" : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cityController,
                          decoration: const InputDecoration(
                            labelText: "City",
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              v == null || v.isEmpty ? "City required" : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _zipController,
                          decoration: const InputDecoration(
                            labelText: "ZIP Code",
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              v == null || v.isEmpty ? "ZIP required" : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    decoration: const InputDecoration(
                      labelText: "Phone Number",
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        v == null || v.isEmpty ? "Phone required" : null,
                  ),
                  const SizedBox(height: 16),

                  // ---------- Billing Address ----------
                  CheckboxListTile(
                    title: const Text("Billing address same as shipping"),
                    value: _useSameAddressForBilling,
                    onChanged: (val) =>
                        setState(() => _useSameAddressForBilling = val!),
                  ),
                  if (!_useSameAddressForBilling) ...[
                    const SizedBox(height: 8),
                    const Text(
                      "Billing Address",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextFormField(
                      decoration: const InputDecoration(
                        labelText: "Billing Address",
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            decoration: const InputDecoration(
                              labelText: "Billing City",
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            decoration: const InputDecoration(
                              labelText: "Billing ZIP",
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),

                  // ---------- Payment Options ----------
                  const Text(
                    "Payment Method",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Column(
                    children: [
                      RadioListTile<String>(
                        title: const Text("Cash on Delivery (COD)"),
                        value: "cod",
                        groupValue: _paymentMethod,
                        onChanged: (val) =>
                            setState(() => _paymentMethod = val!),
                      ),
                      RadioListTile<String>(
                        title: const Text("Credit / Debit Card"),
                        value: "card",
                        groupValue: _paymentMethod,
                        onChanged: (val) =>
                            setState(() => _paymentMethod = val!),
                      ),
                      RadioListTile<String>(
                        title: const Text("UPI / Wallet"),
                        value: "upi",
                        groupValue: _paymentMethod,
                        onChanged: (val) =>
                            setState(() => _paymentMethod = val!),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ---------- Promo Code ----------
                  const Text(
                    "Promo Code",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _promoController,
                          decoration: InputDecoration(
                            hintText: "SAVE10 or SAVE20",
                            border: const OutlineInputBorder(),
                            errorText: _promoError,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _applyPromo,
                        child: const Text("Apply"),
                      ),
                    ],
                  ),
                  if (_discountPercent > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        "$_discountPercent% discount applied!",
                        style: const TextStyle(color: Colors.green),
                      ),
                    ),
                  const SizedBox(height: 16),

                  // ---------- Guest Checkout & Save Address ----------
                  Row(
                    children: [
                      Expanded(
                        child: CheckboxListTile(
                          title: const Text("Checkout as Guest"),
                          value: _isGuestCheckout,
                          onChanged: (val) =>
                              setState(() => _isGuestCheckout = val!),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                      ),
                      Expanded(
                        child: CheckboxListTile(
                          title: const Text("Save address for future"),
                          value: _saveAddressForFuture,
                          onChanged: (val) =>
                              setState(() => _saveAddressForFuture = val!),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ---------- Secure Payment Indicator ----------
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.lock, color: Colors.green),
                        SizedBox(width: 8),
                        Text(
                          "Secure Checkout",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Spacer(),
                        Icon(Icons.verified_user, color: Colors.green),
                        SizedBox(width: 4),
                        Text("SSL Encrypted"),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ---------- Final Total & Place Order ----------
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Subtotal:",
                              style: TextStyle(fontSize: 16),
                            ),
                            Text("\$${_subtotal.toStringAsFixed(2)}"),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Shipping:",
                              style: TextStyle(fontSize: 16),
                            ),
                            Text("\$${_shippingCost.toStringAsFixed(2)}"),
                          ],
                        ),
                        if (_discountAmount > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Discount:",
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.red,
                                  ),
                                ),
                                Text(
                                  "-\$${_discountAmount.toStringAsFixed(2)}",
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Total:",
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              "\$${_grandTotal.toStringAsFixed(2)}",
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isPlacingOrder ? null : _placeOrder,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            child: _isPlacingOrder
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    "Place Order",
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ---------- Upsell / Cross-sell ----------
                  const Text(
                    "You may also like",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: 3,
                      itemBuilder: (context, index) {
                        return Card(
                          margin: const EdgeInsets.only(right: 12),
                          child: Container(
                            width: 100,
                            padding: const EdgeInsets.all(8),
                            child: const Column(
                              children: [
                                Icon(Icons.image, size: 50),
                                SizedBox(height: 4),
                                Text(
                                  "Sample Item",
                                  style: TextStyle(fontSize: 12),
                                ),
                                Text(
                                  "\$25",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
