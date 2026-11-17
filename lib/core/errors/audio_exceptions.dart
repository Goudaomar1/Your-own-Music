// Custom exceptions for audio operations

class AudioException implements Exception {
  final String message;

  AudioException(this.message);

  @override
  String toString() => message;
}

class AudioFileNotFoundException extends AudioException {
  AudioFileNotFoundException(super.message);
}

class AudioPlaybackException extends AudioException {
  AudioPlaybackException(super.message);
}

class AudioPermissionException extends AudioException {
  AudioPermissionException(super.message);
}
