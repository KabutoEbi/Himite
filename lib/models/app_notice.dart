class AppNotice {
  final String id;
  final String title;
  final String body;
  final DateTime? createdAt;
  final bool read;
  final String? postId;

  const AppNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.read,
    this.createdAt,
    this.postId,
  });
}
