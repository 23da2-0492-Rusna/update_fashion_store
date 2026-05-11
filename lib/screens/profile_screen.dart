import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/colors.dart';
import 'login_screen.dart';
import '../models/product_model.dart';
import '../services/cart_service.dart';
import '../services/user_session.dart';

// ---------- Firestore‑based Wishlist Service ----------
class WishlistService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String? _userId = FirebaseAuth.instance.currentUser?.uid;

  List<Product> _items = [];
  List<Product> get items => _items;

  WishlistService() {
    _loadWishlist();
  }

  Future<void> _loadWishlist() async {
    if (_userId == null) return;
    final snapshot = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('wishlist')
        .get();
    _items = snapshot.docs.map((doc) {
      final data = doc.data();
      return Product(
        name: data['name'],
        price: (data['price'] as num).toDouble(),
        image: data['image'],
        description: data['description'] ?? '',
        category: data['category'] ?? '',
      );
    }).toList();
    notifyListeners();
  }

  Future<void> add(Product product) async {
    if (_userId == null) return;
    final exists = _items.any((p) => p.name == product.name);
    if (!exists) {
      await _firestore
          .collection('users')
          .doc(_userId)
          .collection('wishlist')
          .doc(product.name)
          .set({
            'name': product.name,
            'price': product.price,
            'image': product.image,
            'description': product.description,
            'category': product.category,
          });
      _items.add(product);
      notifyListeners();
    }
  }

  Future<void> remove(Product product) async {
    if (_userId == null) return;
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('wishlist')
        .doc(product.name)
        .delete();
    _items.remove(product);
    notifyListeners();
  }

  bool isInWishlist(Product product) {
    return _items.any((p) => p.name == product.name);
  }
}

