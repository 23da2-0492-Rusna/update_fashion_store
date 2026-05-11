import 'package:flutter/material.dart';
import '../models/product_model.dart';
import '../utils/colors.dart';
import '../services/cart_service.dart';
import 'cart_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final CartService cartService = CartService();

  String selectedSize = "M";
  String selectedColor = "Red";
  int quantity = 1;
  bool isWishlisted = false;
  bool _isAddingToCart = false; // for loading state

  final List<String> sizes = ["S", "M", "L", "XL"];
  final List<String> colors = ["Red", "Blue", "Black", "White"];

  final List<Map<String, dynamic>> reviews = [
    {
      "name": "Afser Ahmed",
      "rating": 5,
      "comment": "Amazing quality! Highly recommend.",
      "date": "2026-03-15",
    },
    {
      "name": "sangkavika",
      "rating": 4,
      "comment": "Very nice and good quality.",
      "date": "2024-03-10",
    },
    {
      "name": "Faslinaa",
      "rating": 5,
      "comment": "Fast delivery and perfect fit.",
      "date": "2024-03-05",
    },
  ];

  List<String> get imageGallery => [
    widget.product.image,
    widget.product.image,
    widget.product.image,
  ];
  List<Product> get relatedProducts => [];

  Future<void> _addToCart({bool buyNow = false}) async {
    if (_isAddingToCart) return;
    setState(() => _isAddingToCart = true);

    try {
      // Use Firebase cart service with quantity parameter
      await cartService.addToCart(widget.product, quantity: quantity);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("$quantity item(s) added to cart")),
      );

      if (buyNow) {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CartScreen()),
        );
      } else {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CartScreen()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error adding to cart: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isAddingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.secondary,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(
                icon: Icon(
                  isWishlisted ? Icons.favorite : Icons.favorite_border,
                  color: Colors.white,
                ),
                onPressed: () => setState(() => isWishlisted = !isWishlisted),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(background: _buildImageGallery()),
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.product.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "Fashion Store Brand",
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Row(
                          children: List.generate(
                            5,
                            (i) => Icon(
                              i < 4 ? Icons.star : Icons.star_half,
                              color: Colors.orange,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          "4.5 (128 reviews)",
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "\$${widget.product.price}",
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        "In Stock",
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      "Size:",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      children: sizes
                          .map(
                            (size) => ChoiceChip(
                              label: Text(size),
                              selected: selectedSize == size,
                              onSelected: (selected) =>
                                  setState(() => selectedSize = size),
                              selectedColor: AppColors.accent,
                              backgroundColor: Colors.grey.shade200,
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Color:",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      children: colors
                          .map(
                            (color) => ChoiceChip(
                              label: Text(color),
                              selected: selectedColor == color,
                              onSelected: (selected) =>
                                  setState(() => selectedColor = color),
                              selectedColor: AppColors.accent,
                              backgroundColor: Colors.grey.shade200,
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Text(
                          "Quantity:",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(width: 20),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () {
                            setState(() {
                              if (quantity > 1) quantity--;
                            });
                          },
                        ),
                        Text(
                          quantity.toString(),
                          style: const TextStyle(fontSize: 18),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => setState(() => quantity++),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isAddingToCart
                                ? null
                                : () => _addToCart(buyNow: false),
                            icon: _isAddingToCart
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.shopping_cart),
                            label: const Text("Add to Cart"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isAddingToCart
                                ? null
                                : () => _addToCart(buyNow: true),
                            icon: _isAddingToCart
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.flash_on),
                            label: const Text("Buy Now"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      "Description",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.product.description,
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Specifications",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildSpecificationRow("Material", "Cotton/Polyester"),
                    _buildSpecificationRow("Care", "Machine wash cold"),
                    _buildSpecificationRow("Fit", "Regular"),
                    const SizedBox(height: 16),
                    const Text(
                      "Delivery & Returns",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildInfoTile(
                      Icons.local_shipping,
                      "Free shipping on orders over \$50",
                      "Estimated delivery: 3-5 days",
                    ),
                    _buildInfoTile(
                      Icons.replay,
                      "30-day return policy",
                      "Easy returns within 30 days",
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Customer Reviews",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...reviews
                        .map((review) => _buildReviewCard(review))
                        ,
                    const SizedBox(height: 16),
                    if (relatedProducts.isNotEmpty) ...[
                      const Text(
                        "You May Also Like",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 200,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: relatedProducts.length,
                          itemBuilder: (context, index) =>
                              _buildRelatedProductCard(relatedProducts[index]),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  // ✅ Fixed image gallery – full image, comfortable size (height 280), no crop
  Widget _buildImageGallery() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _FullScreenImageGallery(images: imageGallery),
          ),
        );
      },
      child: Container(
        height: 280,
        width: double.infinity,
        color: Colors.grey.shade100,
        child: PageView.builder(
          itemCount: imageGallery.length,
          itemBuilder: (context, index) {
            return Center(
              child: Image.network(
                imageGallery[index],
                fit: BoxFit.contain,
                width: double.infinity,
                height: 280,
                errorBuilder: (ctx, err, _) =>
                    const Icon(Icons.image, size: 80),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSpecificationRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 30, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> review) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  review["name"],
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Row(
                  children: List.generate(
                    5,
                    (i) => Icon(
                      i < review["rating"] ? Icons.star : Icons.star_border,
                      color: Colors.orange,
                      size: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(review["comment"]),
            const SizedBox(height: 4),
            Text(
              review["date"],
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRelatedProductCard(Product product) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(product: product),
          ),
        );
      },
      child: Card(
        margin: const EdgeInsets.only(right: 12),
        child: SizedBox(
          width: 150,
          child: Column(
            children: [
              Expanded(
                child: Image.network(
                  product.image,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, _) => const Icon(Icons.image),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  product.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                "\$${product.price}",
                style: const TextStyle(color: AppColors.accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullScreenImageGallery extends StatelessWidget {
  final List<String> images;
  const _FullScreenImageGallery({required this.images});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text("Product Images"),
      ),
      body: PageView.builder(
        itemCount: images.length,
        itemBuilder: (context, index) {
          return InteractiveViewer(
            panEnabled: true,
            minScale: 0.5,
            maxScale: 3.0,
            child: Center(
              child: Image.network(images[index], fit: BoxFit.contain),
            ),
          );
        },
      ),
    );
  }
}
