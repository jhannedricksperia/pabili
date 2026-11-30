/// Functional Result type for error handling without exceptions

sealed class Result<T> {
  const Result();

  T get value => switch (this) {
    Success(value: final v) => v,
    Failure() => throw StateError('Cannot get value from Failure'),
  };

  Exception get error => switch (this) {
    Failure(error: final e) => e,
    Success() => throw StateError('Cannot get error from Success'),
  };

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  R fold<R>({
    required R Function(T value) onSuccess,
    required R Function(Exception error) onFailure,
  }) => switch (this) {
    Success(value: final v) => onSuccess(v),
    Failure(error: final e) => onFailure(e),
  };

  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Success(value: final v) => Success(transform(v)),
    Failure(error: final e) => Failure(e),
  };

  Future<Result<R>> flatMap<R>(Future<Result<R>> Function(T value) transform) async {
    switch (this) {
      case Success(value: final v):
        return await transform(v);
      case Failure(error: final e):
        return Failure(e);
    }
  }

  T getOrElse(T defaultValue) => switch (this) {
    Success(value: final v) => v,
    Failure() => defaultValue,
  };

  T getOrThrow() => switch (this) {
    Success(value: final v) => v,
    Failure(error: final e) => throw e,
  };
}

class Success<T> extends Result<T> {
  final T value;
  const Success(this.value);

  @override
  bool operator ==(Object other) => identical(this, other) || other is Success<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Success($value)';
}

class Failure<T> extends Result<T> {
  final Exception error;
  const Failure(this.error);

  @override
  bool operator ==(Object other) => identical(this, other) || other is Failure<T> && other.error == error;

  @override
  int get hashCode => error.hashCode;

  @override
  String toString() => 'Failure($error)';
}

/// Extension for easy Result creation
extension ResultX<T> on T {
  Result<T> get success => Success(this);
}

extension FutureResultX<T> on Future<T> {
  Future<Result<T>> toResult() async {
    try {
      final value = await this;
      return Success(value);
    } on Exception catch (e) {
      return Failure(e);
    } catch (e, st) {
      return Failure(Exception(e.toString()));
    }
  }
}

/// Async Result for operations that can fail
typedef AsyncResult<T> = Future<Result<T>>;

/// Result with multiple values
record class Result2<T1, T2> {
  final Result<T1> first;
  final Result<T2> second;

  const Result2(this.first, this.second);

  bool get isSuccess => first.isSuccess && second.isSuccess;
}