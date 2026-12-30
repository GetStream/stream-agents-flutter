# Writing effective tests

This guide is about **how to write good tests**, not how to run them or which
testing tools to use. For repo-level testing conventions (fakes, golden tests,
`alchemist`, self-containment), see the
[Testing section of STYLE_GUIDE.md](STYLE_GUIDE.md#testing).

This document is adapted from Flutter's
[Writing-Effective-Tests](https://github.com/flutter/flutter/blob/master/docs/contributing/testing/Writing-Effective-Tests.md).
Portions Copyright 2014 The Flutter Authors, used under the BSD-3-Clause license in
[`THIRD_PARTY_NOTICES`](THIRD_PARTY_NOTICES).

Tests are a critical tool for stability and education. They fulfill three roles:

- Automatically protect against regressions.
- Define an executable specification that captures original intent.
- Educate other developers about why and how to use an API.

To support those roles, four practices matter more than any others.

## Name tests based on the behavior being tested

Tests often get named after the widget or class under test rather than the
behavior. That communicates nothing to the reader — the class is already visible
from the file being edited.

```dart
// BAD: the reader already knows we're testing ToolApprovalCard.
testWidgets('ToolApprovalCard', (tester) async { ... });

// BAD: same problem.
test('AgentSession.send', () { ... });
```

Instead, name the test after the behavior or the expected outcome:

```dart
// GOOD
testWidgets('ToolApprovalCard is titled by the tool name when the approval has no title', (tester) async { ... });

// GOOD
test('AgentSession keeps the open reply when the socket drops and comes back', () { ... });

// GOOD
testWidgets('regenerate goes away once the session closes', (tester) async { ... });
```

<!-- agents-only -->

Describe the expected behavior, not the bug a change fixed: "a tool call shows once in a reply", not
"does not duplicate the call". The test has to make sense to someone who never saw the PR.

<!-- /agents-only -->

A reader scanning `flutter test`'s output should be able to tell what broke from
the test name alone, without opening the file.

## One scenario per test

<!-- agents-only -->

A test covers one scenario, with as many checks as it needs. Split it when a failure would be hard to
place: is one thing broken, or many?

```dart
// BAD: this test goes through three scenarios.
testWidgets('ToolApprovalCard', (tester) async {
  await _pumpCard(tester, const AIToolApproval(title: 'Share your location?'));
  expect(find.text('Share your location?'), findsOneWidget);

  await _pumpCard(tester, const AIToolApproval(), toolName: 'Get location');
  expect(find.text('Get location'), findsOneWidget);

  await _pumpCard(tester, const AIToolApproval(allowTitle: 'Share'));
  expect(find.text('Share'), findsOneWidget);
});
```

Split into one scenario per test:

```dart
// GOOD
testWidgets('ToolApprovalCard shows the title of the approval', (tester) async {
  await _pumpCard(tester, const AIToolApproval(title: 'Share your location?'));

  expect(find.text('Share your location?'), findsOneWidget);
});

testWidgets('ToolApprovalCard is titled by the tool name when the approval has no title', (tester) async {
  await _pumpCard(tester, const AIToolApproval(), toolName: 'Get location');

  expect(find.text('Get location'), findsOneWidget);
});

testWidgets("ToolApprovalCard labels the allow button with the approval's own label", (tester) async {
  await _pumpCard(tester, const AIToolApproval(allowTitle: 'Share'));

  expect(find.text('Share'), findsOneWidget);
});
```

**What counts as one scenario?** One setup, and what follows from it. Several checks of the same
outcome belong together, and so do the steps of one story, such as "when the socket drops and comes
back, the reply goes on where it stopped".

<!-- /agents-only -->

## Assert thrown errors with `throwsA`, never a bare `try`/`catch`

A `try`/`catch` that asserts inside the `catch` asserts *nothing* when the code stops
throwing: the `catch` body never runs, and the test stays green.

```dart
// BAD: still passes after the check of the region's name is deleted.
test('Backend.regionUrl rejects a name that is not a region', () {
  try {
    Backend.regionUrl('nowhere');
  } catch (error) {
    expect(error, isA<ArgumentError>());
  }
});
```

Use `throwsA`, or a shorthand such as `throwsArgumentError`, which fails when nothing is thrown:

```dart
// GOOD: synchronous throw.
expect(() => Backend.regionUrl('nowhere'), throwsArgumentError);

// GOOD: asynchronous throw.
await expectLater(agents.sessions.get('s1'), throwsA(isA<TransportException>()));
```

An error can leave a call two ways, and they need different forms:

1. **Thrown synchronously**: the call raises before it returns a `Future` at all.
2. **Delivered asynchronously**: the call returns a `Future` that completes with an error.

`throwsA` covers both, but only when it can invoke the call itself. Passing a future directly only
covers the second case: in the first, the call throws while Dart is still evaluating the argument, so
the error escapes as a raw failure instead of a matcher message.

The call site doesn't tell you which one you have: `async` is part of the declaration, not the return
type. So wrap the call in a closure whenever it might throw synchronously, and whenever you are not
sure. For an `async` method, passing the future directly is fine and reads better.

To assert on the error's fields, compose the matcher with `having` instead of casting inside a
`catch`:

```dart
await expectLater(
  agents.sessions.get('s1'),
  throwsA(isA<RouterException>().having((error) => error.status, 'status', 404)),
);
```

Where `throwsA` does not fit, such as an error raised inside a widget `builder`, capture the error and
assert **outside** the `try`, so a missing throw leaves the variable `null` and the matcher fails.
`tester.takeException()` does the same for an error thrown while building.

## Only include relevant details in a test

Tests often need setup that isn't part of the behavior under test. When that setup
lives inline, readers can't easily tell which parts of the fixture matter and which
are noise.

```dart
// BAD: the setup dwarfs the behavior being tested.
testWidgets('ToolApprovalCard calls onApprove when the person allows the call', (tester) async {
  var isApproved = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: [StreamTheme.light()]),
      home: Scaffold(
        body: Center(
          child: ToolApprovalCard(
            approval: const AIToolApproval(title: 'Share your location?'),
            onApprove: () => isApproved = true,
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Allow'));

  expect(isApproved, isTrue);
});
```

Extract the setup into a helper named for its purpose:

```dart
// GOOD: the test reads as a specification.
testWidgets('ToolApprovalCard calls onApprove when the person allows the call', (tester) async {
  var isApproved = false;
  await _pumpCard(tester, const AIToolApproval(), onApprove: () => isApproved = true);

  await tester.tap(find.text('Allow'));

  expect(isApproved, isTrue);
});
```

The helper (`_pumpCard`) lives at the bottom of the test file. Its name tells the
reader what it does; the reader doesn't need to look inside unless something breaks.

## Optimize tests for comprehension

Even a well-factored test benefits from small edits that separate "the thing under
test" from "the actions we take on it".

```dart
// OK, but the thing being tested and the action are entangled.
testWidgets('AgentSessionView shows a reply under its question', (tester) async {
  final controller = AgentSessionController.preview(
    messages: [
      AIMessage(id: 'q1', role: MessageRole.user, text: 'Where is my order?'),
      AIMessage(id: 'r1', role: MessageRole.assistant, text: 'On its way.'),
    ],
  );
  addTearDown(controller.dispose);
  await _pumpView(tester, controller);

  expect(
    tester.getTopLeft(find.text('On its way.')).dy,
    greaterThan(tester.getBottomLeft(find.text('Where is my order?')).dy),
  );
});
```

Extract the messages and let the test name the moving parts explicitly:

```dart
// GOOD: the messages are named, and the action and the assertion are separate steps.
testWidgets('AgentSessionView shows a reply under its question', (tester) async {
  final question = AIMessage(id: 'q1', role: MessageRole.user, text: 'Where is my order?');
  final reply = AIMessage(id: 'r1', role: MessageRole.assistant, text: 'On its way.');

  await _pumpConversation(tester, [question, reply]);

  final questionBottom = tester.getBottomLeft(find.text(question.text)).dy;
  final replyTop = tester.getTopLeft(find.text(reply.text)).dy;
  expect(replyTop, greaterThan(questionBottom));
});
```

The difference is small but real: on a scan, the reader sees "here is the conversation,
here is the action, here is the assertion" as three separate ideas instead of one
blob of arguments.

When writing a test, imagine the developer who will read it six months from now.
Anything you can do to help that reader understand what and why the test is
checking is worth doing.

## `group` is for shared preconditions, not for organizing a file

Reach for `group(...)` when several tests share a precondition that's worth
stating once: "when the session is offline", "when `textDirection` is RTL",
"when the agent is replying". The group description names the precondition;
the test descriptions inside name the behaviors that follow from it.

```dart
group('when textDirection is RTL', () {
  testWidgets('MessageComposer keeps its send button at the end of the field', (tester) async { ... });
  testWidgets('MessageList puts the question at the start', (tester) async { ... });
});
```

Do not use `group` to organize a file by widget or method — that's what the
file itself is for. If a `group` is doing the work a separate file should be
doing,
[split the file instead](STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files).
Nested groups more than one level deep are almost always a signal to split.

## Golden tests are behavioral tests too

<!-- agents-only -->

> This repo has no golden tests yet, and none of the setup the next two sections describe. See
> [Golden tests in STYLE_GUIDE.md](STYLE_GUIDE.md#golden-tests) for what is missing.

<!-- /agents-only -->

Golden tests aren't a shortcut around the four principles above. A golden with a
name like `ToolApprovalCard_default` is worse than a plain unit test with that name: the golden's failure mode is "pixels changed", not "a
specific behavior broke", which makes triage harder.

Instead, name goldens after the variant being pinned:

```dart
// GOOD
goldenTest(
  'ToolApprovalCard shows each state of its answer',
  fileName: 'tool_approval_card_states',
  builder: () => ...,
);

goldenTest(
  'MessageComposer dims its send button while it is empty',
  fileName: 'message_composer_empty',
  builder: () => ...,
);
```

Regenerate goldens deliberately, in a separate commit from behavior changes, so
reviewers can see what visually changed. Prefer the `update_goldens` GitHub
Action over regenerating locally — see
[Golden tests in STYLE_GUIDE.md](STYLE_GUIDE.md#golden-tests) for the workflow.

## A failing golden on a local run is not necessarily a regression

Committed goldens are always generated on CI, so they encode that host's font
hinting and antialiasing. A local `flutter test` renders differently, and will
report golden failures that have nothing to do with your change. Never conclude
"my change broke these goldens" from a local run alone, and never conclude the
opposite either — that a green local run means you changed nothing visually.

To find out what your change actually affected, compare **two local runs** instead
of comparing against the committed PNGs:

```bash
# 1. with your change reverted (git stash), regenerate and keep a copy
GITHUB_ACTIONS=true flutter test --update-goldens
cp -R <goldens/ci dirs> /tmp/baseline/

# 2. restore your change, regenerate again, and diff the two sets
GITHUB_ACTIONS=true flutter test --update-goldens
```

Whatever differs between the two sets is genuinely yours; everything else is host
drift. Amplifying the pixel diff (e.g. with PIL) makes a subtle change easy to
confirm.

Two things that make this easy to get wrong:

- Only `goldens/ci/` is committed — `goldens/<platform>/` is gitignored. A local
  run silently rewrites the platform goldens and `git status` stays clean, so an
  empty `git status` is not evidence that nothing changed.
- Alchemist picks CI goldens off the `GITHUB_ACTIONS` environment variable (see
  `test/flutter_test_config.dart`). Without it you are exercising the gitignored
  platform goldens, not the ones CI compares against.

Regenerate committed goldens with the `update_goldens` GitHub Action, never from
your machine — see [Golden tests in STYLE_GUIDE.md](STYLE_GUIDE.md#golden-tests).

## See also

- [STYLE_GUIDE.md — Testing](STYLE_GUIDE.md#testing) — repo-level testing
  conventions (fakes, alchemist golden tests, self-contained tests,
  `addTearDown`).
- Flutter's [Writing-Effective-Tests](https://github.com/flutter/flutter/blob/master/docs/contributing/testing/Writing-Effective-Tests.md)
  — the source this guide was adapted from.
