import 'package:flutter_test/flutter_test.dart';
import 'package:stream_core/stream_core.dart';

/// Turns every log on until the test ends, and returns the list this package's are added to.
List<StreamLogRecord> collectLogs() {
  final records = <StreamLogRecord>[];
  StreamLogger.configure(
    StreamLogConfig(
      priority: StreamLogPriority.verbose,
      handler: StreamLogHandler.from((record) {
        if (record.tag == 'SA:Voice') records.add(record);
      }),
    ),
  );
  addTearDown(StreamLogger.reset);
  return records;
}