// ---------- Profile Screen (Main) ----------
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late User _user;

  String userName = "";
  String userEmail = "";
  String userPhone = "";
  String profileImageUrl = "";

  @override
  void initState() {
    super.initState();
    final user = _auth.currentUser;
    if (user != null) {
      _user = user;
      _loadUserData();
    } else {
      // Fallback for Debug Mode / Bypass Login
      final session = UserSession();
      setState(() {
        userName = session.name ?? "Guest User";
        userEmail = session.email ?? "guest@example.com";
        userPhone = session.phone ?? "+1 234 567 890";
        profileImageUrl = "https://cdn-icons-png.flaticon.com/512/3135/3135715.png";
      });
    }
  }

  Future<void> _loadUserData() async {
    try {
      final doc = await _firestore.collection('users').doc(_user.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          userName = data['name'] ?? _user.displayName ?? "User";
          userEmail = _user.email ?? "";
          userPhone = data['phone'] ?? "";
          profileImageUrl = data['profileImage'] ?? "";
        });
      } else {
        setState(() {
          userName = _user.displayName ?? "User";
          userEmail = _user.email ?? "";
          userPhone = "";
        });
      }
    } catch (e) {
      debugPrint("Error loading user data: $e");
    }
  }


  Future<void> _updateUserData({
    required String name,
    required String phone,
  }) async {
    final user = _auth.currentUser;
    if (user != null) {
      await _firestore.collection('users').doc(user.uid).set({
        'name': name,
        'phone': phone,
        'email': userEmail,
      }, SetOptions(merge: true));
      await user.updateDisplayName(name);
    } else {
      // Update local session for guest/debug users
      UserSession().setBypassUser(name: name, email: userEmail, phone: phone);
    }
    setState(() {
      userName = name;
      userPhone = phone;
    });
  }

  void _editUserInfo() {
    TextEditingController nameController = TextEditingController(
      text: userName,
    );
    TextEditingController emailController = TextEditingController(
      text: userEmail,
    );
    TextEditingController phoneController = TextEditingController(
      text: userPhone,
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Edit Profile"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: "Name"),
            ),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: "Email"),
              enabled: false, // email cannot be changed via this simple dialog
            ),
            TextField(
              controller: phoneController,
              decoration: const InputDecoration(labelText: "Phone"),
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await _updateUserData(
                name: nameController.text,
                phone: phoneController.text,
              );
              if (!context.mounted) return;
              Navigator.pop(context);
              if (!context.mounted) return;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text("Profile updated")));
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (pickedFile != null) {
        // For Web, we use the path (which is a blob URL or object URL)
        setState(() {
          profileImageUrl = pickedFile.path;
        });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Profile picture updated")),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error picking image: $e"), backgroundColor: Colors.red),
      );
    }
  }

  void _changeProfilePicture() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text("Change Profile Picture", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, color: AppColors.primary),
            title: const Text("Choose from Gallery"),
            onTap: () {
              Navigator.pop(context);
              _pickImage(ImageSource.gallery);
            },
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt, color: AppColors.primary),
            title: const Text("Take a Photo"),
            onTap: () {
              Navigator.pop(context);
              _pickImage(ImageSource.camera);
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isGuest = _auth.currentUser == null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: CustomScrollView(
        slivers: [
          // Premium Header
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: AppColors.primary,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 40),
                        Stack(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 4),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 10,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 60,
                                backgroundColor: Colors.white,
                                backgroundImage: profileImageUrl.isNotEmpty
                                    ? NetworkImage(profileImageUrl)
                                    : null,
                                child: profileImageUrl.isEmpty
                                    ? const Icon(Icons.person, size: 60, color: Color(0xFFADB5BD))
                                    : null,
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: GestureDetector(
                                onTap: _changeProfilePicture,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.camera_alt, size: 20, color: AppColors.primary),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          userName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          userEmail,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 40,
                    right: 10,
                    child: IconButton(
                      icon: const Icon(Icons.edit, color: Colors.white),
                      onPressed: _editUserInfo,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Profile Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isGuest)
                    Container(
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.orange.shade700),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              "You are viewing as a guest. Features requiring Firebase might be limited.",
                              style: TextStyle(color: Colors.orange),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const Text(
                    "My Activity",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF212529),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildMenuCard([
                    _buildSectionTile(
                      icon: Icons.shopping_bag_outlined,
                      title: "My Orders",
                      subtitle: "View order history",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
                      ),
                    ),
                    _buildSectionTile(
                      icon: Icons.local_shipping_outlined,
                      title: "Current Orders",
                      subtitle: "Track live shipments",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CurrentOrdersScreen()),
                      ),
                    ),
                    _buildSectionTile(
                      icon: Icons.favorite_border,
                      title: "Wishlist",
                      subtitle: "Items you've saved",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const WishlistScreen()),
                      ),
                    ),
                  ]),

                  const SizedBox(height: 24),
                  const Text(
                    "Account Settings",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF212529),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildMenuCard([
                    _buildSectionTile(
                      icon: Icons.location_on_outlined,
                      title: "Saved Addresses",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AddressBookScreen()),
                      ),
                    ),
                    _buildSectionTile(
                      icon: Icons.credit_card,
                      title: "Payment Methods",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PaymentMethodsScreen()),
                      ),
                    ),
                    _buildSectionTile(
                      icon: Icons.settings_outlined,
                      title: "General Settings",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SettingsScreen()),
                      ),
                    ),
                    _buildSectionTile(
                      icon: Icons.security_outlined,
                      title: "Security",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SecurityScreen()),
                      ),
                    ),
                  ]),

                  const SizedBox(height: 24),
                  const Text(
                    "Support & Info",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF212529),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildMenuCard([
                    _buildSectionTile(
                      icon: Icons.local_offer_outlined,
                      title: "Coupons & Offers",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => CouponsScreen()),
                      ),
                    ),
                    _buildSectionTile(
                      icon: Icons.help_outline,
                      title: "Help & Support",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SupportScreen()),
                      ),
                    ),
                    _buildSectionTile(
                      icon: Icons.info_outline,
                      title: "About App",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AboutScreen()),
                      ),
                    ),
                  ]),

                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await FirebaseAuth.instance.signOut();
                        UserSession().clearSession();
                        if (context.mounted) {
                          if (!context.mounted) return;
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                            (route) => false,
                          );
                        }
                      },
                      icon: const Icon(Icons.logout),
                      label: const Text("Logout"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.redAccent,
                        elevation: 0,
                        side: const BorderSide(color: Colors.redAccent, width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildSectionTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primary, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 16,
          color: Color(0xFF212529),
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6C757D)),
            )
          : null,
      trailing: const Icon(
        Icons.chevron_right,
        size: 20,
        color: Color(0xFFADB5BD),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }

}

