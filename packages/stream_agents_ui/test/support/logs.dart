import 'package:stream_core/stream_core.dart';
import 'package:test/test.dart';

List<StreamLogRecord> collectLogs() {
  final records = <StreamLogRecord>[];
  StreamLogger.configure(
    StreamLogConfig(
      priority: StreamLogPriority.verbose,
      handler: StreamLogHandler.from((record) {
        if (record.tag == 'SA:Chat') records.add(record);
      }),
    ),
  );
  addTearDown(StreamLogger.reset);
  return records;
}
