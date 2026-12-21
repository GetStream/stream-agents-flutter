import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../../a2ui_test_app.dart';

void main() {
  testWidgets('dragging the slider writes the value it is at', (tester) async {
    final surface = await _pumpSlider(tester, data: {'size': 1});

    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pump();

    expect(await _size(tester, surface), 8);
  });

  testWidgets('a slider with steps writes only the value of a step', (tester) async {
    final surface = await _pumpSlider(tester, data: {'size': 1});

    await tester.tap(find.byType(Slider));
    await tester.pump();

    expect(await _size(tester, surface), anyOf(4, 5));
  });

  testWidgets('a step of whole ends is written as a whole number', (tester) async {
    final surface = await _pumpSlider(
      tester,
      slider: {
        'id': 'slider',
        'component': 'Slider',
        'min': 0,
        'max': 75,
        'steps': 15,
        'value': {'@path': '/size'},
      },
      data: {'size': 0},
    );

    tester.widget<Slider>(find.byType(Slider)).onChanged!(54.99999999999999);
    await tester.pump();

    expect(await _size(tester, surface), isA<int>().having((size) => size, 'size', 55));
  });

  testWidgets('a slider with steps has a division for each step', (tester) async {
    await pumpSurface(tester, components: [_slider()], data: {'size': 1});

    expect(tester.widget<Slider>(find.byType(Slider)).divisions, 7);
  });

  testWidgets('a slider without steps has no divisions', (tester) async {
    await pumpSurface(tester, components: [_slider(steps: null)], data: {'size': 1});

    expect(tester.widget<Slider>(find.byType(Slider)).divisions, isNull);
  });

  testWidgets('a slider shows its value', (tester) async {
    await pumpSurface(tester, components: [_slider()], data: {'size': 3});

    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('a slider shows its label', (tester) async {
    await pumpSurface(tester, components: [_slider()], data: {'size': 3});

    expect(find.text('Party size'), findsOneWidget);
  });

  testWidgets('a slider without a value writes its minimum once it shows', (tester) async {
    final surface = await _pumpSlider(tester);
    await tester.pump();

    expect(await _size(tester, surface), 1);
  });

  testWidgets('a slider writing its minimum throws nothing while the surface builds', (tester) async {
    await pumpSurface(tester, components: [_slider()]);
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('a value above the maximum shows at the end', (tester) async {
    await pumpSurface(tester, components: [_slider()], data: {'size': 20});

    expect(tester.widget<Slider>(find.byType(Slider)).value, 8);
  });

  testWidgets('a value above the maximum is left as the agent wrote it', (tester) async {
    final surface = await _pumpSlider(tester, data: {'size': 20});
    await tester.pump();

    expect(await _size(tester, surface), 20);
  });

  testWidgets('a value below the minimum is left as the agent wrote it', (tester) async {
    final surface = await _pumpSlider(tester, data: {'size': -3});
    await tester.pump();

    expect(await _size(tester, surface), -3);
  });

  testWidgets('a value above the maximum keeps its place once a later update raises the maximum', (tester) async {
    final surface = await _pumpSlider(
      tester,
      slider: _slider(id: 'slider', steps: null),
      data: {'size': 50},
    );
    await tester.pump();
    await surface.apply([
      updateComponents([
        {..._slider(id: 'slider', steps: null), 'max': 100},
      ]),
    ]);

    expect(tester.widget<Slider>(find.byType(Slider)).value, 50.0);
    expect(await _size(tester, surface), 50);
  });

  testWidgets('moving a slider whose value is outside the range writes where it is moved to', (tester) async {
    final surface = await _pumpSlider(tester, data: {'size': 20});

    await tester.drag(find.byType(Slider), const Offset(-400, 0));
    await tester.pump();

    expect(await _size(tester, surface), 1);
  });

  testWidgets("a value that isn't a number is written as the minimum, and reported", (tester) async {
    final surface = await _pumpSlider(tester, data: {'size': 'big'});
    await tester.pump();

    expect(await _size(tester, surface), 1);
    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets('a value within the range is left as it is', (tester) async {
    final surface = await _pumpSlider(tester, data: {'size': 3});
    await tester.pump();

    expect(await _size(tester, surface), 3);
  });

  testWidgets("a slider whose value is written as a number can't be moved, and is reported", (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {..._slider(), 'value': 3},
      ],
    );
    await tester.pump();

    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets('a slider is read with its label and its value', (tester) async {
    await pumpSurface(tester, components: [_slider()], data: {'size': 3});

    expect(
      tester.getSemantics(find.byType(Slider)),
      isSemantics(label: 'Party size', value: '3', isSlider: true, hasIncreaseAction: true),
    );
  });

  testWidgets("a slider is read with the agent's label and description", (tester) async {
    await pumpSurface(
      tester,
      components: [
        {
          ..._slider(),
          'accessibility': {'label': 'Guests', 'description': 'How many are coming'},
        },
      ],
      data: {'size': 3},
    );

    expect(
      tester.getSemantics(find.byType(Slider)),
      isSemantics(label: 'Guests', hint: 'How many are coming', isSlider: true),
    );
  });

  testWidgets('a slider shows the messages of its failing checks', (tester) async {
    await pumpSurface(
      tester,
      components: [
        {
          ..._slider(),
          'checks': [
            {
              'condition': {'@path': '/enough'},
              'message': 'Pick two or more.',
            },
          ],
        },
      ],
      data: {'size': 1, 'enough': false},
    );

    expect(find.text('Pick two or more.'), findsOneWidget);
  });

  testWidgets('a slider beside a text in a row without weights fills the rest of the row', (tester) async {
    await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Row',
          'children': ['caption', 'size'],
        },
        {'id': 'caption', 'component': 'Text', 'text': 'Guests'},
        _slider(id: 'size'),
      ],
      data: {'size': 2},
    );

    expect(tester.getTopRight(find.byType(Slider)).dx, 400);
  });

  testWidgets('the range starts at 0 without a minimum', (tester) async {
    await _pumpRange(tester, min: null, max: 10);

    expect(_range(tester), (min: 0.0, max: 10.0));
  });

  testWidgets('the range ends one past its start when the maximum is not above it', (tester) async {
    await _pumpRange(tester, min: 5, max: 5);

    expect(_range(tester), (min: 5.0, max: 6.0));
  });

  testWidgets('the range is kept within 10 to the 15th either way', (tester) async {
    await _pumpRange(tester, min: -1e300, max: 1e300);

    expect(_range(tester), (min: -1e15, max: 1e15));
  });
}

Map<String, Object?> _slider({String id = 'root', int? steps = 7}) {
  return {
    'id': id,
    'component': 'Slider',
    'label': 'Party size',
    'min': 1,
    'max': 8,
    'steps': ?steps,
    'value': {'@path': '/size'},
  };
}

// Shows [slider], or a slider of 1 to 8 in 7 steps, on [data], above a button
// labelled Send that sends the surface's data model.
Future<TestSurface> _pumpSlider(
  WidgetTester tester, {
  Map<String, Object?>? slider,
  Map<String, Object?> data = const {},
}) {
  return pumpSurface(
    tester,
    messages: [
      createSurface(
        [
          ...inColumn([
            slider ?? _slider(id: 'slider'),
            {
              'id': 'send',
              'component': 'Button',
              'child': 'sendLabel',
              'action': {
                'event': {'name': 'send'},
              },
            },
          ]),
          {'id': 'sendLabel', 'component': 'Text', 'text': 'Send'},
        ],
        data: data,
        sendDataModel: true,
      ),
    ],
  );
}

// The size in the data model of the surface [_pumpSlider] showed, as a tap
// on Send sends it.
Future<Object?> _size(WidgetTester tester, TestSurface surface) async {
  await tester.tap(find.text('Send'));
  await tester.pump();
  return (surface.actions.last.payload['dataModel']! as Map<String, Object?>)['size'];
}

// Shows a slider from [min], left out when `null`, to [max].
Future<void> _pumpRange(WidgetTester tester, {required num? min, required num max}) async {
  await pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'Slider',
        'min': ?min,
        'max': max,
        'value': {'@path': '/size'},
      },
    ],
  );
}

// The range the slider is drawn with.
({double min, double max}) _range(WidgetTester tester) {
  final slider = tester.widget<Slider>(find.byType(Slider));
  return (min: slider.min, max: slider.max);
}