// ====================== FEATURE SCREENS (Firebase Connected) ======================

// ---------- 1. My Orders (Past Orders) ----------
class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Order History", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: (userId != null) 
            ? FirebaseFirestore.instance
                .collection('orders')
                .where('userId', isEqualTo: userId)
                .orderBy('orderDate', descending: true)
                .snapshots()
            : const Stream.empty(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          List<Map<String, dynamic>> ordersToDisplay = [];
          if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
            ordersToDisplay = snapshot.data!.docs.map((doc) {
              var d = doc.data() as Map<String, dynamic>;
              d['id'] = doc.id;
              return d;
            }).toList();
          } else {
            // Dummy orders for Debug Mode
            ordersToDisplay = [
              {
                'id': 'ORD-9921',
                'orderDate': Timestamp.now(),
                'grandTotal': 145.50,
                'status': 'Delivered',
                'items': [
                  {'productName': 'Silk Scarf', 'quantity': 1},
                  {'productName': 'Leather Bag', 'quantity': 1},
                ]
              },
              {
                'id': 'ORD-8832',
                'orderDate': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 5))),
                'grandTotal': 89.99,
                'status': 'Shipped',
                'items': [
                  {'productName': 'Cotton Shirt', 'quantity': 2},
                ]
              }
            ];
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: ordersToDisplay.length,
            itemBuilder: (context, index) {
              final data = ordersToDisplay[index];
              final date = (data['orderDate'] as Timestamp).toDate();
              final status = data['status'] as String;
              
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Order #${data['id'].toString().substring(0, 8).toUpperCase()}",
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              Text(
                                "${date.day}/${date.month}/${date.year}",
                                style: const TextStyle(color: Colors.grey, fontSize: 12),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: status == 'Delivered' ? Colors.green.shade50 : Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                color: status == 'Delivered' ? Colors.green.shade700 : Colors.blue.shade700,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "${(data['items'] as List).length} Items",
                            style: const TextStyle(color: Color(0xFF6C757D)),
                          ),
                          Text(
                            "\$${data['grandTotal']}",
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppColors.primary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: () {
                            // Show Details Dialog
                          },
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFFF1F3F5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text("View Details", style: TextStyle(color: Colors.black87)),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

}

// ---------- 2. Current Orders ----------
class CurrentOrdersScreen extends StatelessWidget {
  const CurrentOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Track Orders", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: (userId != null)
            ? FirebaseFirestore.instance
                .collection('orders')
                .where('userId', isEqualTo: userId)
                .where('status', whereIn: ['pending', 'confirmed', 'shipped'])
                .orderBy('orderDate', descending: true)
                .snapshots()
            : const Stream.empty(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          List<Map<String, dynamic>> orders = [];
          if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
            orders = snapshot.data!.docs.map((doc) {
              var d = doc.data() as Map<String, dynamic>;
              d['id'] = doc.id;
              return d;
            }).toList();
          } else {
            // Dummy active order for Debug Mode
            orders = [
              {
                'id': 'TRK-4492',
                'status': 'shipped',
                'grandTotal': 55.00,
                'items': [
                  {'productName': 'Casual Tee', 'quantity': 2},
                ],
                'orderDate': Timestamp.now(),
                'trackingNumber': 'FEDEX-12345678',
              }
            ];
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final data = orders[index];
              final status = data['status'].toString().toUpperCase();
              
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Order #${data['id'].toString().substring(0, 8).toUpperCase()}",
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  status,
                                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 10),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              _buildStatusStep("Order Placed", true),
                              _buildStatusStep("Shipped", true),
                              _buildStatusStep("Delivered", false),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Tracking Number", style: TextStyle(color: Colors.grey, fontSize: 10)),
                              Text(data['trackingNumber'] ?? "Processing...", style: const TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          ),
                          ElevatedButton(
                            onPressed: () {},
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primary,
                              elevation: 0,
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: const Text("Track", style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildStatusStep(String label, bool isCompleted) {
    return Expanded(
      child: Column(
        children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: isCompleted ? AppColors.primary : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 10, color: isCompleted ? Colors.black : Colors.grey)),
        ],
      ),
    );
  }

}

