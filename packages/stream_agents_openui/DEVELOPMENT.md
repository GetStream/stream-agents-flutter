# Developing stream_agents_openui

## Source

This package is a copy of `stream_chat_flutter_ai_openui` from
[GetStream/stream-chat-flutter-ai](https://github.com/GetStream/stream-chat-flutter-ai), at
`01fa8b1f0ad96bc10153a563fc20bdde27df7119`. Its charts (`lib/src/chart`, `test/src/chart`) are
`stream_chat_flutter_ai`'s `lib/src/chart` and `lib/src/theme/components/chart_theme.dart`, with
their tests, at the same commit.

The files were copied as they are, and then only package names and import paths were renamed.
Every later change is a commit of its own. The conformance suites are a package of their own,
`stream_agents_openui_conformance`.

## Files that differ from the source

Beyond those renames:

- `lib/src/openui_renderer.dart`, `lib/src/engine/openui_engine.dart`,
  `lib/src/view/openui_view_scope.dart`, `lib/stream_agents_openui.dart`: the host comes from
  `stream_agents_ui`. `AIToolDefinition` is `AIUIToolDefinition`, whose `parameters` is
  `inputSchema`. `AIUILinkSchemes` is gone: a link opens with `host.open` when `host.canOpen`
  lets it (see the next item).
- `lib/src/view/openui_view_scope.dart`, `openui_view.dart`, `lib/src/engine/openui_engine.dart`,
  `lib/src/library/components/openui_card.dart`: the host decides which links open. The view
  takes the host's `canOpen` as `canOpenLink`, and a link is offered when it is well formed and
  `canOpenLink` lets it; `isOpenableLink` decides only for a view with no `canOpenLink`. So a
  `tel` link opens when the host's `linkSchemes` has `tel`, as in Kotlin, and not by default.
- `lib/src/library/openui_translations.dart`: gains `uiActionUntitled` (`Continue`), which was
  Chat AI's `AITranslations.uiActionUntitled`; `lib/src/view/openui_view.dart` reads it there.
- `lib/src/view/openui_stream_theme.dart`: gains `openUIStreamThemeOf(context)`, the Stream theme
  the components are drawn with: the app's `StreamTheme` (`StreamTheme.of`), the one the SDK's
  other widgets use, or the design system's default for the app's brightness when it has none.
  `OpenUIStreamTheme` installs it, restyled by the renderer's theme, around the card's subtree. The
  precedence is the renderer's theme (`theme:`, the nearest `OpenUITheme`, the `OpenUIThemeData`
  registered on the app's `Theme`), then the app's `StreamTheme`. Nothing of `stream_core_flutter`
  or `stream_core` is exported.
- `lib/src/library/support/openui_support.dart`: `OpenUIMarkdownText` draws the SDK's
  `AIMarkdownBody` under a `ConversationTheme` with the OpenUI's body style, text color, accent
  (links) and border (tables), since the SDK's markdown takes its text from the conversation theme;
  the rest comes from the Stream theme `OpenUIStreamTheme` made.
- `lib/src/library/components/openui_buttons.dart`: an `IconButton` keeps its own size, at the
  start, instead of stretching across a card's column, as on Android; the source's
  `StreamButton.icon` stretched too. Tested in `openui_form_components_test.dart`.
- `lib/src/library/openui_component_scope.dart`, `openui_resolved_theme.dart`,
  `lib/src/library/support/openui_support.dart`: imports sorted; `stream_core_flutter` imported
  where the Chat AI barrel re-exported it.
- `lib/src/chart/` (Chat AI's `lib/src/chart` and `theme/components/chart_theme.dart`): its own
  area, reached only through the new barrel `chart/chart.dart`, importing nothing else from the
  package. `ChartView` and `HeatmapChartView` take `defaults` (a `ChartThemeData` layered under
  the nearest `ChartTheme` and `theme`) and `strings` (`ChartStrings`, new in
  `chart_strings.dart`, the four chart texts of Chat AI's `AITranslations`, English in
  `DefaultChartStrings`). `ChartTheme.of` no longer reads `AITheme`; what neither sets comes
  from the Material `Theme` instead of `StreamTheme`. `chart_theme_lerp.dart` (new) copies the
  `theme_lerp` helpers.
- `lib/src/chart/chart_view.dart`: the category labels under the x axis thin out, showing every
  n-th, when they don't fit side by side, and each is cut to its room, as Kotlin's charts do
  (the source drew them all, overlapping); tested in `chart_view_test.dart`'s `category labels`.
- `lib/src/library/components/openui_charts.dart`: passes the OpenUI theme's colors and body
  style as the chart's `defaults`, and `OpenUITranslations`' chart texts as its `strings`. With
  no `chartPalette`, a chart's series take iOS's and Android's eight fixed colors rather than the
  chart's own default palette (`lib/src/library/openui_theme.dart` documents them).
- `lib/src/library/openui_translations.dart`: gains `unnamedChartSeries`, `unnamedChartSlice`
  and `chartLegendMore`. The chart's spoken summary stays English (`DefaultChartStrings`).
- `lib/src/chart/chart_semantics.dart`, `uspec.dart`: doc references to `AITranslations` are to
  `ChartStrings`; `uspec.dart`'s `chart_theme.dart` import sits under the comment that explains it.
- Chart tests, `test/src/chart/{chart_semantics_kinds,chart_semantics,chart_theme,chart_view_curve,
  chart_view_horizontal_bar,chart_view_intrinsics,chart_view_pie_shape,chart_view_radar,
  chart_view_radial,chart_view_single_stacked_bar,chart_view_stacked_bar,uspec_equality,uspec}_test.dart`:
  on `defaults:` and `strings:` in place of `AITheme` and `AITranslations`, the Material
  fallbacks in place of `StreamTheme`'s, goldens out. `openui_chart_components_test.dart`: the
  default palette.
- Golden tests removed: `test/src/chart/chart_view_kinds_golden_test.dart`, the `golden` and
  `golden themed` groups of `chart_view_test.dart`, `test/src/chart/goldens/` and
  `test/flutter_test_config.dart`.
- Tests: the gallery test reads the example app's gallery from `example/assets/gallery/` and
  draws it in an `AIUIView`; `tel` links are not offered by default (see
  above) in `openui_components_test.dart` and `openui_content_components_test.dart`.
- Tests: `test/src/openui_renderer_test.dart` (a test host that implements `AIUIHosting`, the
  link rule, `OpenUITranslations`, the conversation test on `AIUIHost` and `AIUIView`, an app's
  `StreamTheme` brand on a card and an `OpenUIThemeData` over it; a `tel` link opens from a button,
  markdown and a source under an `AIUIHost` whose `linkSchemes` has `tel`),
  `test/src/library/openui_translations_test.dart`.
- `test/src/view/openui_view_test.dart`: an app's dark `StreamTheme` and its brand reach the
  design system's components, including a focused field's outline, and an `OpenUIThemeData` wins
  over them; without a theme the components take the app's `StreamTheme`, compared by its tokens
  rather than by identity, since `StreamTheme.of` adds the app's Material font since
  `stream_core_flutter` 0.5.5; the partial text style test reads the installed `StreamTheme`.
- `test/src/library/components/openui_form_components_test.dart`: `containsSemantics` is
  `isSemantics`, as the deprecation asks.
- `example/`: on `AIUIHost` and `AIUIView`, without the conversation page, which the SDK's
  example apps show; it shows the source gallery's six programs and the Ohrid example, with a
  light-or-dark switch and no language switch.
- `test/fixtures/README.md`: lists the example app's `assets/gallery/`, the source example
  gallery's programs.

- `lib/src/library/openui_theme.dart`: the source's `OpenUIThemeData.defaults(StreamTheme)` is the
  internal top-level `openUIStreamDefaults(StreamTheme)`, so no public signature names a
  `stream_core_flutter` type; the public docs name none either.
  `OpenUIThemeData` is a `ThemeExtension` with a const constructor (`.empty()` is gone), its
  `copyWith` generated by `theme_extensions_builder`; `merge`, `lerp`, `==` and `hashCode` stay
  hand-written, `lerp` now an instance method. `OpenUITheme.of` lays the nearest `OpenUITheme`
  over the one registered on the app's `Theme`. The `chartPalette` is no longer copied, and an
  empty one is the default rather than an assertion (`openui_resolved_theme.dart` reads it as
  unset). Tested in `openui_theme_test.dart` and `openui_chart_components_test.dart`.
- `lib/src/core/runtime/openui_runtime.dart`, `query_manager.dart`, `evaluator.dart`: what goes
  wrong evaluating a query's or mutation's statement, an `@Set`, a binding or the root's
  expression, such as an `@Fn` that throws, is reported as a `runtime-error` (the source dropped
  it). A mutation whose arguments ran into such a problem, or aren't an object, doesn't run: it
  fails with that error (`QueryManager.rejectMutation`) rather than running with `{}`. Tested in
  `openui_runtime_test.dart`'s `with a function that throws`.

The public API is GetStream/Agents#3277's (every name the barrel exports, with each public member's
signature) but for `OpenUIThemeData.fromAITheme`, which has nothing to read since `AITheme` holds no
colors: the defaults already come from the app's `StreamTheme`.

## Stream's design system

The components are drawn with Stream's design system, `stream_core_flutter`, as in the source:
`StreamButton`, `StreamTextInput`, `StreamCheckbox`, `StreamSwitch`, `StreamListTile`,
`StreamSheetRoute`, `StreamNetworkImage`, `StreamMediaViewer`, `StreamLoadingSpinner`,
`context.streamIcons` (the Lucide icon table maps to them) and the theme tokens, with
`OpenUIStreamTheme` restyling the design system's components below a view. An app's
`StreamComponentFactory` builders apply to them. `@Sort` orders text by `stream_core`'s
`normalizeStringForSort`, as the source does. `tool/check_boundaries.dart` lets the renderers (and
only them) depend on `stream_core_flutter` and `stream_core`; `stream_agents_ui`,
`stream_agents_core` and `stream_agents_voice` stay free of both. The chart area stays free of the
design system too.

This is one of two implementations. The other (GetStream/Agents#3277) replaces the design system
with a private Material 3 control kit, a Material icon table and its own Unicode sort key.
