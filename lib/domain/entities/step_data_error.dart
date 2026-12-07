/// High-level category for a step activity read or refresh failure.
enum StepDataErrorType {
  sourceUnavailable,
  permissionDenied,
  readFailed,
  unknown,
}

/// Optional domain-level error metadata attached to a failed or stale reading.
class StepDataError {
  const StepDataError({
    required this.type,
    required this.message,
    required this.occurredAt,
  });

  final StepDataErrorType type;
  final String message;
  final DateTime occurredAt;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is StepDataError &&
            other.type == type &&
            other.message == message &&
            other.occurredAt == occurredAt);
  }

  @override
  int get hashCode => Object.hash(type, message, occurredAt);

  @override
  String toString() =>
      'StepDataError(type: $type, message: $message, occurredAt: $occurredAt)';
}

