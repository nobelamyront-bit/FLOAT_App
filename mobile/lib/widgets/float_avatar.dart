import 'package:material_ui/material_ui.dart';

class FloatAvatar extends StatelessWidget {
  final String imageUrl;
  final String name;
  final double size;
  final double borderRadius;

  const FloatAvatar({
    super.key,
    required this.imageUrl,
    required this.name,
    this.size = 44,
    this.borderRadius = 999,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'F';
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFF1E293B),
        child: imageUrl.isEmpty
            ? Center(
                child: Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: size * 0.4,
                    color: const Color(0xFFF6DFC2),
                  ),
                ),
              )
            : Image.network(
                imageUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, _, _) => Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.4,
                      color: const Color(0xFFF6DFC2),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
