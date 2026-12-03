import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../core/constants/app_constants.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';

abstract class ChatStorage {
  Future<List<Conversation>> getConversations({String? searchQuery});
  Future<void> upsertConversation(Conversation conversation);
  Future<void> updateConversationTitle(
    String conversationId,
    String title,
    DateTime updatedAt,
  );
  Future<void> deleteConversation(String conversationId);
  Future<void> clearAllConversations();

  Future<List<ChatMessage>> getMessages(String conversationId);
  Future<void> insertMessage(ChatMessage message);
  Future<void> updateMessage(ChatMessage message);
  Future<void> deleteMessage(String messageId);

  Future<Map<String, String>> loadSettings();
  Future<void> saveSettings(Map<String, String> settings);
}

class DatabaseHelper implements ChatStorage {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = path.join(dbPath, AppConstants.databaseName);

    return openDatabase(
      fullPath,
      version: AppConstants.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE conversations (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        conversation_id TEXT NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        status TEXT NOT NULL,
        error_message TEXT,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (conversation_id) REFERENCES conversations (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_messages_conv_created
      ON messages (conversation_id, created_at)
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  @override
  Future<List<Conversation>> getConversations({String? searchQuery}) async {
    final db = await database;
    final query = searchQuery?.trim() ?? '';

    const baseSelect = '''
      SELECT
        c.id,
        c.title,
        c.created_at,
        c.updated_at,
        COALESCE(
          (
            SELECT m.content
            FROM messages m
            WHERE m.conversation_id = c.id
            ORDER BY m.created_at DESC
            LIMIT 1
          ),
          ''
        ) AS last_message_preview
      FROM conversations c
    ''';

    final List<Map<String, Object?>> rows;
    if (query.isEmpty) {
      rows = await db.rawQuery('$baseSelect ORDER BY c.updated_at DESC');
    } else {
      final pattern = '%$query%';
      rows = await db.rawQuery(
        '''
        $baseSelect
        WHERE c.title LIKE ?
           OR EXISTS (
             SELECT 1 FROM messages m
             WHERE m.conversation_id = c.id AND m.content LIKE ?
           )
        ORDER BY c.updated_at DESC
        ''',
        [pattern, pattern],
      );
    }

    return rows.map(Conversation.fromMap).toList();
  }

  @override
  Future<void> upsertConversation(Conversation conversation) async {
    final db = await database;
    await db.insert(
      'conversations',
      conversation.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateConversationTitle(
    String conversationId,
    String title,
    DateTime updatedAt,
  ) async {
    final db = await database;
    await db.update(
      'conversations',
      {
        'title': title,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [conversationId],
    );
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    final db = await database;
    await db.delete(
      'conversations',
      where: 'id = ?',
      whereArgs: [conversationId],
    );
  }

  @override
  Future<void> clearAllConversations() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('messages');
      await txn.delete('conversations');
    });
  }

  @override
  Future<List<ChatMessage>> getMessages(String conversationId) async {
    final db = await database;
    final rows = await db.query(
      'messages',
      where: 'conversation_id = ?',
      whereArgs: [conversationId],
      orderBy: 'created_at ASC',
    );
    return rows.map(ChatMessage.fromMap).toList();
  }

  @override
  Future<void> insertMessage(ChatMessage message) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'messages',
        message.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.update(
        'conversations',
        {'updated_at': message.createdAt.millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [message.conversationId],
      );
    });
  }

  @override
  Future<void> updateMessage(ChatMessage message) async {
    final db = await database;
    await db.update(
      'messages',
      message.toMap(),
      where: 'id = ?',
      whereArgs: [message.id],
    );
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    final db = await database;
    await db.delete(
      'messages',
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  @override
  Future<Map<String, String>> loadSettings() async {
    final db = await database;
    final rows = await db.query('app_settings');
    return {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
  }

  @override
  Future<void> saveSettings(Map<String, String> settings) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final entry in settings.entries) {
        await txn.insert(
          'app_settings',
          {'key': entry.key, 'value': entry.value},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
