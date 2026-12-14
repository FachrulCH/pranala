/// Plain data classes used across Pranala.
library;

/// One link the user opened from the Tester screen.
class HistoryEntry {
  const HistoryEntry({required this.link, required this.openedAt});

  final String link;
  final DateTime openedAt;

  Map<String, Object?> toJson() => {
        'link': link,
        'openedAt': openedAt.toIso8601String(),
      };

  factory HistoryEntry.fromJson(Map<String, Object?> json) => HistoryEntry(
        link: json['link']! as String,
        openedAt: DateTime.tryParse(json['openedAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );

  @override
  bool operator ==(Object other) =>
      other is HistoryEntry &&
      other.link == link &&
      other.openedAt == openedAt;

  @override
  int get hashCode => Object.hash(link, openedAt);
}

/// A folder that groups bookmarks. Folders are one level deep.
class Folder {
  const Folder({required this.id, required this.name, required this.createdAt});

  /// The id of the built-in folder that cannot be renamed or deleted.
  static const unsortedId = 'unsorted';
  static const unsortedName = 'Unsorted';

  final String id;
  final String name;
  final DateTime createdAt;

  bool get isUnsorted => id == unsortedId;

  Folder copyWith({String? name}) =>
      Folder(id: id, name: name ?? this.name, createdAt: createdAt);

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Folder.fromJson(Map<String, Object?> json) => Folder(
        id: json['id']! as String,
        name: json['name']! as String,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

/// A saved deeplink with an optional title.
class Bookmark {
  const Bookmark({
    required this.id,
    required this.folderId,
    required this.link,
    this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String folderId;
  final String link;
  final String? title;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The title when set, otherwise the link itself.
  String get displayTitle {
    final t = title?.trim();
    return (t == null || t.isEmpty) ? link : t;
  }

  bool get hasTitle => (title?.trim().isNotEmpty) ?? false;

  Bookmark copyWith({
    String? folderId,
    String? link,
    String? title,
    bool clearTitle = false,
    DateTime? updatedAt,
  }) =>
      Bookmark(
        id: id,
        folderId: folderId ?? this.folderId,
        link: link ?? this.link,
        title: clearTitle ? null : (title ?? this.title),
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'folderId': folderId,
        'link': link,
        if (hasTitle) 'title': title!.trim(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Bookmark.fromJson(Map<String, Object?> json) {
    final created = DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return Bookmark(
      id: json['id']! as String,
      folderId: json['folderId'] as String? ?? Folder.unsortedId,
      link: json['link']! as String,
      title: json['title'] as String?,
      createdAt: created,
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? created,
    );
  }
}
