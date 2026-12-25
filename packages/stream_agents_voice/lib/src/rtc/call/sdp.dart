/// The `mid` of the media section of [sdp] that sends [trackId], or null when none does.
String? midOfTrack(String sdp, String trackId) {
  String? mid;
  var sends = false;
  // Backwards, so a section's lines are read before its `m=` line ends it, and the last of two
  // sections for one track is the one that counts.
  for (final line in sdp.split('\n').reversed.map((line) => line.trim())) {
    if (line.startsWith('m=')) {
      if (sends) {
        return mid;
      }
      mid = null;
    } else if (line.startsWith('a=mid:')) {
      mid = line.substring('a=mid:'.length);
    } else if (line.startsWith('a=msid:') && line.contains(trackId)) {
      sends = true;
    }
  }
  return null;
}

/// [answer] with `stereo=1` on the Opus of every audio section whose [offer] says it sends stereo
/// (`sprop-stereo=1`), without which stereo plays as mono.
String mirrorSpropStereo(String answer, {required String offer}) {
  final stereoMids = <String>{};
  _forEachOpusFmtp(offer.split('\n'), (index, line, mid) {
    if (line.contains('sprop-stereo=1')) {
      stereoMids.add(mid);
    }
  });
  if (stereoMids.isEmpty) {
    return answer;
  }
  final lines = answer.split('\n');
  _forEachOpusFmtp(lines, (index, line, mid) {
    if (stereoMids.contains(mid) && !_stereo.hasMatch(line)) {
      lines[index] = '$line;stereo=1${lines[index].endsWith('\r') ? '\r' : ''}';
    }
  });
  return lines.join('\n');
}

final _stereo = RegExp('[ ;]stereo=1');
final _opus = RegExp(r'^a=rtpmap:(\d+) opus/', caseSensitive: false);

void _forEachOpusFmtp(List<String> lines, void Function(int index, String line, String mid) visit) {
  var inAudio = false;
  String? mid;
  String? opus;
  for (final (index, raw) in lines.indexed) {
    final line = raw.trimRight();
    if (line.startsWith('m=')) {
      inAudio = line.startsWith('m=audio');
      mid = null;
      opus = null;
    } else if (!inAudio) {
      continue;
    } else if (line.startsWith('a=mid:')) {
      mid = line.substring('a=mid:'.length);
    } else if (_opus.firstMatch(line) case final match?) {
      opus = match[1];
    } else if (mid != null && opus != null && line.startsWith('a=fmtp:$opus ')) {
      visit(index, line, mid);
    }
  }
}
