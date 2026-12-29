import 'platform_core.dart';

enum DownloadItemType {
  rom,
  archive,
  core,
}

enum DownloadStatus {
  queued,
  downloading,
  paused,
  waitingNetwork,
  verifying,
  extracting,
  completed,
  failed,
}

class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.type,
    required this.title,
    required this.platform,
    required this.url,
    this.mirrors = const [],
    required this.targetPath,
    this.expectedSha256,
    this.extractZip = false,
    this.totalBytes = 0,
    this.receivedBytes = 0,
    this.bytesPerSecond = 0,
    this.status = DownloadStatus.queued,
    this.errorMessage,
  });

  final String id;
  final DownloadItemType type;
  final String title;
  final ExonPlatform? platform;
  final String url;
  final List<String> mirrors;
  final String targetPath;
  final String? expectedSha256;
  final bool extractZip;
  final int totalBytes;
  final int receivedBytes;
  final double bytesPerSecond;
  final DownloadStatus status;
  final String? errorMessage;

  double get progress {
    if (totalBytes <= 0) return 0;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  double get speedMbPerSec => bytesPerSecond / (1024 * 1024);

  Duration? get eta {
    if (status != DownloadStatus.downloading ||
        bytesPerSecond <= 0 ||
        totalBytes <= receivedBytes) {
      return null;
    }
    final int remaining = totalBytes - receivedBytes;
    return Duration(seconds: (remaining / bytesPerSecond).ceil());
  }

  DownloadTask copyWith({
    DownloadItemType? type,
    ExonPlatform? platform,
    String? targetPath,
    String? url,
    List<String>? mirrors,
    int? totalBytes,
    int? receivedBytes,
    double? bytesPerSecond,
    DownloadStatus? status,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DownloadTask(
      id: id,
      type: type ?? this.type,
      title: title,
      platform: platform ?? this.platform,
      url: url ?? this.url,
      mirrors: mirrors ?? this.mirrors,
      targetPath: targetPath ?? this.targetPath,
      expectedSha256: expectedSha256,
      extractZip: extractZip,
      totalBytes: totalBytes ?? this.totalBytes,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      bytesPerSecond: bytesPerSecond ?? this.bytesPerSecond,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
