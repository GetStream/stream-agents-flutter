// The titles of the sections of [instructions], in order.
List<String> sectionTitles(String instructions) => _titles(instructions, '## ');

// The titles of the component groups of [instructions], in order.
List<String> groupTitles(String instructions) => _titles(sectionOf(instructions, 'Component Signatures'), '### ');

// What [instructions] say under the section [title], up to the next section.
String sectionOf(String instructions, String title) => _under(instructions, '## ', title);

// The lines [instructions] have under the component group [title], up to the
// next group.
List<String> groupOf(String instructions, String title) {
  return _under(sectionOf(instructions, 'Component Signatures'), '### ', title).trimRight().split('\n');
}

// The line of [instructions] that teaches the component [name].
String componentLine(String instructions, String name) {
  return instructions.split('\n').singleWhere((line) => line.startsWith('$name('));
}

// The names of the components [instructions] teach, in order.
List<String> taughtComponents(String instructions) {
  final line = RegExp(r'^([A-Z]\w*)\(', multiLine: true);
  return [
    for (final match in line.allMatches(sectionOf(instructions, 'Component Signatures'))) match[1]!,
  ];
}

List<String> _titles(String text, String marker) => [
  for (final line in text.split('\n'))
    if (line.startsWith(marker)) line.substring(marker.length),
];

String _under(String text, String marker, String title) {
  final parts = '\n$text'.split('\n$marker$title\n');
  if (parts.length != 2) throw StateError('"$title" is there ${parts.length - 1} times');
  return parts.last.split('\n$marker').first;
}