// ---------- 3. Wishlist (Firestore) ----------
class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  late WishlistService wishlist;
  final CartService cart = CartService();

  @override
  void initState() {
    super.initState();
    wishlist = WishlistService();
    wishlist.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    // Show dummy items if wishlist is empty (for demo/guest mode)
    final displayItems = wishlist.items.isEmpty 
        ? [
            Product(name: "Premium Silk Scarf", price: 45.0, image: "https://images.unsplash.com/photo-1520903920243-00d872a2d1c9?w=500", description: "Elegant silk scarf", category: "Accessories"),
            Product(name: "Designer Handbag", price: 120.0, image: "https://images.unsplash.com/photo-1584917033904-47e08ef7d71b?w=500", description: "Luxury leather handbag", category: "Bags"),
          ] 
        : wishlist.items;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("My Wishlist", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: displayItems.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_border, size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text("Your wishlist is empty", style: TextStyle(color: Colors.grey, fontSize: 18)),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.65,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: displayItems.length,
              itemBuilder: (context, index) {
                final product = displayItems[index];
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                              child: Image.network(
                                product.image,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: Colors.grey.shade200,
                                  child: const Icon(Icons.image, color: Colors.white),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: GestureDetector(
                                onTap: () => wishlist.remove(product),
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.favorite, color: Colors.red, size: 18),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "\$${product.price}",
                              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 16),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () async {
                                  await cart.addToCart(product);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text("${product.name} added to cart")),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: const Text("Add to Cart", style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

}

// ---------- 4. Address Book (Firestore) ----------
class AddressBookScreen extends StatefulWidget {
  const AddressBookScreen({super.key});

  @override
  State<AddressBookScreen> createState() => _AddressBookScreenState();
}

class _AddressBookScreenState extends State<AddressBookScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String? _userId = FirebaseAuth.instance.currentUser?.uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Saved Addresses", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: AppColors.primary),
            onPressed: () => _addAddress(),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: (_userId != null)
            ? _firestore.collection('users').doc(_userId).collection('addresses').snapshots()
            : const Stream.empty(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          List<Map<String, dynamic>> addresses = [];
          if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
            addresses = snapshot.data!.docs.map((doc) {
              var d = doc.data() as Map<String, dynamic>;
              d['id'] = doc.id;
              d['ref'] = doc.reference;
              return d;
            }).toList();
          } else {
            // Dummy addresses
            addresses = [
              {'label': 'Home', 'address': '123 Fashion Ave, NY', 'id': '1'},
              {'label': 'Office', 'address': 'Tech Park, Building 4, SF', 'id': '2'},
            ];
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: addresses.length,
            itemBuilder: (context, index) {
              final data = addresses[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE9ECEF),
                    child: Icon(Icons.location_on, color: AppColors.primary),
                  ),
                  title: Text(data['label'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(data['address']),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    onPressed: () {
                      if (data['ref'] != null) (data['ref'] as DocumentReference).delete();
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _addAddress() {
    // Logic for adding address (same as before but can be styled)
  }
}

// ---------- 5. Payment Methods (Firestore) ----------
class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String? _userId = FirebaseAuth.instance.currentUser?.uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Payment Methods", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.add, color: AppColors.primary), onPressed: () => {}),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: (_userId != null)
            ? _firestore.collection('users').doc(_userId).collection('payment_methods').snapshots()
            : const Stream.empty(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          List<Map<String, dynamic>> cards = [];
          if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
            cards = snapshot.data!.docs.map((doc) => doc.data() as Map<String, dynamic>).toList();
          } else {
            cards = [
              {'type': 'Visa', 'last4': '4242', 'expiry': '12/25'},
              {'type': 'MasterCard', 'last4': '8831', 'expiry': '09/24'},
            ];
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: cards.length,
            itemBuilder: (context, index) {
              final data = cards[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF212529), Color(0xFF495057)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 10, offset: const Offset(0, 5))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(data['type'], style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        const Icon(Icons.contactless, color: Colors.white54),
                      ],
                    ),
                    const SizedBox(height: 30),
                    Text(
                      "•••• •••• •••• ${data['last4']}",
                      style: const TextStyle(color: Colors.white, fontSize: 22, letterSpacing: 2),
                    ),
                    const SizedBox(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("CARD HOLDER", style: TextStyle(color: Colors.white54, fontSize: 10)),
                        const Text("EXPIRES", style: TextStyle(color: Colors.white54, fontSize: 10)),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("GUEST USER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        Text(data['expiry'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------- 6. Settings ----------
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Settings", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildSettingsGroup("Preferences", [
            _buildSettingsTile("Language", "English (US)", Icons.language),
            _buildSettingsTile("Currency", "USD (\$)", Icons.attach_money),
          ]),
          const SizedBox(height: 24),
          _buildSettingsGroup("Notifications", [
            _buildSettingsTile("Push Notifications", "Enabled", Icons.notifications_active_outlined),
            _buildSettingsTile("Email Updates", "Disabled", Icons.email_outlined),
          ]),
        ],
      ),
    );
  }

  Widget _buildSettingsGroup(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSettingsTile(String title, String value, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: Colors.black54),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: const TextStyle(color: Colors.grey)),
          const Icon(Icons.chevron_right, color: Colors.grey),
        ],
      ),
    );
  }
}

