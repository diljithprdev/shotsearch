import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

abstract class OcrService {
  Future<String> recognizeFile(String path);

  Future<void> close();
}

class MlKitOcrService implements OcrService {
  final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  @override
  Future<String> recognizeFile(String path) async {
    final result = await _recognizer.processImage(InputImage.fromFilePath(path));
    return result.text;
  }

  @override
  Future<void> close() => _recognizer.close();
}
