// السعر مخزّن بالسنتات (4500) ← بنعرضه للمستخدم بالدولار ($45.00)
String formatPrice(int cents) => '\$${(cents / 100).toStringAsFixed(2)}';