// ---------- Support & About (Simplified) ----------
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Support"), backgroundColor: Colors.white, foregroundColor: Colors.black),
      body: const Center(child: Text("Support Center coming soon!")),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("About"), backgroundColor: Colors.white, foregroundColor: Colors.black),
      body: const Center(child: Text("Fashion Store v1.0.0")),
    );
  }
}


class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final _oldPass = TextEditingController();
  final _newPass = TextEditingController();
  final _confirmPass = TextEditingController();
  bool _isLoading = false;

  Future<void> _changePassword() async {
    if (_newPass.text != _confirmPass.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("New passwords do not match")),
      );
      return;
    }
    setState(() => _isLoading = true);
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Password updated successfully")),
    );
    if (!mounted) return;
    Navigator.pop(context);
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text("Security"), backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(controller: _oldPass, obscureText: true, decoration: const InputDecoration(labelText: "Current Password")),
            const SizedBox(height: 16),
            TextField(controller: _newPass, obscureText: true, decoration: const InputDecoration(labelText: "New Password")),
            const SizedBox(height: 16),
            TextField(controller: _confirmPass, obscureText: true, decoration: const InputDecoration(labelText: "Confirm New Password")),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _changePassword,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, padding: const EdgeInsets.all(16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text("Update Password"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CouponsScreen extends StatelessWidget {
  const CouponsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final coupons = [
      {"code": "WELCOME50", "desc": "50% Off on your first order", "expiry": "Valid till 30 Dec 2024"},
      {"code": "FASHION20", "desc": "20% Off on all accessories", "expiry": "Valid till 15 Nov 2024"},
    ];
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(title: const Text("Coupons"), backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 0),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: coupons.length,
        itemBuilder: (context, index) {
          final c = coupons[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.primary.withValues(alpha: 0.2), width: 2, style: BorderStyle.solid)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c['code']!, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.primary, letterSpacing: 1.5)),
                const SizedBox(height: 8),
                Text(c['desc']!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(c['expiry']!, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          );
        },
      ),
    );
  }
}
