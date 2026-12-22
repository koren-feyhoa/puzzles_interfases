import 'dart:io';
import 'dart:typed_data';

class CatPhotoService {
  static final _endpoint = Uri.https('cataas.com', '/cat');
  static const _timeout = Duration(seconds: 15);
  static const _maxPhotoBytes = 12 * 1024 * 1024;

  Future<File> fetchRandomPhoto() async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final download = await _download(client).timeout(_timeout);
      final directory = await Directory.systemTemp.createTemp('puzzles-cat-');
      final photo = File('${directory.path}/cat.jpg');
      try {
        return await photo.writeAsBytes(download);
      } on FileSystemException {
        if (await photo.exists()) await photo.delete();
        await directory.delete();
        rethrow;
      }
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List> _download(HttpClient client) async {
    final request = await client.getUrl(_endpoint);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('CATAAS returned ${response.statusCode}', uri: _endpoint);
    }
    if (response.headers.contentType?.primaryType != 'image') {
      throw const FormatException('Expected an image from CATAAS');
    }
    if (response.contentLength > _maxPhotoBytes) {
      throw const FormatException('CATAAS response is too large');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > _maxPhotoBytes) {
        throw const FormatException('CATAAS response is too large');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }
}
