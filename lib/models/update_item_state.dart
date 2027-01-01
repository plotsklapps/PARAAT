enum UpdateItemStatus {
  checking,
  upToDate,
  updateAvailable,
  updating,
  done,
  error,
  unavailable,
}

class UpdateItemState {
  const UpdateItemState({
    required this.status,
    required this.subtitle,
    this.detail,
    this.progress,
  });

  final UpdateItemStatus status;
  final String subtitle;
  final String? detail;
  final double? progress;

  bool get needsUpdate =>
      status == UpdateItemStatus.updateAvailable ||
      status == UpdateItemStatus.error;

  bool get isCompleted =>
      status == UpdateItemStatus.upToDate || status == UpdateItemStatus.done;

  UpdateItemState copyWith({
    UpdateItemStatus? status,
    String? subtitle,
    String? detail,
    double? progress,
    bool clearDetail = false,
    bool clearProgress = false,
  }) {
    return UpdateItemState(
      status: status ?? this.status,
      subtitle: subtitle ?? this.subtitle,
      detail: clearDetail ? null : (detail ?? this.detail),
      progress: clearProgress ? null : (progress ?? this.progress),
    );
  }
}
