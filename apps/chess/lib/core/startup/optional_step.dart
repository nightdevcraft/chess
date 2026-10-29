import 'package:flutter/foundation.dart';

/// Шаг подготовки до `runApp`, без которого приложение всё-таки работает.
///
/// Исключение до первого кадра — это не «сломалась одна функция», а чёрный
/// экран. Поэтому упавший шаг отдаёт `null`, ошибка уходит в
/// `FlutterError.reportError`, а запуск идёт дальше.
Future<T?> optionalStep<T>(String step, Future<T> Function() run, {String library = 'app'}) async {
  try {
    return await run();
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: library,
        context: ErrorDescription('подготовка к запуску: $step'),
      ),
    );
    return null;
  }
}
