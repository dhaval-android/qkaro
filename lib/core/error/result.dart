import 'app_exception.dart';

/// Discriminated union representing either a [Success] value or a [Failure].
///
/// Used across repositories so view models handle errors explicitly without
/// relying on uncaught exceptions.
sealed class Result<T> {
  const Result();

  /// Returns `true` when this result holds a [Success] payload.
  bool get isSuccess => this is Success<T>;

  /// Returns `true` when this result holds a [Failure] error.
  bool get isFailure => this is Failure<T>;

  /// Pattern-matches on [onSuccess] and [onFailure] and returns the computed value.
  R when<R>({
    required R Function(T data) onSuccess,
    required R Function(AppException error) onFailure,
  }) {
    return switch (this) {
      Success<T>(:final data) => onSuccess(data),
      Failure<T>(:final error) => onFailure(error),
    };
  }
}

/// Successful outcome containing [data] of type [T].
final class Success<T> extends Result<T> {
  /// Creates a [Success] result wrapping [data].
  const Success(this.data);

  /// The returned domain payload.
  final T data;
}

/// Failed outcome containing a typed [AppException].
final class Failure<T> extends Result<T> {
  /// Creates a [Failure] result wrapping [error].
  const Failure(this.error);

  /// The typed failure reason.
  final AppException error;
}
