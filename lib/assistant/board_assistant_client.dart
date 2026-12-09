// Copyright (C) 2026 Hanna Fahed and Leon Khalil
//
// This file is part of Chou To Do.
//
// Chou To Do is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, version 3 of the License.
//
// Chou To Do is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Chou To Do. If not, see <https://www.gnu.org/licenses/>.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class BoardAssistantTurn {
  const BoardAssistantTurn({required this.fromUser, required this.text});

  final bool fromUser;
  final String text;
}

class BoardAssistantGeneratedImage {
  const BoardAssistantGeneratedImage({
    required this.bytes,
    this.mimeType = 'image/png',
  });

  final Uint8List bytes;
  final String mimeType;

  String get extension {
    switch (mimeType.toLowerCase()) {
      case 'image/jpeg':
      case 'image/jpg':
        return '.jpg';
      case 'image/webp':
        return '.webp';
      default:
        return '.png';
    }
  }
}

class MissingGeminiApiKeyException implements Exception {
  @override
  String toString() => 'MissingGeminiApiKeyException';
}

abstract class BoardAssistantClient {
  Future<String> complete({
    required String systemInstruction,
    required List<BoardAssistantTurn> history,
    required String userMessage,
  });

  Future<BoardAssistantGeneratedImage> generateImage({required String prompt});
}

/// Gemini Developer API with the user's own API key. No Firebase AI Logic.
class GeminiBoardAssistantClient implements BoardAssistantClient {
  GeminiBoardAssistantClient({
    required String? Function() apiKey,
    this.modelName = 'gemini-2.5-flash',
    this.imageModelName = 'gemini-2.5-flash-image',
    http.Client? httpClient,
  })  : _apiKey = apiKey,
        _http = httpClient ?? http.Client();

  final String? Function() _apiKey;
  final String modelName;
  final String imageModelName;
  final http.Client _http;

  @override
  Future<String> complete({
    required String systemInstruction,
    required List<BoardAssistantTurn> history,
    required String userMessage,
  }) async {
    final decoded = await _postGenerateContent(
      model: modelName,
      body: {
        'systemInstruction': {
          'parts': [
            {'text': systemInstruction},
          ],
        },
        'contents': [
          for (final turn in history)
            {
              'role': turn.fromUser ? 'user' : 'model',
              'parts': [
                {'text': turn.text},
              ],
            },
          {
            'role': 'user',
            'parts': [
              {'text': userMessage},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.4,
          'responseMimeType': 'application/json',
        },
      },
    );
    final text = _extractText(decoded);
    if (text == null || text.trim().isEmpty) {
      throw const FormatException('Assistant returned an empty response.');
    }
    return text;
  }

  @override
  Future<BoardAssistantGeneratedImage> generateImage({
    required String prompt,
  }) async {
    final decoded = await _postGenerateContent(
      model: imageModelName,
      body: {
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'responseModalities': ['TEXT', 'IMAGE'],
        },
      },
    );
    final image = _extractInlineImage(decoded);
    if (image == null || image.bytes.isEmpty) {
      throw const FormatException('Assistant returned an empty image.');
    }
    return image;
  }

  Future<Map<String, dynamic>> _postGenerateContent({
    required String model,
    required Map<String, Object?> body,
  }) async {
    final key = _apiKey()?.trim() ?? '';
    if (key.isEmpty) {
      throw MissingGeminiApiKeyException();
    }
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
      {'key': key},
    );
    try {
      final response = await _http.post(
        uri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GeminiHttpException(response.statusCode, response.body);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('Gemini returned a non-object payload.');
      }
      return Map<String, dynamic>.from(decoded);
    } on MissingGeminiApiKeyException {
      rethrow;
    } on GeminiHttpException {
      rethrow;
    } catch (e, st) {
      debugPrint('Board assistant Gemini request failed: $e\n$st');
      rethrow;
    }
  }

  String? _extractText(Map<String, dynamic> json) {
    final parts = _candidateParts(json);
    if (parts == null) return null;
    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] is String) {
        buffer.write(part['text']);
      }
    }
    return buffer.toString();
  }

  BoardAssistantGeneratedImage? _extractInlineImage(Map<String, dynamic> json) {
    final parts = _candidateParts(json);
    if (parts == null) return null;
    for (final part in parts) {
      if (part is! Map) continue;
      final inline = part['inlineData'] ?? part['inline_data'];
      if (inline is! Map) continue;
      final data = inline['data'];
      if (data is! String || data.isEmpty) continue;
      final mime = inline['mimeType'] ?? inline['mime_type'];
      return BoardAssistantGeneratedImage(
        bytes: Uint8List.fromList(base64Decode(data)),
        mimeType: mime is String && mime.trim().isNotEmpty
            ? mime.trim()
            : 'image/png',
      );
    }
    return null;
  }

  List<dynamic>? _candidateParts(Map<String, dynamic> json) {
    final candidates = json['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map) return null;
    final content = first['content'];
    if (content is! Map) return null;
    final parts = content['parts'];
    if (parts is! List) return null;
    return parts;
  }
}

class GeminiHttpException implements Exception {
  GeminiHttpException(this.statusCode, this.body);

  final int statusCode;
  final String body;

  @override
  String toString() => 'GeminiHttpException($statusCode): $body';
}
