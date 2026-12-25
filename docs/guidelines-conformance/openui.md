# stream_agents_openui

Part of the [conformance report](README.md): how to read it is explained there.

506 findings from reading the code, and 736 places found by script.

## From reading the code

### Pass callbacks and builders a single details object

[Rule](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 1

- [ ] `lib/src/view/openui_view_scope.dart:11` `OpenUIMediaUrl`: The exported callback gets a bare Uri, so telling it later what the media is for, or which message or component asks, changes its signature. Pass a details object. (**breaking**, S)

### Wrap values that might grow

[Rule](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) · 2

- [ ] `lib/src/library/openui_component_scope.dart:219` `OpenUIComponentScope.triggerAction`: Completes the same way whether the action ran, the form failed its check or the reply was still streaming, so a builder cannot react; returning a result later is a breaking change. (**breaking**, S)
- [ ] `lib/src/view/openui_view_scope.dart:11` `OpenUIMediaUrl`: It returns a bare Uri, which leaves no room for the headers a media request that needs authorization would take. (**breaking**, M)

### Introduction

[Rule](../../STYLE_GUIDE.md#introduction) · 1

- [ ] `analysis_options.yaml:2`: The file replaces the root options instead of including them, so 89 lints the root enables are off here, among them unawaited_futures, discarded_futures, avoid_dynamic_calls, avoid_print and use_build_context_synchronously. A scratch copy of lib under the root options gave 62 infos and no errors, so including the root file is cheap. (M)

### Lazy programming

[Rule](../../STYLE_GUIDE.md#lazy-programming) · 9

- [ ] `lib/src/chart/chart_theme.dart:419` `ChartTheme`: Nothing in the package places a ChartTheme and apps cannot import it, so the lookup every chart does with `ChartTheme.of` never finds one, and `ChartTheme.merge` and `ChartThemeData.lerp` are used only by tests. (S)
- [ ] `lib/src/chart/chart_view.dart:903` `ChartView._buildHistogramChart`: No OpenUI component builds a histogram, so this method, _makeBins, _HistogramBin and the histogramBinCount theme field are unreachable. (S)
- [ ] `lib/src/chart/heatmap_chart_view.dart:27` `HeatmapChartView`: OpenUI has no heatmap component and the chart area is not exported, so no reply and no app can reach this widget, its theme fields and its color ramps. (S)
- [ ] `lib/src/chart/uspec.dart:314` `USpecParser`: About 520 lines of parsers for Chart.js, Plotly, ECharts, Highcharts and Vega-Lite that nothing in the package calls and that are not exported; only their own tests use them. (M)
- [ ] `lib/src/core/library/prompt_options.dart:48` `PromptOptions.editMode`: No built-in library or public API turns edit mode or inline mode (51) on; only tests and the conformance suites do. StatementMerger, which applies an edit, has no caller outside the test interface. (M)
- [ ] `lib/src/core/parser/parse_result.dart:318` `QueryStatementInfo.complete`: No code ever passes false, so the field and its place in == and hashCode carry nothing. (S)
- [ ] `lib/src/core/runtime/evaluator.dart:27` `OpenUIFunction`: The engine never passes functions to the runtime and no public API takes any, so library functions and actions (also LibraryDefinition.functions and actions, FunctionSchema and ActionSchema) run only in tests and the conformance suites. (M)
- [ ] `lib/src/core/runtime/query_manager.dart:582` `QuerySnapshot.toJson`: Only a test calls it. The same goes for refetching (574), which toJson exists to write. (S)
- [ ] `lib/src/core/runtime/tool_provider.dart:43` `McpToolException`: Nothing in the package throws it; only tests create it. (S)

### Avoid duplicating state

[Rule](../../STYLE_GUIDE.md#avoid-duplicating-state) · 2

- [ ] `lib/src/engine/openui_engine.dart:406` `_OpenUIReply.untitledLabel`: A copy of OpenUITranslations.uiActionUntitled that the view writes back on build. Until the view builds it is English, and it goes stale when the language changes without a rebuild. The view should pass the label with the action. (M)
- [ ] `lib/src/library/components/openui_images.dart:135` `_Gallery._preview`: Copies the view scope field by field although the captured themes already carry it, and the copy has drifted: it leaves out canOpenLink and onBuildError. (S)

### Getters should be cheap

[Rule](../../STYLE_GUIDE.md#getters-should-be-cheap) · 13

- [ ] `lib/src/chart/chart_view.dart:985` `ChartView._hasCategoryKeys`: Builds a set of the labels of every series on each read, and _pointAt (1025) and _categoryX (977) read it for each point, so drawing grows with the square of the data. Compute it once per build. (S)
- [ ] `lib/src/core/library/component_schema.dart:31` `ComponentSchema.signature`: Builds the text from every prop on each read. Make it a method or cache it. Same for jsonSchema (34). (S)
- [ ] `lib/src/core/library/component_schema.dart:114` `FunctionSchema.signature`: Builds the text on each read. Same for paramsSchema (121). (S)
- [ ] `lib/src/core/library/component_schema.dart:155` `ActionSchema.signature`: Builds the text on each read. Same for paramsSchema (158) and stepSchema (162). (S)
- [ ] `lib/src/core/library/library_definition.dart:199` `LibraryDefinition.componentNames`: Builds a new list of about 85 names on each read; the public OpenUILibrary.types returns it. (S)
- [ ] `lib/src/core/library/prop_type.dart:71` `PropType.jsonSchema`: Rebuilds a nested map by walking the whole type on each read. Same for signature (75) and definitionReferences (79), and their overrides in every subclass. (S)
- [ ] `lib/src/core/library/prop_type.dart:533` `PropSchema.jsonSchema`: Rebuilds the schema of the prop's type on each read. Same for signature (540). (S)
- [ ] `lib/src/core/openui_library_schema.dart:110` `OpenUILibrarySchema.componentNames`: Copies every name into a new unmodifiable list on each read, once per unknown component reported. (S)
- [ ] `lib/src/core/runtime/query_manager.dart:99` `QueryManager.toolResults`: Builds a list over every cached result on each read. (S)
- [ ] `lib/src/core/runtime/store.dart:28` `OpenUIStore.snapshot`: Copies the whole state map on each read. (S)
- [ ] `lib/src/library/components/openui_disclosures.dart:204` `_ContainerItem.size`: Walks the whole content tree on each read, for every tab, each time the reply grows; make it a method. (S)
- [ ] `lib/src/library/components/openui_tables.dart:389` `_OpenUIEditableTableState._changes`: Compares every cell with the baseline on each read; make it a method such as _countChanges(). (S)
- [ ] `lib/src/library/support/openui_grid.dart:100` `_RenderGrid._children`: Builds a new list from the child links on each read, several times in a layout pass; RenderBoxContainerDefaultsMixin has getChildrenAsList() for this. (S)

### Layers

[Rule](../../STYLE_GUIDE.md#layers) · 4

- [ ] `lib/src/core/values/js.dart:8` `JS`: The lowest area of the core imports the parser for plainJson, while the parser is built on JS. The two depend on each other. (M)
- [ ] `lib/src/engine/openui_engine.dart:15` `OpenUIEngine`: The engine imports the renderer that creates it, to read its library, theme, mediaUrl and onError. Pass the engine those values, so it does not know the public class above it. (S)
- [ ] `lib/src/library/openui_resolved_theme.dart:4`: The library folder imports the view that shows it, while the view imports the library: here for openUIStreamThemeOf, and in most components for OpenUIViewScope. What both use belongs below them. (M)
- [ ] `lib/src/library/support/openui_form_fields.dart:3`: The support folder imports two components that are themselves built on it, so the two depend on each other. The shared readers (selection values, slider bounds) belong in support. (S)

### Avoid interleaving multiple concepts together

[Rule](../../STYLE_GUIDE.md#avoid-interleaving-multiple-concepts-together) · 1

- [ ] `lib/src/core/runtime/evaluator.dart:58` `EvaluationBudget`: Named and documented as a step counter, but it also holds nine private caches (shared calls, $variables, field lists, literals, plain values, origins, walked lists, free names) that Evaluator reads and writes directly. The caches of a pass should be a type of their own. (M)

### Avoid secret (or global) state

[Rule](../../STYLE_GUIDE.md#avoid-secret-or-global-state) · 5

- [ ] `lib/src/core/library/skipped_component_log.dart:16` `skippedComponentLog`: A mutable top-level function variable that tests replace. State set by one test leaks into the next; pass the reporter in instead. (S)
- [ ] `lib/src/core/runtime/action_plan.dart:40` `ActionPlan._realSteps`: Whether a custom step is real is kept in a static Expando, so two equal steps behave differently and nothing on the value shows why. The mark belongs on the evaluation context or on a value type of its own. (M)
- [ ] `lib/src/library/components/openui_modal.dart:149` `_OpenUIModalState._closed`: Which modals a person closed is kept in a static Expando instead of on the runtime it belongs to, so the state is invisible to whoever reads or resets the runtime. (S)
- [ ] `lib/src/library/openui_node_view.dart:120` `_OpenUIValueView._draws`: A check that is called while filtering children also reports unknown types as a side effect, through _reportUnknown (333), which returns false only to fit the switch. (S)
- [ ] `lib/src/view/openui_view.dart:82` `OpenUIView._unknownTypes`: Static mutable state keyed by the runtime, handed down as a mutable Set in OpenUIViewScope.unknownTypes and written by the node view during build. The runtime could own it. (S)

### Avoid APIs that encourage bad practices

[Rule](../../STYLE_GUIDE.md#avoid-apis-that-encourage-bad-practices) · 1

- [ ] `lib/src/library/support/openui_support.dart:101` `openUIImagesAsLinks`: Rewrites Markdown source as text so that no image loads, which has to guess what the Markdown parser will see; openUIEscapeBlockMarkers (73) and linkCitations in openui_citations.dart (35) edit the source the same way. AIMarkdownBody needs an image hook and an inline mode instead. (L)

### Only log actionable messages to the console

[Rule](../../STYLE_GUIDE.md#only-log-actionable-messages-to-the-console) · 1

- [ ] `lib/src/core/library/skipped_component_log.dart:17` `skippedComponentLog`: Logs with dart:developer in every build mode. The guide wants problems the app developer should fix reported in debug builds only, through the package's debug reporter. The engine reports the same skipped component a second time through FlutterError. (S)

### Workarounds

[Rule](../../STYLE_GUIDE.md#workarounds) · 3

- [ ] `analysis_options.yaml:8`: Turns off every deprecation warning of the package to silence one import, so any other deprecated API goes unnoticed. The comment names the plan but links no issue. (S)
- [ ] `lib/src/library/components/openui_fields.dart:317` `_OpenUITextFieldState._password`: Redraws the design system text input by hand (60 lines) because it cannot hide what is typed, with no tracking issue and no plan to remove it. (M)
- [ ] `lib/src/library/components/openui_modal.dart:26` `buildOpenUIModal`: A stand-in until the design system sheet supports heights, mentioned only in prose, with no tracking issue or TODO. (S)

### Public libraries

[Rule](../../STYLE_GUIDE.md#public-libraries) · 2

- [ ] `analysis_options.yaml:3`: implementation_imports, invalid_use_of_internal_member and depend_on_referenced_packages are errors in the root file, but not here. (S)
- [ ] `lib/src/core/runtime/tree_reuse.dart:16` `reuseUnchanged`: The only file of the core without an @internal library directive, so its top-level function is not marked as internal. (S)

### Package and area boundaries

[Rule](../../STYLE_GUIDE.md#package-and-area-boundaries) · 1

- [ ] `lib/src/engine/openui_engine.dart:11`: The engine imports files inside the library and view areas (lines 11 to 13, 16 and 17). Those areas have no &lt;area>.dart; core uses openui_*.dart boundary files instead, and only chart has a barrel that the check enforces. (M)

### Cross-repo work with `stream_core_flutter`

[Rule](../../STYLE_GUIDE.md#cross-repo-work-with-stream_core_flutter) · 1

- [ ] `lib/src/library/components/openui_choices.dart:162` `buildOpenUIRadioGroup`: Draws a radio button by hand with its own sizes, while the design system has StreamRadioButton since 0.5.5 (the package allows 0.5.4), next to the checkbox and switch this file already uses; an app's radio theme does not reach it. (**breaking**, S)

### Generated code

[Rule](../../STYLE_GUIDE.md#generated-code) · 1

- [ ] `analysis_options.yaml:9`: Generated files are not excluded from analysis, unlike in the root file: the package has lib/src/library/openui_theme.g.theme.dart. (S)

### Documentation

[Rule](../../STYLE_GUIDE.md#documentation) · 1

- [ ] `lib/src/openui_renderer.dart:57` `OpenUIRenderer.new`: The public constructor takes instructions, theme, mediaUrl and onError, but its doc describes only library. The four are documented on fields marked @internal, which apps are not meant to use, although the public doc of capabilities links to [instructions]. (S)

### Avoid useless documentation

[Rule](../../STYLE_GUIDE.md#avoid-useless-documentation) · 2

- [ ] `lib/src/library/openui_component_name.dart:18` `OpenUIComponentName`: All 86 constants are documented with only their own value. Say what each component shows, or link to where that is described. (M)
- [ ] `lib/src/library/openui_theme.dart:230` `OpenUIThemeData.sSpacing`: Says nothing beyond the name; the same goes for xlSpacing (245), xxlSpacing (250), body (286), bodyLarge (291), warning (198) and info (208). Say where the value is used. (S)

### Public docs describe the contract, not implementation

[Rule](../../STYLE_GUIDE.md#public-docs-describe-the-contract-not-implementation) · 11

- [ ] `lib/src/chart/chart_theme.dart:14` `kDefaultChartSeriesColors`: It is not exported, so no host can use it, and OpenUI charts replace it with a palette of their own. (S)
- [ ] `lib/src/chart/uspec.dart:147` `USeries.name`: No longer true: ChartView draws a legend and fills in the missing names itself. (S)
- [ ] `lib/src/chart/uspec.dart:167` `USpec`: Says a spec is parsed from code fences in messages, but in this package every spec is built from the props of an OpenUI component. (S)
- [ ] `lib/src/core/parser/parse_result.dart:135` `ParseMeta.statementCount`: Documented as the number of distinct statement names, but OpenUIStreamParser, which the runtime reads with, counts every definition of a name defined twice. (S)
- [ ] `lib/src/library/openui_library.dart:75` `OpenUILibrary.standard`: Says the standard library draws the same components as chat apart from Stack, Card and Modal, but SectionBlock and FollowUpBlock are only in the chat library. (S)
- [ ] `lib/src/library/openui_translations.dart:7` `OpenUITranslations`: Claims every text the components draw or read out resolves through this class, but a chart's spoken summary is always English, table cells draw a literal dash, and dates and slider values are formatted outside it. (S)
- [ ] `lib/src/openui_error.dart:137` `OpenUIErrorCode.parseFailed`: The doc says reading a whole reply in one go does not report this. An app does get it for a whole reply with no statements (OpenUIRuntime._collectErrors); the sentence is about an internal parser entry point. (S)
- [ ] `lib/src/openui_error.dart:140` `OpenUIErrorCode.parseException`: Documented as an unexpected failure of reading the program, but no code reports it. Say that it is part of the language and not reported here, or report it. (S)
- [ ] `lib/src/openui_error.dart:149` `OpenUIErrorCode.toolNotFound`: The doc says a query or mutation that calls a tool the app does not have gets this code. It needs a ToolNotFoundException, which nothing but the test interface throws: the host throws AIUIToolException, so apps get tool-error instead and lose the hint listing the tools. (**breaking**, M)
- [ ] `lib/src/openui_error.dart:155` `OpenUIErrorCode.mcpError`: Documented as reported when an MCP tool fails, but McpToolException is never thrown in the package, so no app ever gets this code. (**breaking**, S)
- [ ] `lib/src/view/openui_view_scope.dart:33` `openUIWebMediaUrl`: The function loads nothing: it returns the URL when it is a web link and null otherwise. (S)

### No cross-framework justification in comments

[Rule](../../STYLE_GUIDE.md#no-cross-framework-justification-in-comments) · 10

- [ ] `lib/src/chart/chart_view.dart:639` `ChartView._onSlice`: Explains the code by the threshold inside Flutter's estimateBrightnessForColor instead of by the contrast it aims for. (S)
- [ ] `lib/src/core/runtime/builtins.dart:97` `Builtins._sort`: The comment justifies the sort order as the one Stream's SDKs share. The next lines describe the order itself, which is enough. (S)
- [ ] `lib/src/library/openui_translations.dart:479` `OpenUITranslationsDelegate.isSupported`: Justifies the behavior with what WidgetsApp does internally; the first line already says all a caller needs. (S)
- [ ] `test/src/core/parser/limits_test.dart:14`: The expected boundaries are justified by another SDK; describe the limits this parser promises. (S)
- [ ] `test/src/core/parser/schema_validation_test.dart:11`: The header justifies the cases by how both other platforms port them. (S)
- [ ] `test/src/core/parser/statement_merger_test.dart:4`: The header justifies the cases by other platforms' tests. (S)
- [ ] `test/src/core/values/js_number_to_string_test.dart:6`: The header cites StreamChatOpenUI alongside Node; Node's String(n) alone is the verifiable reference. (S)
- [ ] `test/src/core/values/js_to_number_test.dart:20`: Expected values and test names (lines 7, 30) are justified by StreamChatOpenUI and the Android SDK; state the rounding behavior itself. (S)
- [ ] `test/src/library/components/openui_chart_components_test.dart:369`: The test name and the local 'kotlin' justify the palette by other platforms' SDKs; name the default palette itself. (S)
- [ ] `packages/stream_agents_openui_conformance/test/openui_conformance_skips.dart:2`: Explains the skip list by what the iOS and Android SDKs run. (S)

### Provide sample code

[Rule](../../STYLE_GUIDE.md#provide-sample-code) · 1

- [ ] `lib/src/library/openui_translations.dart:419` `OpenUITranslationsDelegate`: The sample does not compile: home is given three dots. (S)

### Dartdoc-specific requirements

[Rule](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 39

- [ ] `lib/src/core/library/component_schema.dart:37`: Parameters named in backticks instead of square brackets, so dartdoc does not link them and the comment_references lint does not check them. First: `update`. (S)
- [ ] `lib/src/core/library/library_definition.dart:104`: Parameters named in backticks instead of square brackets. First: `name`. All docs in this file, by line: 104, 116, 201, 204, 267, 286, 334. (S)
- [ ] `lib/src/core/library/portable_component.dart:32`: Parameters named in backticks instead of square brackets. First: `definition`. All docs in this file, by line: 32, 82, 92. (S)
- [ ] `lib/src/core/library/prompt_generator.dart:147`: Parameters named in backticks instead of square brackets. First: `spec`. (S)
- [ ] `lib/src/core/library/prompt_options.dart:65`: Parameters named in backticks instead of square brackets. First: `names`. All docs in this file, by line: 65, 73. (S)
- [ ] `lib/src/core/library/prompt_sections.dart:11`: Parameters named in backticks instead of square brackets. First: `lines`. All docs in this file, by line: 11, 96, 200, 286. (S)
- [ ] `lib/src/core/library/prop_type.dart:19`: Parameters named in backticks instead of square brackets. First: `items`. All docs in this file, by line: 19, 23, 26, 29, 32, 36, 39, 42, 46, 81, 85, 90, 497, 546. (M)
- [ ] `lib/src/core/library/schemas/schema_dsl.dart:39`: Parameters named in backticks instead of square brackets. First: `values`. All docs in this file, by line: 39, 42, 45, 48, 51, 54, 57, 66. (S)
- [ ] `lib/src/core/openui_library_definition.dart:22`: Parameters named in backticks instead of square brackets. First: `definitions`. All docs in this file, by line: 22, 51. (S)
- [ ] `lib/src/core/openui_library_schema.dart:42`: Parameters named in backticks instead of square brackets. First: `jsonSchema`. All docs in this file, by line: 42, 88, 112, 116, 120. (S)
- [ ] `lib/src/core/openui_reply_program.dart:13`: Parameters named in backticks instead of square brackets. First: `content`. (S)
- [ ] `lib/src/core/openui_test_interface.dart:49`: Parameters named in backticks instead of square brackets. First: `existing`. All docs in this file, by line: 49, 53, 62, 68, 76, 89, 176, 286, 296. (M)
- [ ] `lib/src/core/parser/ast.dart:27`: Parameters named in backticks instead of square brackets. First: `visit`. All docs in this file, by line: 27, 87. (S)
- [ ] `lib/src/core/parser/builtin_calls.dart:79`: Parameters named in backticks instead of square brackets. First: `name`. All docs in this file, by line: 79, 83. (S)
- [ ] `lib/src/core/parser/expression_parser.dart:46`: Parameters named in backticks instead of square brackets. First: `tokens`. (S)
- [ ] `lib/src/core/parser/incremental_preprocessor.dart:52`: Parameters named in backticks instead of square brackets. First: `text`. (S)
- [ ] `lib/src/core/parser/lexer.dart:15`: Parameters named in backticks instead of square brackets. First: `source`. (S)
- [ ] `lib/src/core/parser/materialization_cache.dart:51`: Parameters named in backticks instead of square brackets. First: `reads`. (S)
- [ ] `lib/src/core/parser/materializer.dart:90`: Parameters named in backticks instead of square brackets. First: `name`. All docs in this file, by line: 90, 97, 103, 147, 169, 181, 566, 724, 759. (M)
- [ ] `lib/src/core/parser/openui_lang_parser.dart:53`: Parameters named in backticks instead of square brackets. First: `text`. All docs in this file, by line: 53, 81, 101, 116, 333. (S)
- [ ] `lib/src/core/parser/openui_stream_parser.dart:148`: Parameters named in backticks instead of square brackets. First: `fullText`. All docs in this file, by line: 148, 166, 177, 386. (S)
- [ ] `lib/src/core/parser/parse_result.dart:32`: Parameters named in backticks instead of square brackets. First: `incomplete`. (S)
- [ ] `lib/src/core/parser/parser_errors.dart:12`: Parameters named in backticks instead of square brackets. First: `result`. (S)
- [ ] `lib/src/core/parser/preprocessor.dart:14`: Parameters named in backticks instead of square brackets. First: `text`. All docs in this file, by line: 14, 22, 85, 130. (S)
- [ ] `lib/src/core/parser/schema_validation.dart:40`: Parameters named in backticks instead of square brackets. First: `property`. All docs in this file, by line: 40, 46, 62, 76, 81, 87, 93, 105, 111, 116, 124. (M)
- [ ] `lib/src/core/parser/statement_merger.dart:21`: Parameters named in backticks instead of square brackets. First: `existing`. (S)
- [ ] `lib/src/core/parser/statements.dart:29`: Parameters named in backticks instead of square brackets. First: `text`. All docs in this file, by line: 29, 84. (S)
- [ ] `lib/src/core/parser/upstream_shape.dart:19`: Parameters named in backticks instead of square brackets. First: `value`. All docs in this file, by line: 19, 41, 58. (S)
- [ ] `lib/src/core/runtime/action_plan.dart:45`: Parameters named in backticks instead of square brackets. First: `steps`. All docs in this file, by line: 45, 48, 59, 62, 68, 85. (S)
- [ ] `lib/src/core/runtime/builtins.dart:73`: Parameters named in backticks instead of square brackets. First: `path`. (S)
- [ ] `lib/src/core/runtime/evaluator.dart:40`: Parameters named in backticks instead of square brackets. First: `prop`. All docs in this file, by line: 40, 100, 173, 223, 233, 243, 261, 974. (S)
- [ ] `lib/src/core/runtime/form_validation.dart:102`: Parameters named in backticks instead of square brackets. First: `rules`. All docs in this file, by line: 102, 134, 143. (S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:54`: Parameters named in backticks instead of square brackets. First: `schema`. All docs in this file, by line: 54, 165, 183, 431, 444, 466, 522, 550, 601. (M)
- [ ] `lib/src/core/runtime/query_manager.dart:15`: Parameters named in backticks instead of square brackets. First: `callback`. All docs in this file, by line: 15, 112, 128, 138, 208, 355, 371, 389, 428. (M)
- [ ] `lib/src/core/runtime/store.dart:30`: Parameters named in backticks instead of square brackets. First: `key`. All docs in this file, by line: 30, 33, 47, 72, 87. (S)
- [ ] `lib/src/core/runtime/tool_provider.dart:15`: Parameters named in backticks instead of square brackets. First: `name`. (S)
- [ ] `lib/src/core/values/js.dart:22`: Parameters named in backticks instead of square brackets. First: `codeUnit`. All docs in this file, by line: 22, 29, 33, 42, 51, 103, 136, 152, 160, 169, 229, 243, 247, 267, 281, 292, 320, 323, 361, 369, 385, 423. (M)
- [ ] `lib/src/core/values/openui_value.dart:32`: Parameters named in backticks instead of square brackets. First: `json`. (S)
- [ ] `lib/src/openui_renderer.dart:114`: Parameters named in backticks instead of square brackets. First: `url`. All docs in this file, by line: 114, 126, 171. (S)

### Use asserts liberally to detect contract violations

[Rule](../../STYLE_GUIDE.md#use-asserts-liberally-to-detect-contract-violations) · 1

- [ ] `analysis_options.yaml:93`: Requires a message on every assert; the guide says messages are not required and the root file turns the lint off. (S)

### Errors vs exceptions

[Rule](../../STYLE_GUIDE.md#errors-vs-exceptions) · 25

- [ ] `example/lib/main.dart:151` `_ExamplesPageState.build`: Ignores snapshot.hasError, so a failed asset load shows a spinner forever and hides the error. (S)
- [ ] `lib/src/chart/uspec.dart:332` `USpecParser.tryParse`: Catches everything, so a failed cast or a bug in an adapter becomes "not a chart", and it skips the adapters after the one that threw. Catch FormatException around jsonDecode and check types instead of casting (402, 508, 529, 577). (M)
- [ ] `lib/src/core/library/library_definition.dart:56` `LibraryDefinition.new`: A function or action (line 60) whose name is taken is left out without a log or an error, and a component with a duplicate name silently replaces the earlier one (_ordered). A skipped app component is at least logged. (S)
- [ ] `lib/src/core/runtime/evaluator.dart:632` `Evaluator._callFunction`: An app function that throws is caught with everything else and turned into a runtime-error about the program, without its stack trace. The app's own bug is reported as the agent's mistake. (**breaking**, S)
- [ ] `lib/src/core/runtime/form_validation.dart:209` `FormValidation._check`: A pattern rule that cannot be compiled, or that is not a string, lets every value pass. The README documents this, but no OpenUIError is reported, so the agent never learns its rule is ignored. (**breaking**, M)
- [ ] `lib/src/core/runtime/form_validation.dart:213` `FormValidation._check`: A validation rule with an unknown name, such as a misspelled one, is skipped without a report. (**breaking**, S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:325` `OpenUIRuntime._runQueries`: A query whose arguments failed to evaluate, or gave nothing, falls back to null, and QueryManager._startFetch then runs its tool with {}. The evaluation error is reported, but the tool still runs with arguments the agent did not write. (**breaking**, M)
- [ ] `lib/src/core/runtime/openui_runtime.dart:617` `OpenUIRuntime.trigger`: An action object that names a library action without calling it is dropped with a bare return, so the control does nothing and no error is reported. (**breaking**, S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:666` `OpenUIRuntime._runSteps`: A mutation whose arguments were written but evaluate to null, such as Mutation("delete", $missing), passes this check and runs the tool with {} two lines later. A fallback value drives a side effect, which the comment above says never happens; only a mutation written without arguments should run with {}. (**breaking**, S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:720` `OpenUIRuntime._runSteps`: An action step of an unknown type, or one that is not an object (line 652), is skipped without a report. (**breaking**, S)
- [ ] `lib/src/core/runtime/query_manager.dart:281` `QueryManager._startFetch`: Query arguments that are not an object, such as a list or a string, are replaced by {} without a report, and the tool runs with that. A mutation in the same state is rejected with an error. (**breaking**, S)
- [ ] `lib/src/core/runtime/query_manager.dart:287` `QueryManager._startFetch`: The error of a failed query call is caught without its stack trace, and only its text reaches the OpenUIError, so a bug thrown on the way to the tool cannot be traced. (S)
- [ ] `lib/src/core/runtime/query_manager.dart:414` `QueryManager.runMutation`: Catches everything a mutation call throws, Errors included, and keeps only its text: the stack trace is dropped and nothing goes to FlutterError.reportError. (S)
- [ ] `lib/src/engine/openui_engine.dart:140` `OpenUIEngine._libraryWithAppComponents`: An app component whose definition throws is an app bug, but it is reported as a text message, in debug builds only and without its stack trace. The original error object and trace are lost. (S)
- [ ] `lib/src/engine/openui_engine.dart:221` `OpenUIEngine._handle`: A link that is malformed or that the host will not open is dropped here without a report, so tapping such a button does nothing and neither the app nor the agent is told. The host's own open() does report a refused link, but it is never reached. (**breaking**, S)
- [ ] `lib/src/engine/openui_engine.dart:471` `_HostTools.callTool`: StateError is for misuse, but a reply removed before its tool starts is something a correct app can hit. It should be an exception. (S)
- [ ] `lib/src/engine/openui_engine.dart:477` `_HostTools.callTool`: The host's AIUIToolException is replaced by a _ToolFailure that keeps only the message; the original exception and its stack trace are dropped. (S)
- [ ] `lib/src/engine/openui_engine.dart:503` `_ToolFailure`: A type that is thrown must end in Exception; this one is named _ToolFailure. (S)
- [ ] `lib/src/library/components/openui_charts.dart:94` `buildOpenUIScatterChart`: Points without a usable x or y are left out silently. The schema check reports a wrong literal in the program, but not a value that comes from a tool or a $variable. The same goes for series values (233, 250), a series whose values are not a list (246) and slices (269, 276), so a chart with missing data looks complete. (**breaking**, M)
- [ ] `lib/src/library/components/openui_charts.dart:227` `_seriesOf`: Tabular series are collected in a map keyed by name, so two columns with the same or an empty label are silently merged into one series with doubled points. (**breaking**, S)
- [ ] `lib/src/library/components/openui_metrics.dart:89` `_TrendBadge.of`: A trend value that is no number is shown, and read out, as a change of 0 percent, as if it had been measured; the schema check only covers literals, so a value from a tool or a $variable is not reported. (**breaking**, S)
- [ ] `lib/src/library/openui_library.dart:267` `OpenUILibrary.replacing`: Replacing a component the library does not have is a caller mistake, but it is only an assert: in a release build the builder is silently dropped. Throw an ArgumentError. (**breaking**, S)
- [ ] `lib/src/library/openui_library.dart:310` `OpenUILibrary.removing`: Unknown names are only asserted, so in a release build a typo leaves the component in the library with nothing said. Throw an ArgumentError. (**breaking**, S)
- [ ] `lib/src/library/support/openui_support.dart:270` `OpenUIRemoteImage.build`: An image link that is blocked, is not a web link or that the media function refuses shows the same placeholder as one that failed to load, and nothing says so in debug builds, so the app developer cannot tell why. (S)
- [ ] `lib/src/openui_renderer.dart:147` `OpenUIRenderer.capabilities`: A component whose definition throws is dropped from the model's instructions by an empty catch, with no report. The engine reports it only in debug builds, and only once a conversation is shown, so an app that builds instructions elsewhere never learns of it. (S)

### Minimize the visibility scope of constants

[Rule](../../STYLE_GUIDE.md#minimize-the-visibility-scope-of-constants) · 9

- [ ] `lib/src/chart/chart_view.dart:1148`: About 30 library-level constants, each used by one method or class, sit between two classes, while the painters below keep theirs as static const members. ChartView could hold them the same way. (M)
- [ ] `lib/src/core/library/schemas/chat_library.dart:9` `chatComponents`: A global growable list used once, by LibraryDefinition.chat: any file of the core can change it for the whole app. (S)
- Global growable list used once, as chatComponents. (S)
  - [ ] `lib/src/core/library/schemas/chat_library.dart:97` `chatComponentGroups`
  - [ ] `lib/src/core/library/schemas/chat_library.dart:320` `chatExamples`
  - [ ] `lib/src/core/library/schemas/chat_library.dart:656` `chatAdditionalRules`
- Global growable list used once, by LibraryDefinition.standard; same as chatComponents. (S)
  - [ ] `lib/src/core/library/schemas/standard_library.dart:9` `standardComponents`
  - [ ] `lib/src/core/library/schemas/standard_library.dart:95` `standardComponentGroups`
  - [ ] `lib/src/core/library/schemas/standard_library.dart:337` `standardExamples`
  - [ ] `lib/src/core/library/schemas/standard_library.dart:446` `standardAdditionalRules`

### Avoid `if` chains or `?:` with enum values

[Rule](../../STYLE_GUIDE.md#avoid-if-chains-or--with-enum-values) · 9

- [ ] `lib/src/core/parser/expression_parser.dart:82` `ExpressionParser._infixPrecedence`: Wildcard over TokenKind; same as _parsePrefix. (S)
- [ ] `lib/src/core/parser/expression_parser.dart:185` `ExpressionParser._parsePrefix`: default: over TokenKind, so a token kind added later silently reads as null instead of failing analysis. (S)
- [ ] `lib/src/core/parser/expression_parser.dart:211` `ExpressionParser._parseInfix`: Wildcard over TokenKind when reading a member name; same as _parsePrefix. (S)
- [ ] `lib/src/core/parser/expression_parser.dart:219` `ExpressionParser._parseInfix`: default: over TokenKind; same as _parsePrefix. (S)
- [ ] `lib/src/core/parser/expression_parser.dart:258` `ExpressionParser._parseObject`: Wildcard over TokenKind when reading an object key; same as _parsePrefix. (S)
- [ ] `lib/src/core/parser/statements.dart:152` `Statements.split`: default: with an empty branch over TokenKind; same as ExpressionParser._parsePrefix. (S)
- [ ] `lib/src/library/components/openui_charts.dart:210` `_hasShape`: A wildcard over USpecKind hides a kind added later; list the remaining kinds, as the chart area does. (S)
- [ ] `lib/src/library/support/openui_form_fields.dart:119` `_Collector.visit`: An empty default over the sealed OpenUIValue silences the exhaustiveness check, so a value type added later is skipped unnoticed. (S)
- [ ] `lib/src/library/support/openui_support.dart:308` `openUIDecodeWidth`: A wildcard over BoxFit, with none handled by an if above; one exhaustive switch covers both. (S)

### Prefer explicit types on public APIs, avoid `dynamic`

[Rule](../../STYLE_GUIDE.md#prefer-explicit-types-on-public-apis-avoid-dynamic) · 3

- [ ] `analysis_options.yaml:3`: strict-casts, strict-inference and strict-raw-types, which the guide says the analyzer runs with, are not set for this package. lib already passes with all three. (S)
- [ ] `lib/src/chart/chart_theme.dart:15` `kDefaultChartSeriesColors`: A constant used as a default has an inferred type, as has kMaxDonutHoleRatio (26); declare List&lt;Color> and double. (S)
- [ ] `lib/src/chart/uspec.dart:492` `USpecParser._asPointValue`: Takes dynamic, as do _plotlyAxisTitle (557), _wrappedTitle (635), _vegaLiteHeatmap (752) and _asDouble (826); Object? keeps the static checks. (S)

### Import conventions inside the package

[Rule](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 1

- [ ] `analysis_options.yaml:26`: Enables the lint that forbids the relative imports the guide requires; the root file turns it off. (S)

### Avoid `@visibleForTesting`

[Rule](../../STYLE_GUIDE.md#avoid-visiblefortesting) · 1

- [ ] `lib/src/chart/chart_view.dart:42` `ChartView.legendKey`: A member that exists only so that tests can find the legend; prefix it with debug or find the legend by its text. (S)

### Never add timeouts, and avoid other race conditions

[Rule](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 6

- [ ] `lib/src/core/openui_test_interface.dart:216` `debugInteract`: Waits for the runtime by yielding ten times, a number with no reason given. A program that needs an eleventh turn fails for no visible reason; wait for the pending calls instead. (M)
- Asserts on a wall-clock Stopwatch time under 5 seconds, so it can fail on a slow or loaded machine. (M)
  - [ ] `test/src/core/library/prompt_generator_test.dart:318`
  - [ ] `test/src/core/library/prompt_generator_test.dart:350`
  - [ ] `test/src/core/parser/limits_test.dart:174`
  - [ ] `test/src/core/parser/statements_test.dart:69`
  - [ ] `test/src/core/values/js_to_number_test.dart:44`

### Avoid magic numbers

[Rule](../../STYLE_GUIDE.md#avoid-magic-numbers) · 29

- [ ] `lib/src/chart/chart_view.dart:143` `ChartView.build`: Repeats the plot padding as literals (also 146 and 148) although _kPlotHorizontalPadding and _kPlotVerticalPadding exist, and 1055 and 1117 repeat _kAxisLabelGap. (S)
- [ ] `lib/src/chart/chart_view.dart:304` `ChartView._buildLineChart`: The fill of an area chart is a bare 0.15 while the radar's has a name; the label tolerances 0.001 (475) and 0.01 (492, 1064), the legend's 12, 4, 6, 2, 11 and 0.9 (1250-1266) and the third of the width at 692 are bare too. (S)
- [ ] `lib/src/core/parser/preprocessor.dart:49` `Preprocessor.stripFences`: The fence length is a bare 3 here and on line 79; _FenceStripper names the same number _fenceLength. (S)
- [ ] `lib/src/core/runtime/builtins.dart:143` `Builtins._swapCase`: Bare code units 0x61, 0x7a, 0x41, 0x5a and 0x20; the other files of the core name them. (S)
- [ ] `lib/src/core/runtime/evaluator.dart:491` `Evaluator._callFreeNames`: The argument count of @Each is a bare 3 here and on lines 718 and 876; Materializer names it _eachArgumentCount. (S)
- [ ] `lib/src/core/runtime/pattern_matcher.dart:422` `_Parser._characterEscape`: The 32 that turns a letter into its control character is neither named nor explained. (S)
- [ ] `lib/src/core/runtime/pattern_matcher.dart:435` `_Parser._characterEscape`: The 7 that limits a \u{...} escape to six digits is neither named nor explained. (S)
- [ ] `lib/src/library/components/openui_card.dart:115` `_Source.build`: The badge size 18 and the gaps 6 (134) and 2 (153) are literals, while the rest of the card takes its spacing from the theme. (S)
- [ ] `lib/src/library/components/openui_card_blocks.dart:31` `buildOpenUISnippetCardBlock`: Each block passes its own unexplained card widths (31-32, 70-71, 118-119, 222-223, 272-273), heights (174, 184, 305), text opacities (146, 315, 329) and the three-column limit (580), none named or themeable. (M)
- [ ] `lib/src/library/components/openui_card_text.dart:234` `_IconBadge.build`: The badge sizes and the shares 0.28 (corner, 244) and 0.45 (icon, 248), the gap of 2 (44, 92) and the image height 140 (204) are unnamed; the corner ignores the radii of the theme. (S)
- [ ] `lib/src/library/components/openui_choices.dart:300` `_OpenUISelection.build`: The disabled opacity, the picture height 80 (398) and the border width 1.5 (426) are unnamed literals. (S)
- [ ] `lib/src/library/components/openui_data_display.dart:108` `buildOpenUIEntityList`: The 0.6 opacity of the lines between rows and the icon size 20 (25) are unnamed; openui_card.dart names the same 0.6 for its border and openui_layout.dart 57 repeats it as a literal. (S)
- [ ] `lib/src/library/components/openui_disclosures.dart:103` `buildOpenUISteps`: The connecting line is placed with literals (1, 4 and 2 at 103-106) next to a marker of 24 (89); name the line width and the gap so that the 1 reads as half the line. (S)
- [ ] `lib/src/library/components/openui_disclosures.dart:312` `_OpenUITabsState.build`: The tab padding and the 3 around the bar (292) are literals although the theme has spacing, so an app that sets its spacing leaves the tabs as they are. (**breaking**, S)
- [ ] `lib/src/library/components/openui_disclosures.dart:501` `_Disclosures.build`: The same 200 ms is written out here, at 589, in openui_callout.dart 112 and in openui_view.dart 164, with no shared name. (S)
- [ ] `lib/src/library/components/openui_disclosures.dart:585` `_OpenUICarouselState.build`: The swipe threshold and the dot size and gap of 6 (608-613) are unnamed. (S)
- [ ] `lib/src/library/components/openui_fields.dart:589` `_OpenUISliderState.build`: The limit of 1000 divisions is explained 46 lines further down, and the tolerance 1e-9 not at all; both deserve a name, as does the 1e15 at 523, which openui_charts.dart names _maxMagnitude. (S)
- [ ] `lib/src/library/components/openui_layout.dart:101` `_OpenUIFlex.build`: Why columns are at least 140 wide with more than two children and 160 otherwise, and never more than four (102), is not said. (S)
- [ ] `lib/src/library/components/openui_lists.dart:67` `buildOpenUIListBlock`: Adds an unexplained 2 to a theme spacing, as do line 160, openui_tables.dart 88 and openui_data_display.dart 61. (S)
- [ ] `lib/src/library/components/openui_lists.dart:125` `buildOpenUIListBlock`: The divider indents are the leading size plus the default medium spacing written out, so they no longer line up when the text size scales the leading or an app sets mSpacing; line 150 does the same with 26. (**breaking**, S)
- [ ] `lib/src/library/components/openui_metrics.dart:116` `_TrendBadge.build`: The padding, the gaps of 2 (43, 119) and the icon size 12 (123) are literals instead of theme spacing or named constants. (S)
- [ ] `lib/src/library/components/openui_tables.dart:104` `_OpenUITableState.build`: The widest cell (260), the placeholder of 5 rows, 14 high with a radius of 4 (254-264), and the default and allowed column widths (311-312) are unnamed. (S)
- [ ] `lib/src/library/support/openui_actions.dart:314` `_OpenUIPressableState.build`: The pressed opacity is an unnamed literal, and appearance an app cannot theme. (S)
- [ ] `lib/src/library/support/openui_icon_map.dart:42` `_loose`: A name longer than 64 characters is not looked up loosely, with no name or reason for the limit. (S)
- [ ] `lib/src/library/support/openui_pickers.dart:46` `pickOpenUIDate`: The first (1900) and last (2200) year of the date picker have no name and no reason, and the documentation does not mention them. (S)
- [ ] `lib/src/library/support/openui_support.dart:51` `OpenUISurface.build`: The 0.5 hairline is written out in many files with no name or theme field: also openui_card.dart 40, openui_layout.dart 57, openui_tables.dart 145, 166, 450 and 482, openui_lists.dart 126 and 151, openui_disclosures.dart 475 and openui_choices.dart 68. (S)
- [ ] `lib/src/library/support/openui_support.dart:369` `openUIJsonText`: 1e21 is where Dart switches to exponent notation, but nothing says so; openui_number_format.dart 14 repeats the same number and check. (S)
- [ ] `lib/src/library/support/openui_support.dart:415` `OpenUITagPill.build`: Icon sizes 16, 14 and 12 and the gap of 4 (428) are literals; the gap has a token (xsSpacing) and an app cannot set any of them through the theme. (S)
- [ ] `lib/src/library/support/openui_support.dart:421` `OpenUITagPill.build`: The opacity of a tinted background is an unnamed literal in many places although openUIHighlightAlpha (0.12) exists: also openui_card_text.dart 228 (0.14) and 230 (0.12), openui_callout.dart 135 (0.12), openui_metrics.dart 112 (0.12) and openui_text_blocks.dart 108 (0.08). (S)

### Common boilerplates for `operator ==` and `hashCode`

[Rule](../../STYLE_GUIDE.md#common-boilerplates-for-operator--and-hashcode) · 2

- [ ] `lib/src/core/runtime/action_event.dart:69` `OpenUIActionEvent.hashCode`: == compares params and formState, but the hash leaves both out. (S)
- [ ] `lib/src/core/runtime/query_manager.dart:600` `QuerySnapshot.hashCode`: Hashes only the keys of values, loading and the number of errors, while == compares everything. The class also hand-writes list and map equality that the rest of the core takes from package:collection. (S)

### Override `toString` on debuggable objects

[Rule](../../STYLE_GUIDE.md#override-tostring-on-debuggable-objects) · 2

- [ ] `lib/src/core/runtime/action_event.dart:72` `OpenUIActionEvent.toString`: Prints params, which can hold values evaluated from what the person entered. (S)
- [ ] `lib/src/core/values/openui_value.dart:78` `OpenUIValue.toString`: Prints the whole value as JSON. Values hold form state, so this can put what a person typed, a field marked secret included, into a log or an error message. (S)

### Be explicit about `dispose()` and the object lifecycle

[Rule](../../STYLE_GUIDE.md#be-explicit-about-dispose-and-the-object-lifecycle) · 2

- [ ] `lib/src/core/runtime/openui_runtime.dart:201` `OpenUIRuntime.dispose`: Neither this doc nor the class doc says who must call dispose, only to keep one runtime per reply. (S)
- [ ] `lib/src/core/runtime/query_manager.dart:476` `QueryManager.dispose`: Neither this doc nor the class doc says who must call dispose. (S)

### Prefer early returns

[Rule](../../STYLE_GUIDE.md#prefer-early-returns) · 6

- [ ] `lib/src/chart/chart_view.dart:133` `ChartView.build`: Assigns content in two branches to wrap it afterwards; extract the wrapping or return per branch. (S)
- [ ] `lib/src/chart/heatmap_chart_view.dart:63` `HeatmapChartView.build`: The whole grid is built inside an else to be assigned to content; a separate method with an early return for no grid reads flatter. (S)
- [ ] `lib/src/library/components/openui_choices.dart:392` `_OptionCard.build`: topContent is reassigned through nested ifs; a helper that returns the picture, the icon or null says the same with early returns. (S)
- [ ] `lib/src/library/components/openui_fields.dart:465` `buildOpenUIDatePicker`: Assigns content in both branches and then only returns it; return in each branch. (S)
- [ ] `lib/src/library/components/openui_lists.dart:36` `buildOpenUIListBlock`: Assigns leading in two branches in the middle of a 90-line local function; move it to a helper that returns per branch. (S)
- [ ] `lib/src/library/openui_node_view.dart:318` `openUIChildrenOf`: key is assigned in two branches of a loop; a small function that returns it is clearer. (S)

### Make each test entirely self-contained

[Rule](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 3

- [ ] `test/src/library/components/openui_layout_components_test.dart:51`: _Counted.layouts is a mutable static counter shared by every test in the file; keep the count in the test and pass it in. (S)
- [ ] `test/src/library/openui_library_test.dart:152`: The runtime created inline is never disposed; keep it in a local and call addTearDown(runtime.dispose). (S)
- [ ] `test/src/library/openui_theme_test.dart:35`: A top-level late variable is written by _resolve and read by a test; return the text theme from the helper instead. (S)

### Prefer more test files, avoid long test files

[Rule](../../STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files) · 11

- [ ] `test/src/chart/chart_semantics_test.dart:1`: 863 lines; split into chart_semantics_{facts,equality,strings}_test.dart. (M)
- [ ] `test/src/chart/chart_view_test.dart:1`: 1542 lines; split into chart_view_{axes_and_series,heatmap,theming,legend,pie_percentages,semantics}_test.dart. (M)
- [ ] `test/src/core/library/library_definition_test.dart:1`: 842 lines; split into library_definition_{members,json_schema,spec,compiled_schema,prompt}_test.dart. (M)
- [ ] `test/src/core/library/portable_component_test.dart:1`: 1183 lines; split into portable_component_{names,prop_types,definitions,malformed_input,placeable}_test.dart. (M)
- [ ] `test/src/core/library/prompt_generator_test.dart:1`: 1132 lines; split into prompt_{flags,tools,sections,components,actions_and_functions,library_spec}_test.dart. (M)
- [ ] `test/src/core/runtime/evaluator_test.dart:1`: 1063 lines; split into evaluator_{operators,builtins,each,budget,library_calls,bindings}_test.dart. (M)
- [ ] `test/src/core/runtime/openui_runtime_test.dart:1`: 744 lines; split into openui_runtime_{streaming,actions,fields,restored_state,evaluation}_test.dart. (M)
- [ ] `test/src/library/components/openui_card_components_test.dart:1`: 690 lines; split into tag_and_entity_list, metrics, icon_and_image_text, card_blocks and text_scale_and_direction _test.dart files. (M)
- [ ] `test/src/library/components/openui_form_components_test.dart:1`: 819 lines; split into form_{fields,validation,bound_fields}, choices, slider, date_picker and buttons _test.dart files. (M)
- [ ] `test/src/library/components/openui_layout_components_test.dart:1`: 722 lines; split into stack, tabs, accordion, section_block, modal, table and card_block_actions _test.dart files. (M)
- [ ] `test/src/openui_renderer_test.dart:1`: 1052 lines; split into openui_renderer_{capabilities,view,actions,tools_and_state,errors,app_components,conversation}_test.dart, with _Host and the fake components in a support file (pure fakes built per test). (M)

### Test through the public API

[Rule](../../STYLE_GUIDE.md#test-through-the-public-api) · 97

- Imports lib/src internals (chart) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/chart/chart_semantics_kinds_test.dart:2`
  - [ ] `test/src/chart/chart_semantics_test.dart:2`
- [ ] `test/src/chart/chart_theme_test.dart:4`: Imports lib/src internals (chart, resolved_chart_theme) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (chart_theme, chart_view, uspec) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/chart/chart_view_curve_test.dart:6`
  - [ ] `test/src/chart/chart_view_horizontal_bar_test.dart:5`
  - [ ] `test/src/chart/chart_view_pie_shape_test.dart:4`
  - [ ] `test/src/chart/chart_view_radar_test.dart:4`
  - [ ] `test/src/chart/chart_view_radial_test.dart:6`
  - [ ] `test/src/chart/chart_view_single_stacked_bar_test.dart:3`
  - [ ] `test/src/chart/chart_view_stacked_bar_test.dart:4`
- [ ] `test/src/chart/chart_view_intrinsics_test.dart:3`: Imports lib/src internals (chart_view, uspec) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/chart/chart_view_single_stacked_bar_test.dart:223`: _labels and _labelColors read the private painter's parts through dynamic, so a rename fails at run time; assert what is painted or seen. (M)
- [ ] `test/src/chart/chart_view_test.dart:4`: Imports lib/src internals (chart_semantics, chart_strings, chart_theme and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (uspec) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/chart/uspec_equality_test.dart:2`
  - [ ] `test/src/chart/uspec_test.dart:2`
- [ ] `test/src/core/library/agents_instructions_test.dart:5`: Imports lib/src internals (component_schema, library_definition, portable_component and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/library/component_schema_test.dart:4`: Imports lib/src internals (component_schema, prop_type) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/library/library_adding_content_test.dart:4`: Imports lib/src internals (component_schema, library_definition, prompt_options and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/library/library_definition_test.dart:4`: Imports lib/src internals (component_schema, library_definition, prompt_options and 6 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/library/library_removing_test.dart:4`: Imports lib/src internals (component_schema, library_definition, prompt_options and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/library/portable_component_test.dart:7`: Imports lib/src internals (component_schema, portable_component, prop_type and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/library/prompt_generator_test.dart:4`: Imports lib/src internals (component_schema, prompt_generator, prompt_options) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/library/prompt_options_test.dart:4`: Imports lib/src internals (prompt_options) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (prop_type) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/core/library/prop_schema_test.dart:4`
  - [ ] `test/src/core/library/prop_type_test.dart:4`
- [ ] `test/src/core/library/spec_library.dart:1`: Imports lib/src internals (component_schema, library_definition, prompt_generator and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/openui_library_definition_test.dart:7`: Imports lib/src internals (portable_component, prompt_options, prop_type and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/openui_library_schema_test.dart:2`: Imports lib/src internals (openui_library_schema, builtin_calls, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/ast_test.dart:8`: Imports lib/src internals (ast) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/entry_test.dart:2`: Imports lib/src internals (openui_library_schema, openui_lang_parser, parse_result and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/expression_parser_test.dart:2`: Imports lib/src internals (ast, expression_parser, lexer) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/incremental_preprocessor_test.dart:4`: Imports lib/src internals (incremental_preprocessor, preprocessor) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/lexer_test.dart:4`: Imports lib/src internals (lexer, token) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/limits_test.dart:5`: Imports lib/src internals (openui_library_schema, ast, expression_parser and 5 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/materialization_cache_test.dart:4`: Imports lib/src internals (openui_library_schema, openui_test_interface, materializer and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/materializer_test.dart:2`: Imports lib/src internals (openui_library_schema, ast, openui_lang_parser and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (openui_library_schema, openui_test_interface, ast and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/core/parser/openui_stream_parser_test.dart:4`
  - [ ] `test/src/core/runtime/evaluator_test.dart:2`
- [ ] `test/src/core/parser/parse_result_equality_test.dart:6`: Imports lib/src internals (openui_library_schema, ast, parse_result and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/parse_result_test.dart:2`: Imports lib/src internals (openui_library_schema, openui_lang_parser, parse_result) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/parser_errors_test.dart:2`: Imports lib/src internals (openui_library_schema, openui_lang_parser, parser_errors and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/preprocessor_test.dart:2`: Imports lib/src internals (preprocessor) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/references_test.dart:2`: Imports lib/src internals (openui_library_schema, ast, openui_lang_parser and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/schema_validation_test.dart:2`: Imports lib/src internals (openui_library_schema, materializer, openui_lang_parser and 4 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/statement_merger_test.dart:2`: Imports lib/src internals (statement_merger) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/statements_test.dart:2`: Imports lib/src internals (lexer, statements, token) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/stream_parser_fuzz_test.dart:5`: Imports lib/src internals (openui_library_schema, openui_test_interface, openui_lang_parser and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/stream_parser_long_reply_test.dart:5`: Imports lib/src internals (library_definition, openui_library_schema, openui_test_interface and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/stream_parser_ohrid_test.dart:6`: Imports lib/src internals (openui_library_definition, openui_library_schema, openui_test_interface and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/parser/token_test.dart:8`: Imports lib/src internals (token) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/action_plan_test.dart:2`: Imports lib/src internals (parse_result, action_plan, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/fake_tools.dart:3`: Imports lib/src internals (tool_provider, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/form_validation_test.dart:2`: Imports lib/src internals (form_validation, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (openui_node, openui_runtime) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/core/runtime/openui_runtime_image_link_test.dart:2`
  - [ ] `test/src/core/runtime/openui_runtime_state_updates_test.dart:2`
- [ ] `test/src/core/runtime/openui_runtime_test.dart:2`: Imports lib/src internals (library_definition, openui_action_event, openui_node and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/pattern_matcher_test.dart:2`: Imports lib/src internals (pattern_matcher) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/query_manager_test.dart:2`: Imports lib/src internals (query_manager, tool_provider, openui_value and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/spec_runtime.dart:1`: Imports lib/src internals (openui_library_schema, openui_test_interface) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/store_test.dart:2`: Imports lib/src internals (store, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/runtime/tool_provider_test.dart:2`: Imports lib/src internals (tool_provider) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (js, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/core/values/js_math_test.dart:2`
  - [ ] `test/src/core/values/json_probe_test.dart:5`
- Imports lib/src internals (js) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/core/values/js_number_to_string_test.dart:4`
  - [ ] `test/src/core/values/js_to_number_test.dart:5`
- [ ] `test/src/core/values/js_semantics_test.dart:4`: Imports lib/src internals (parse_result, js, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/core/values/openui_value_test.dart:5`: Imports lib/src internals (ast, openui_value) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/example_gallery_test.dart:5`: Imports lib/src internals (chart_view, openui_view) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/components/openui_card_components_test.dart:3`: Imports lib/src internals (openui_library, openui_resolved_theme, openui_theme and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/components/openui_chart_components_test.dart:4`: Imports lib/src internals (chart, openui_node, openui_library and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/components/openui_choices_test.dart:4`: Imports lib/src internals (openui_library, openui_icon_map) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (openui_resolved_theme, openui_theme) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/library/components/openui_components_test.dart:3`
  - [ ] `test/src/library/openui_theme_test.dart:4`
- Imports lib/src internals (openui_node, openui_library, openui_resolved_theme and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/library/components/openui_content_components_test.dart:4`
  - [ ] `test/src/view/openui_view_test.dart:3`
- [ ] `test/src/library/components/openui_data_components_test.dart:3`: Imports lib/src internals (openui_node, openui_library) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/components/openui_data_components_test.dart:64`: Finds the private widget _TableSkeleton by its runtimeType name (also line 73); assert what a person sees or a semantics label instead. (S)
- [ ] `test/src/library/components/openui_form_components_test.dart:3`: Imports lib/src internals (openui_action_event, openui_node, openui_runtime and 5 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/components/openui_hidden_fields_test.dart:3`: Imports lib/src internals (openui_action_event, openui_node, openui_runtime and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/components/openui_inline_markdown_test.dart:2`: Imports lib/src internals (openui_node, openui_runtime, openui_library) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/components/openui_layout_components_test.dart:6`: Imports lib/src internals (openui_action_event, openui_node, openui_runtime and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (openui_action_event, openui_node, openui_runtime and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/library/openui_component_scope_action_test.dart:5`
  - [ ] `test/src/library/openui_component_scope_state_test.dart:3`
- [ ] `test/src/library/openui_component_scope_children_test.dart:3`: Imports lib/src internals (openui_node, openui_runtime, openui_component_scope and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/openui_component_scope_test.dart:3`: Imports lib/src internals (openui_component_scope, openui_library) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/openui_library_test.dart:5`: Imports lib/src internals (openui_library_definition, openui_card, openui_card_header and 5 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/openui_library_test.dart:227`: Parses a lib/src source file with a regex to list the OpenUIComponentName constants, so it breaks on formatting or a file move without any behavior change. (M)
- [ ] `test/src/library/openui_translations_test.dart:4`: Imports lib/src internals (openui_action_event, form_validation, openui_library and 3 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/support/openui_citations_test.dart:2`: Imports lib/src internals (openui_citations) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/support/openui_icon_map_test.dart:3`: Imports lib/src internals (openui_icon_map) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- Imports lib/src internals (openui_support) instead of the package exports. PR #51 already covers moving these to the public API. (M)
  - [ ] `test/src/library/support/openui_image_support_test.dart:3`
  - [ ] `test/src/library/support/openui_markdown_text_test.dart:3`
- [ ] `test/src/library/support/openui_item_context_test.dart:2`: Imports lib/src internals (openui_node, ast, openui_card_blocks and 1 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/library/support/openui_json_test.dart:2`: Imports lib/src internals (openui_node, openui_json) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/ohrid_test.dart:5`: Imports lib/src internals (openui_library_definition, openui_library_schema, openui_lang_parser and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/openui_error_test.dart:2`: Imports lib/src internals (openui_error) instead of the package exports. PR #51 already covers moving these to the public API. (M)
- [ ] `test/src/openui_test_app.dart:3`: Imports lib/src internals (openui_runtime, openui_library, openui_theme and 2 more) instead of the package exports. PR #51 already covers moving these to the public API. (M)

### Avoid abbreviations

[Rule](../../STYLE_GUIDE.md#avoid-abbreviations) · 17

- [ ] `lib/src/chart/chart_view.dart:1485` `_monotoneRun`: The curve is computed with p, n, h, d, m, a, b, h0 and h1, which only someone who knows the formula can follow; elsewhere in the file xi, si, idx, lo, hi, minV and maxV. (S)
- [ ] `lib/src/chart/uspec.dart:352` `USpecParser`: One-letter and clipped names throughout: s, p, ds, l, t, e, d, r, xv, yv, xCats, val, markStr. The types USpec, USeries and UPoint do not say what the U stands for either. (M)
- [ ] `lib/src/core/library/library_definition.dart:209` `LibraryDefinition.isBindable`: p for a prop schema, because prop is taken by the parameter. (S)
- [ ] `lib/src/core/openui_library_schema.dart:196` `ParamDef`: Param and Def for Parameter and Definition. (M)
- [ ] `lib/src/core/openui_library_schema.dart:244` `CallDef`: Def for Definition; the locals holding one are already named definition. (M)
- [ ] `lib/src/core/parser/ast.dart:610` `QueryStatement.deps`: deps for dependencies. Same in QueryStatementInfo and QueryNode. (S)
- deps for dependencies. (S)
  - [ ] `lib/src/core/parser/parse_result.dart:314` `QueryStatementInfo.deps`
  - [ ] `lib/src/core/runtime/query_manager.dart:45` `QueryNode.deps`
- [ ] `lib/src/core/parser/preprocessor.dart:49` `Preprocessor.stripFences`: Positions named i, j and k (32, 49, 61) in one function, none a loop counter. (S)
- [ ] `lib/src/core/parser/statements.dart:41` `Statements.autoClose`: One-character name for a code unit; the rest of the core calls it unit. (S)
- [ ] `lib/src/core/runtime/form_validation.dart:187` `FormValidation._check`: n for the field's number, here and on line 191. (S)
- [ ] `lib/src/core/runtime/tree_reuse.dart:44` `_reuseValue`: next and previous shortened to n and p, on lines 44 to 51. (S)
- [ ] `lib/src/library/openui_theme.dart:233` `OpenUIThemeData.sSpacing`: The public names sSpacing, mSpacing, lSpacing, xsSpacing, xlSpacing and xxlSpacing abbreviate their size, next to smallCornerRadius and mediumCornerRadius, which spell it out; xsSpacing also defaults to the token xxs and sSpacing to xs. (**breaking**, M)
- [ ] `lib/src/library/support/openui_icon_map.dart:87` `_map`: The icon set is called i, a loop counter name, over 136 lines. (S)
- [ ] `lib/src/openui_error.dart:121` `OpenUIErrorCode.excessArgs`: Public constant with Args for Arguments. The wire value can stay excess-args. (**breaking**, S)
- [ ] `test/src/core/runtime/query_manager_test.dart:357`: A QueryManager is named m. (S)
- [ ] `test/src/library/openui_theme_test.dart:124`: One-letter names for themes and styles: d in _read and _readResolved, and c, s, t in the tests (lines 225, 243, 293). (S)

### Naming rules for callbacks and typedefs

[Rule](../../STYLE_GUIDE.md#naming-rules-for-callbacks-and-typedefs) · 1

- [ ] `lib/src/openui_renderer.dart:13` `OpenUIErrorHandler`: A public callback typedef is named FooCallback; this one ends in Handler. (**breaking**, S)

### Avoid double negatives in APIs

[Rule](../../STYLE_GUIDE.md#avoid-double-negatives-in-apis) · 11

- [ ] `lib/src/chart/chart_theme_lerp.dart:16` `bothSet`: Returns a bool but does not read as a check; areBothSet does. (S)
- [ ] `lib/src/core/library/prop_type.dart:521` `PropSchema.required`: A bool getter that does not read as a check; the getter next to it is isSchemaRequired. (S)
- [ ] `lib/src/core/parser/openui_lang_parser.dart:335` `PartialReference.holdsBack`: A bool method that does not read as a check. (S)
- [ ] `lib/src/core/parser/parse_result.dart:122` `ParseMeta.incomplete`: A bool named negatively; isComplete would be the positive form. (S)
- [ ] `lib/src/core/parser/schema_validation.dart:31` `Checked.isInvalid`: A bool named negatively; isValid would be the positive form. (S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:159` `OpenUIRuntime.rootMayFollowQueries`: A bool getter that does not read as a check, such as canRootFollowQueries. (S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:529` `OpenUIRuntime.allowsImageLink`: A bool method that does not read as a check, such as canLoadImage. (S)
- [ ] `lib/src/engine/openui_engine.dart:130` `OpenUIEngine._shows`: A bool method that does not read as a check; its comment asks whether the reply is still the engine's, not whether it shows. (S)
- [ ] `lib/src/library/components/openui_callout.dart:73` `_CalloutState._dismisses`: A bool getter that does not read as a check, such as _shouldDismiss. (S)
- [ ] `lib/src/library/components/openui_choices.dart:257` `_OpenUISelection._single`: A bool getter that does not read as a check, such as _isSingle. (S)
- [ ] `lib/src/library/support/openui_actions.dart:21` `openUIActionChecksForm`: Does not read as a check, and neither does _stepChecksForm (27); shouldOpenUIActionCheckForm would. (S)

### Qualify variables and methods used only for debugging

[Rule](../../STYLE_GUIDE.md#qualify-variables-and-methods-used-only-for-debugging) · 1

- [ ] `lib/src/core/openui_test_interface.dart:303` `parseResultJson`: Test-only like the other functions of this file, but the only one without the debug prefix. (S)

### Avoid "new" / "old" modifiers

[Rule](../../STYLE_GUIDE.md#avoid-new--old-modifiers) · 2

- [ ] `lib/src/core/runtime/evaluator.dart:848` `Evaluator._substitute`: Results named newObject, newLeft, newCondition, newArgs and so on, on lines 848 to 903. The function already calls one of them substituted. (S)
- [ ] `lib/src/core/runtime/tree_reuse.dart:66` `_reuseFields`: old for the value of the previous tree. (S)

### Avoid checking in comments that ask questions

[Rule](../../STYLE_GUIDE.md#avoid-checking-in-comments-that-ask-questions) · 1

- [ ] `lib/src/library/openui_theme.dart:311` `OpenUIThemeData.code`: The tag is a ticket number rather than a workstream, and there is no link to the issue. (S)

### Minimize inline comments

[Rule](../../STYLE_GUIDE.md#minimize-inline-comments) · 13

- [ ] `lib/src/chart/chart_semantics.dart:374` `ChartSemantics._formatValue`: Describes a mistake of an earlier version; so does heatmap_chart_view.dart 257. The rule being kept is enough. (S)
- [ ] `lib/src/chart/chart_view.dart:166` `ChartView`: Banner comments split the class into ten sections; a 1500-line file is better split into one file per kind of chart. (M)
- [ ] `lib/src/chart/chart_view.dart:608` `ChartView._pieSections`: Tells what the code used to do instead of why it does what it does now; so do the comments at 377, 931 and 1075. (S)
- [ ] `lib/src/chart/uspec.dart:457` `USpecParser._tryChartJs`: Describes an earlier version of the parser, as do 374, 445, 730 and 749; the banners at 337, 391, 501, 563, 641, 692, 776 and 802 only repeat the names of the methods under them. (S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:295` `OpenUIRuntime._publishState`: The comment restates the early return under it. (S)
- [ ] `lib/src/library/components/openui_card_blocks.dart:84` `buildOpenUIOverviewCardBlock`: Repeats the documentation of the function word for word. (S)
- [ ] `test/src/chart/chart_semantics_test.dart:353`: Comments narrate an earlier implementation or bug, which means nothing to a reader who never saw it (lines 353). (S)
- [ ] `test/src/chart/chart_semantics_test.dart:618`: Comments narrate how the code used to behave, which means nothing to a reader who never saw the change (lines 618). (S)
- [ ] `test/src/chart/chart_view_curve_test.dart:70`: Comments narrate how the code used to behave, which means nothing to a reader who never saw the change (lines 70). (S)
- [ ] `test/src/chart/chart_view_test.dart:130`: Comments narrate how the code used to behave, which means nothing to a reader who never saw the change (lines 130, 168, 227, 258). (S)
- [ ] `test/src/chart/chart_view_test.dart:593`: Comments narrate an earlier implementation or bug, which means nothing to a reader who never saw it (lines 593, 611). (S)
- [ ] `test/src/chart/uspec_test.dart:168`: Comments narrate how the code used to behave, which means nothing to a reader who never saw the change (lines 168, 435). (S)
- [ ] `test/src/chart/uspec_test.dart:191`: Comments narrate an earlier implementation or bug, which means nothing to a reader who never saw it (lines 191, 464). (S)

### Order other class members in a way that makes sense

[Rule](../../STYLE_GUIDE.md#order-other-class-members-in-a-way-that-makes-sense) · 6

- [ ] `lib/src/core/parser/openui_stream_parser.dart:391` `OpenUIStreamParser`: A static method used by _readPending is at the bottom of the class, 150 lines from its only caller. (S)
- [ ] `lib/src/core/runtime/openui_runtime.dart:114` `OpenUIRuntime`: A static constant sits after the mutable private fields, and _streaming (94) among them, away from the other notifiers. (S)
- [ ] `lib/src/engine/openui_engine.dart:391` `_OpenUIReply`: Fields are declared between and after methods (391, 406 to 415), so the state of a reply has to be collected from the whole class. (S)
- [ ] `lib/src/library/components/openui_fields.dart:194` `_OpenUITextFieldState`: Fields are scattered between getters and methods: _filled after the getters and _hadFocus (223) after dispose. (S)
- [ ] `lib/src/library/components/openui_modal.dart:149` `_OpenUIModalState`: A static field and the _key getter come after build, away from the other state. (S)
- [ ] `lib/src/library/support/openui_actions.dart:83` `OpenUIFormValidation`: dispose sits between the first fields and the private ones it follows (78); the fields belong together at the top. (S)

### Use braces for long function bodies

[Rule](../../STYLE_GUIDE.md#use-braces-for-long-function-bodies) · 24

- [ ] `example/lib/main.dart:342`: Arrow bodies that wrap over several lines, where a block reads better; lines 325 and 342. (S)
- [ ] `lib/src/chart/chart_semantics.dart:292`: Arrow bodies that wrap over several lines, where a block reads better; lines 292, 313, 341 and 355. (S)
- [ ] `lib/src/chart/chart_strings.dart:168`: Arrow bodies that wrap over several lines, where a block reads better; lines 168. (S)
- [ ] `lib/src/chart/chart_theme.dart:425`: Arrow bodies that wrap over several lines, where a block reads better; lines 380 and 425. (S)
- [ ] `lib/src/chart/chart_theme_lerp.dart:28`: Arrow bodies that wrap over several lines, where a block reads better; lines 28 and 37. (S)
- [ ] `lib/src/chart/chart_view.dart:225`: Arrow bodies that wrap over several lines, where a block reads better; lines 225, 642, 870 and 1072. (S)
- [ ] `lib/src/chart/uspec.dart:276`: Arrow bodies that wrap over several lines, where a block reads better; lines 127, 154, 276, 291, 305, 809 and 836. (S)
- [ ] `lib/src/core/library/prop_type.dart:159` `PropType`: => bodies that span several lines, on lines 159, 220, 271, 281, 304, 373, 381, 439 and 449. (S)
- [ ] `lib/src/core/runtime/builtins.dart:61` `Builtins`: => bodies that span several lines, on lines 61 and 85. (S)
- => body that spans several lines. (S)
  - [ ] `lib/src/core/runtime/openui_runtime.dart:288` `OpenUIRuntime._currentState`
  - [ ] `lib/src/core/runtime/tree_reuse.dart:96` `_byStatement`
- [ ] `lib/src/core/runtime/pattern_matcher.dart:521`: => bodies that span several lines, on lines 521 and 530. (S)
- [ ] `lib/src/core/runtime/query_manager.dart:99` `QueryManager`: => bodies that span several lines, on lines 99, 256, 333, 582 and 652. (S)
- [ ] `lib/src/library/components/openui_charts.dart:284`: Arrow bodies that wrap over several lines, where a block reads better; lines 284 and 302. (S)
- [ ] `lib/src/library/components/openui_choices.dart:26`: Arrow bodies that wrap over several lines, where a block reads better; lines 26, 34, 209, 218 and 225. (S)
- [ ] `lib/src/library/components/openui_disclosures.dart:181`: Arrow bodies that wrap over several lines, where a block reads better; lines 181. (S)
- [ ] `lib/src/library/components/openui_fields.dart:238`: Arrow bodies that wrap over several lines, where a block reads better; lines 151, 164, 172, 238 and 559. (S)
- [ ] `lib/src/library/openui_node_view.dart:180`: Arrow bodies that wrap over several lines, where a block reads better; lines 180, 203 and 217. (S)
- [ ] `lib/src/library/openui_resolved_theme.dart:35`: Arrow bodies that wrap over several lines, where a block reads better; lines 35. (S)
- [ ] `lib/src/library/openui_theme.dart:446`: Arrow bodies that wrap over several lines, where a block reads better; lines 43, 446, 449, 452 and 539. (S)
- [ ] `lib/src/library/support/openui_actions.dart:197`: Arrow bodies that wrap over several lines, where a block reads better; lines 197. (S)
- [ ] `lib/src/library/support/openui_grid.dart:37`: Arrow bodies that wrap over several lines, where a block reads better; lines 37, 153, 157 and 211. (S)
- [ ] `lib/src/library/support/openui_json.dart:34`: Arrow bodies that wrap over several lines, where a block reads better; lines 34. (S)
- [ ] `lib/src/view/openui_view_scope.dart:136`: Arrow bodies that wrap over several lines, where a block reads better; lines 136. (S)

### Component structure

[Rule](../../STYLE_GUIDE.md#component-structure) · 23

- [ ] `lib/src/chart/chart_view.dart:447` `ChartView._categoryGutter`: Category names are measured as left-to-right whatever the ambient direction, here and in _truncate (736), and are right-aligned with a non-directional TextAlign at 498; the x-axis labels at 1106 do use the ambient direction. (S)
- [ ] `lib/src/chart/chart_view.dart:1153`: The value-axis (40) and category-axis (28) gutters are fixed, so scaled tick labels are cut or run into the plot; only the horizontal bar measures its labels. (**breaking**, M)
- [ ] `lib/src/chart/chart_view.dart:1226`: The single stacked bar stays 24 pixels thick, and _paintLabel drops a label taller than the bar, so all percentages disappear once the text size grows. (**breaking**, S)
- [ ] `lib/src/chart/heatmap_chart_view.dart:12`: Row labels get 40 pixels and column labels a 28-pixel strip (16) at every text size, so scaled labels are cut. (S)
- [ ] `lib/src/chart/heatmap_chart_view.dart:79` `HeatmapChartView.build`: Row labels use centerRight and right padding (81) and the legend a left inset (148), while the surrounding Rows flip under RTL, so the labels hug the far edge and the legend is offset on the wrong side. Needs the directional variants. (S)
- [ ] `lib/src/chart/heatmap_chart_view.dart:207` `_ScaleLegend.build`: The gradient always runs left to right, but the Row with the lowest and highest value under it flips in RTL, so the legend says the opposite of what the colors mean. (S)
- [ ] `lib/src/library/components/openui_callout.dart:144` `_CalloutState._content`: Whether a callout is a warning, an error or a success is only in its color and an icon without a semantic label, and its appearance is not announced (no live region) although a bound one is gone after 3 seconds. (**breaking**, S)
- [ ] `lib/src/library/components/openui_card_blocks.dart:568` `_block`: Carousel cards and the smallest grid column (580) have fixed widths in logical pixels that do not grow with the text size, so large text is squeezed; the source cards in openui_card.dart scale theirs. (**breaking**, S)
- [ ] `lib/src/library/components/openui_choices.dart:142` `buildOpenUIRadioGroup`: A radio wraps OpenUIPressable, which always adds the button trait and is passed selected, in a second Semantics with checked, so it reads as a selected button and a checked radio at once; the pressable has checked and inMutuallyExclusiveGroup for this. (**breaking**, S)
- [ ] `lib/src/library/components/openui_choices.dart:319` `_OpenUISelection.build`: Option cards keep a 140-pixel minimum column at every text size, so large text is squeezed into three columns. (**breaking**, S)
- [ ] `lib/src/library/components/openui_disclosures.dart:121` `buildOpenUISteps`: The step number ignores the person's text size although its circle is already scaled with it, so the number stays small in a bigger circle. (**breaking**, S)
- [ ] `lib/src/library/components/openui_disclosures.dart:300` `_OpenUITabsState.build`: Each tab has the tab role, but the bar around them has no tabBar role and the content no tabPanel role, so assistive technologies do not see one group of tabs. (**breaking**, S)
- [ ] `lib/src/library/components/openui_layout.dart:101` `_OpenUIFlex.build`: The smallest column of a wrapping row does not scale with the text size, so large text ends up in columns too narrow for it. (**breaking**, S)
- [ ] `lib/src/library/components/openui_lists.dart:61` `buildOpenUIListBlock`: The row number ignores the person's text size although its circle is already scaled with it. (**breaking**, S)
- [ ] `lib/src/library/components/openui_tables.dart:463` `_OpenUIEditableTableState.build`: Columns of an editable table have a fixed pixel width that does not grow with the text size, for headers and cells (488) alike. (**breaking**, S)
- [ ] `lib/src/library/components/openui_text_blocks.dart:119` `buildOpenUITextCallout`: The variant (warning, danger, success) is only the color of the bar; nothing says it to a screen reader. (**breaking**, S)
- [ ] `lib/src/library/support/openui_actions.dart:296` `_OpenUIPressableState.build`: Always says it is a button, also when it is a radio, a checkbox or a tab, so chips and option cards are announced with two conflicting roles. (**breaking**, S)
- [ ] `lib/src/view/openui_view.dart:114` `OpenUIView.build`: The spinner has no semantics of its own and gets no label here, so a screen reader is told nothing while the root waits on a query; OpenUITranslations.loading exists. (**breaking**, S)
- [ ] `lib/src/view/openui_view.dart:173` `_QueryLoading.build`: The spinner over a dimmed view has no semantics label, so a reload of the data is silent for a screen reader. (**breaking**, S)
- [ ] `test/src/chart/chart_view_test.dart:1`: No widget test under TextDirection.rtl for the legend, title and pie, line and bar charts (only horizontal bars and the single stacked bar are covered), although their layout is directional; each layout needs one. (M)
- [ ] `test/src/library/components/openui_content_components_test.dart:1`: No widget test under TextDirection.rtl for Callout, TextCallout and ImageGallery, although their layout is directional; each layout needs one. (M)
- [ ] `test/src/library/components/openui_form_components_test.dart:1`: No widget test under TextDirection.rtl for form fields, choices, sliders and buttons, although their layout is directional; each layout needs one. (M)
- [ ] `test/src/library/components/openui_layout_components_test.dart:1`: No widget test under TextDirection.rtl for Tabs, Accordion, SectionBlock, Carousel, Table and ListBlock (only the Stack row is covered), although their layout is directional; each layout needs one. (M)

### Theme system

[Rule](../../STYLE_GUIDE.md#theme-system) · 5

- [ ] `example/lib/main.dart:274` `_ExamplePageState.build`: Hard-codes spacing here and at 302, while the same file reads context.streamSpacing for its card. (S)
- [ ] `lib/src/chart/chart_theme.dart:56` `ChartThemeData`: copyWith (196), merge (244), lerp (272), == (352) and hashCode (380) are written by hand over 20 fields instead of generated from @themeGen. (M)
- [ ] `lib/src/chart/chart_theme_lerp.dart:24`: A library of hand-written lerp helpers that exists only because the chart theme does not use the generator. (S)
- [ ] `lib/src/library/openui_theme.dart:327` `OpenUIThemeData`: Defaults for code (319) and metric live in the theme data class instead of with the code that resolves them, and set font sizes by hand although every other default comes from a token. (S)
- [ ] `lib/src/library/openui_theme.dart:356` `OpenUIThemeData`: merge, lerp (405), == (500) and hashCode (539) are written by hand over 33 fields; only copyWith is generated, so a field added later has to be added in five places. The comment at 396 gives the reason for lerp only. (M)

### Icons

[Rule](../../STYLE_GUIDE.md#icons) · 9

- [ ] `example/lib/main.dart:112` `_Toggles.actionsOf`: Uses Material icons for the theme switch, and for Replay at line 267, although the file reads context.streamIcons elsewhere. (S)
- [ ] `lib/src/library/components/openui_disclosures.dart:597` `_OpenUICarouselState.build`: Swaps the glyph by hand under RTL, but Stream's arrow and chevron icons have matchTextDirection and mirror by themselves, so the icon is flipped twice and points the wrong way in a right-to-left app. This is the previous-slide button. (**breaking**, S)
- [ ] `lib/src/library/components/openui_disclosures.dart:623` `_OpenUICarouselState.build`: Same double flip under RTL as line 597, on the next-slide button. (**breaking**, S)
- [ ] `lib/src/library/components/openui_lists.dart:100` `buildOpenUIListBlock`: Swaps the glyph by hand under RTL, but Stream's arrow and chevron icons have matchTextDirection and mirror by themselves, so the icon is flipped twice and points the wrong way in a right-to-left app. This is the chevron of a list row with an action. (**breaking**, S)
- [ ] `lib/src/library/components/openui_lists.dart:166` `buildOpenUIFollowUpBlock`: Same double flip under RTL as in the list rows (line 100), on the arrow of a follow-up suggestion. (**breaking**, S)
- [ ] `lib/src/library/components/openui_tables.dart:215` `_Pager.build`: Swaps the glyph by hand under RTL, but Stream's arrow and chevron icons have matchTextDirection and mirror by themselves, so the icon is flipped twice and points the wrong way in a right-to-left app. This is the previous-page button. (**breaking**, S)
- [ ] `lib/src/library/components/openui_tables.dart:232` `_Pager.build`: Same double flip under RTL as line 215, on the next-page button. (**breaking**, S)
- [ ] `lib/src/library/support/openui_icon_map.dart:24` `openUIIconOf`: Falls back to a Material icon for an unknown name; a missing icon belongs in stream_core_flutter. (**breaking**, S)
- [ ] `lib/src/library/support/openui_icon_map.dart:214` `_map`: Material icons stand in for building (214), dollar-sign (216) and cloud (220); a missing icon belongs in stream_core_flutter, and these draw in another style than the rest. (**breaking**, S)

### Translations

[Rule](../../STYLE_GUIDE.md#translations) · 6

- [ ] `lib/src/library/components/openui_charts.dart:186` `_OpenUIChartStrings`: The whole spoken summary of a chart (chart kind, series, categories, values, largest slice) comes from DefaultChartStrings and is always English, and OpenUITranslations has no member for it. It is the only thing a screen reader gets for a chart. (**breaking**, M)
- [ ] `lib/src/library/components/openui_fields.dart:453` `buildOpenUIDatePicker`: The picked day is shown as the wire format yyyy-MM-dd in every language; the display text needs a translations method, apart from the stored value. (**breaking**, M)
- [ ] `lib/src/library/components/openui_fields.dart:666` `_OpenUISliderState.build`: The shown value, its bounds (695, 696) and the spoken value (641) are written with JS.numberToString and joined with a literal dash, though OpenUITranslations says numbers reach a translation, which formats them for its language. (**breaking**, M)
- [ ] `lib/src/library/components/openui_tables.dart:102` `_OpenUITableState.build`: A missing cell draws, and reads out, a literal dash instead of a text from OpenUITranslations. (**breaking**, S)
- [ ] `lib/src/library/components/openui_tables.dart:134` `_OpenUITableState.build`: Upper-cases the agent's column label with String.toUpperCase, which ignores the locale (wrong for Turkish i); what the agent wrote is to be shown as written. (**breaking**, S)
- [ ] `lib/src/library/components/openui_tables.dart:613` `_CellEditorState.build`: A date cell shows the stored yyyy-MM-dd text to the person in every language instead of a date the translations format. (**breaking**, S)

### Name tests based on the behavior being tested

[Rule](../../TESTING.md#name-tests-based-on-the-behavior-being-tested) · 13

- [ ] `test/src/chart/chart_semantics_test.dart:125`: The name is about slice names and numbering, but the test only asserts valueMin and valueMax of negative values. (S)
- [ ] `test/src/chart/chart_view_test.dart:284`: Names describe a past bug with '(not a line fallback)' here and at the bubble, histogram and heatmap tests (lines 290, 296, 303). (S)
- [ ] `test/src/chart/uspec_test.dart:31`: The name mentions z, but no z value is in the input or asserted. (S)
- [ ] `test/src/core/library/library_definition_test.dart:720`: The name mentions the root, but only the component line is asserted. (S)
- [ ] `test/src/core/library/library_removing_test.dart:318`: The library has no component group, so no notes are set or asserted, although the name mentions them. (S)
- [ ] `test/src/core/library/prompt_generator_test.dart:738`: The name claims an order, but the test only asserts that the OpenUrl line is present. (S)
- The test checks another test's fixture, not a behavior; assert the precondition inside the test that relies on it. (S)
  - [ ] `test/src/core/parser/incremental_preprocessor_test.dart:120`
  - [ ] `test/src/core/parser/materialization_cache_test.dart:122`
  - [ ] `test/src/core/parser/openui_stream_parser_test.dart:377`
- [ ] `test/src/core/parser/preprocessor_test.dart:82`: The third assertion is for text that starts with prose ('Plan:'), not with a fence, so the name does not cover it. (S)
- [ ] `test/src/library/components/openui_card_components_test.dart:232`: The group is named after a past review, not a behavior or precondition; its unrelated tests belong with their components' files or groups. (S)
- [ ] `test/src/library/openui_component_scope_test.dart:36`: The name lists two getters and states no behavior; say what each gives, as two tests. (S)
- [ ] `test/src/openui_renderer_test.dart:294`: 'is read as before' refers to earlier behavior a reader never saw; say that the card is drawn from a fenced document. (S)

### One behavior per test

[Rule](../../TESTING.md#one-behavior-per-test) · 27

- [ ] `test/src/chart/chart_semantics_test.dart:600`: Asserts the summary of eight chart kinds, so one failure hides the rest. (S)
- [ ] `test/src/chart/chart_theme_test.dart:178`: Each generated test checks copyWith, merge, equality and hashCode together. (M)
- [ ] `test/src/chart/uspec_test.dart:31`: Parsing point sizes and reading beginAtZeroY are separate behaviors. (S)
- [ ] `test/src/chart/uspec_test.dart:112`: Two unrelated kind aliases in one test. (S)
- [ ] `test/src/chart/uspec_test.dart:262`: The radar mapping and the polarArea mapping are separate behaviors. (S)
- [ ] `test/src/core/parser/statement_merger_test.dart:50`: Deleting a statement and deleting one that is not there are separate behaviors. (S)
- [ ] `test/src/core/parser/statement_merger_test.dart:89`: Covers two different edge cases, an empty program and an empty patch. (S)
- [ ] `test/src/core/runtime/query_manager_test.dart:231`: Checks a fetch error end to end and then calls the queryError mapper for two other kinds. (S)
- [ ] `test/src/core/values/js_math_test.dart:15`: Half-up rounding and the handling of NaN, infinities and negative zero are separate behaviors (parseFloat at line 6 mixes several the same way). (S)
- [ ] `test/src/core/values/js_math_test.dart:25`: NaN propagation, zero ordering and plain min/max are separate behaviors. (S)
- [ ] `test/src/library/components/openui_card_components_test.dart:210`: The default size and the clamping of imageSize are separate behaviors. (S)
- [ ] `test/src/library/components/openui_card_components_test.dart:380`: Trailing name parts, category fallback and the generic icon are three behaviors. (S)
- [ ] `test/src/library/components/openui_card_components_test.dart:546`: Clamping, non-finite fallback and named gaps in one test. (S)
- [ ] `test/src/library/components/openui_chart_components_test.dart:91`: Dropping non-finite values and clamping huge ones are separate behaviors. (S)
- [ ] `test/src/library/components/openui_chart_components_test.dart:253`: Two unrelated rules (parts without positive values, radar with fewer than three spokes) over four charts. (S)
- [ ] `test/src/library/components/openui_chart_components_test.dart:282`: Tests two components in one test (the LineChart and AreaChart curve tests at line 75 do the same). (S)
- [ ] `test/src/library/components/openui_content_components_test.dart:353`: Listing text, badge styling and opening on tap in one test. (S)
- [ ] `test/src/library/components/openui_content_components_test.dart:516`: Details, paging and hiding the chrome are three behaviors. (S)
- [ ] `test/src/library/components/openui_form_components_test.dart:363`: Multiple selection and clearing a single choice are separate behaviors. (S)
- [ ] `test/src/library/openui_component_scope_test.dart:99`: Tests two getters, list reading, wrapping single values and the null case at once. (S)
- [ ] `test/src/library/openui_component_scope_test.dart:121`: Drawing a component, a list and a value, and skipping empty parts, are separate behaviors. (S)
- [ ] `test/src/library/openui_theme_test.dart:456`: Also asserts merging into an empty theme, merge(null) and merge(self) identity. (S)
- [ ] `test/src/library/openui_theme_test.dart:511`: Blending, switching at the midpoint, palette blending and lerp(self) identity in one test. (S)
- [ ] `test/src/openui_renderer_test.dart:221`: Covers two unrelated inputs: a reply with no root (reports parseFailed) and non-program content. (S)
- [ ] `test/src/openui_renderer_test.dart:501`: Checks query timing, no run during build and the userInitiated flag of a mutation in one test. (S)
- [ ] `test/src/openui_renderer_test.dart:521`: Checks both the refusal of a non-read-only tool in a Query and the Mutation that runs it. (S)
- [ ] `test/src/view/openui_view_test.dart:43`: Entrance animation per component and a type without a builder drawing nothing are two behaviors. (S)

### Only include relevant details in a test

[Rule](../../TESTING.md#only-include-relevant-details-in-a-test) · 1

- [ ] `test/src/library/components/openui_form_components_test.dart:159`: A leftover print of 'SIZES ...' debug output, with extra getSize calls that no assertion uses. (S)

### `group` is for shared preconditions, not for organizing a file

[Rule](../../TESTING.md#group-is-for-shared-preconditions-not-for-organizing-a-file) · 27

- [ ] `test/src/chart/chart_semantics_test.dart:9`: Groups named after a class, method, widget or topic instead of a shared precondition: 'ChartSemantics' (9), 'number formatting' (251), 'point sizes' (394), 'heatmap rows and columns' (426), 'equality' (475), 'DefaultChartStrings.chartSemanticsLabel' (599). (M)
- [ ] `test/src/chart/chart_theme_test.dart:8`: Groups named after a class, method, widget or topic instead of a shared precondition: 'ChartThemeData' (8), 'every field' (14), 'merge' (247), 'lerp' (262), 'equality' (402), 'ChartTheme' (426), 'ChartTheme crosses a route' (543). (M)
- [ ] `test/src/chart/chart_view_curve_test.dart:68`: Groups named after a class, method, widget or topic instead of a shared precondition: 'monotoneCurveSpots' (68). (S)
- [ ] `test/src/chart/chart_view_test.dart:12`: Groups named after a class, method, widget or topic instead of a shared precondition: 'ChartView' (12), 'category labels' (13), 'title' (86), 'multi-series bar' (129), 'gapped series' (165), 'heatmap' (302), 'theming' (343), 'precedence' (550), 'pie slice labels' (592), 'legend' (651), 'pie percentages' (1002), 'semantics' (1117). (M)
- [ ] `test/src/chart/uspec_equality_test.dart:21`: Groups named after a class, method, widget or topic instead of a shared precondition: 'UPoint equality' (21), 'USeries equality' (44), 'USpec equality' (102), 'USpec.copyWith' (192), 'toString' (246). (M)
- [ ] `test/src/chart/uspec_test.dart:5`: Groups named after a class, method, widget or topic instead of a shared precondition: 'USpecParser.tryParse' (5), 'native USpec schema' (14), 'Chart.js schema' (125), 'Plotly schema' (302), 'ECharts schema' (333), 'Highcharts schema' (372), 'Vega-Lite schema' (419), 'Flat pie schema' (519). (M)
- [ ] `test/src/core/runtime/openui_runtime_test.dart:44`: Groups named after a class, method, widget or topic instead of a shared precondition: 'streaming' (44), 'actions' (81), 'fields' (317). (S)
- [ ] `test/src/core/runtime/pattern_matcher_test.dart:160`: Groups named after a class, method, widget or topic instead of a shared precondition: 'input' (160). (S)
- [ ] `test/src/core/runtime/query_manager_test.dart:31`: Groups named after a class, method, widget or topic instead of a shared precondition: 'cacheKey' (31), 'refresh' (180), 'mutations' (249). (S)
- [ ] `test/src/library/components/openui_card_components_test.dart:198`: Groups named after a class, method, widget or topic instead of a shared precondition: 'ImageText' (198), 'ImageTextLarge' (218), 'EntityList size' (344), 'Icon' (368), 'text size and direction' (398), 'TagBlock' (465), 'card blocks' (489). (M)
- [ ] `test/src/library/components/openui_chart_components_test.dart:42`: Groups named after a class, method, widget or topic instead of a shared precondition: 'cartesian charts' (42), 'charts of parts' (230), 'ScatterChart' (292), 'colors' (320). (M)
- [ ] `test/src/library/components/openui_choices_test.dart:21`: Groups named after a class, method, widget or topic instead of a shared precondition: 'OptionCards topContent' (21), 'semantics of a choice' (41). (S)
- [ ] `test/src/library/components/openui_components_test.dart:79`: Groups named after a class, method, widget or topic instead of a shared precondition: 'CardHeader' (79), 'TextContent' (93). (S)
- [ ] `test/src/library/components/openui_content_components_test.dart:97`: Groups named after a class, method, widget or topic instead of a shared precondition: 'MarkDownRenderer' (97), 'CodeBlock' (157), 'Callout visibility' (177), 'citations' (262), 'sources strip' (308), 'images' (415), 'replacing a builder' (595). (M)
- [ ] `test/src/library/components/openui_data_components_test.dart:14`: Groups named after a class, method, widget or topic instead of a shared precondition: 'EditableTable' (14), 'Table' (52), 'ListBlock' (77). (S)
- [ ] `test/src/library/components/openui_form_components_test.dart:42`: Groups named after a class, method, widget or topic instead of a shared precondition: 'Form' (42), 'bound fields' (217), 'bound defaults' (236), 'choices' (291), 'Slider' (446), 'DatePicker' (491), 'buttons' (543), 'IconButton shape' (600), 'fields in their forms' (656), 'host themes' (754), 'sizes' (801). (M)
- [ ] `test/src/library/components/openui_inline_markdown_test.dart:18`: Groups named after a class, method, widget or topic instead of a shared precondition: 'block markers in a title' (18), 'Markdown in a choice label' (50). (S)
- [ ] `test/src/library/components/openui_layout_components_test.dart:66`: Groups named after a class, method, widget or topic instead of a shared precondition: 'Stack' (66), 'standard Card' (143), 'Tabs' (163), 'Accordion' (242), 'SectionBlock' (313), 'Modal' (366), 'size' (466), 'Table' (548), 'actions' (640). (M)
- [ ] `test/src/library/openui_library_test.dart:82`: Groups named after a class, method, widget or topic instead of a shared precondition: 'built-in libraries' (82), 'replacing' (117), 'removing' (162), 'equality' (207), 'component names' (223). (M)
- [ ] `test/src/library/openui_theme_test.dart:405`: Groups named after a class, method, widget or topic instead of a shared precondition: 'OpenUITheme.merge' (405), 'merge' (455), 'copyWith' (492), 'lerp' (510), 'equality' (569). (M)
- [ ] `test/src/library/support/openui_citations_test.dart:7`: Groups named after a class, method, widget or topic instead of a shared precondition: 'linkCitations' (7). (S)
- [ ] `test/src/library/support/openui_icon_map_test.dart:11`: Groups named after a class, method, widget or topic instead of a shared precondition: 'openUIIconOf' (11), 'openUIIconLabel' (91). (S)
- [ ] `test/src/library/support/openui_image_support_test.dart:6`: Groups named after a class, method, widget or topic instead of a shared precondition: 'openUIDecodeWidth' (6), 'openUIJsonText' (42). (S)
- [ ] `test/src/library/support/openui_item_context_test.dart:14`: Groups named after a class, method, widget or topic instead of a shared precondition: 'mergeOpenUIItemContext' (14), 'normalizeOpenUICompositeProps' (89). (S)
- [ ] `test/src/library/support/openui_json_test.dart:6`: Groups named after a class, method, widget or topic instead of a shared precondition: 'openUIPlainJson' (6). (S)
- [ ] `test/src/library/support/openui_markdown_text_test.dart:8`: Groups named after a class, method, widget or topic instead of a shared precondition: 'openUIImagesAsLinks' (8), 'openUIEscapeBlockMarkers' (61), 'inline Markdown in components' (101). (S)
- [ ] `test/src/openui_renderer_test.dart:165`: Groups named after a class, method, widget or topic instead of a shared precondition: 'capabilities' (165), 'view' (196), 'theme' (312), 'actions' (340), 'tools and state' (500), 'errors' (777), 'app components' (859), 'in a conversation' (915). (M)

## Found by script

### Imports the package's own files with `package:`. Use a relative import; another area is reached through its `<area>.dart`.

[Import conventions inside the package](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 381 · breaking: no

- [ ] `lib/src/chart/chart_semantics.dart`: 3
- [ ] `lib/src/chart/chart_strings.dart`: 3
- [ ] `lib/src/chart/chart_theme.dart`: 4
- [ ] `lib/src/chart/chart_view.dart`: 6
- [ ] `lib/src/chart/heatmap_chart_view.dart`: 6
- [ ] `lib/src/chart/resolved_chart_theme.dart`: 3
- [ ] `lib/src/chart/uspec.dart`: 2
- [ ] `lib/src/core/library/component_schema.dart`: 1
- [ ] `lib/src/core/library/library_definition.dart`: 8
- [ ] `lib/src/core/library/portable_component.dart`: 3
- [ ] `lib/src/core/library/prompt_generator.dart`: 5
- [ ] `lib/src/core/library/schemas/built_in_libraries.dart`: 2
- [ ] `lib/src/core/library/schemas/schema_dsl.dart`: 1
- [ ] `lib/src/core/openui_library_definition.dart`: 5
- [ ] `lib/src/core/openui_library_schema.dart`: 3
- [ ] `lib/src/core/openui_reply_program.dart`: 1
- [ ] `lib/src/core/openui_test_interface.dart`: 15
- [ ] `lib/src/core/parser/ast.dart`: 1
- [ ] `lib/src/core/parser/builtin_calls.dart`: 1
- [ ] `lib/src/core/parser/expression_parser.dart`: 3
- [ ] `lib/src/core/parser/incremental_preprocessor.dart`: 2
- [ ] `lib/src/core/parser/lexer.dart`: 2
- [ ] `lib/src/core/parser/materialization_cache.dart`: 2
- [ ] `lib/src/core/parser/materializer.dart`: 8
- [ ] `lib/src/core/parser/openui_lang_parser.dart`: 13
- [ ] `lib/src/core/parser/openui_stream_parser.dart`: 10
- [ ] `lib/src/core/parser/parse_result.dart`: 3
- [ ] `lib/src/core/parser/parser_errors.dart`: 3
- [ ] `lib/src/core/parser/preprocessor.dart`: 1
- [ ] `lib/src/core/parser/schema_validation.dart`: 6
- [ ] `lib/src/core/parser/statement_merger.dart`: 6
- [ ] `lib/src/core/parser/statements.dart`: 1
- [ ] `lib/src/core/parser/token.dart`: 1
- [ ] `lib/src/core/parser/upstream_shape.dart`: 3
- [ ] `lib/src/core/runtime/action_event.dart`: 1
- [ ] `lib/src/core/runtime/action_plan.dart`: 1
- [ ] `lib/src/core/runtime/builtins.dart`: 2
- [ ] `lib/src/core/runtime/evaluator.dart`: 12
- [ ] `lib/src/core/runtime/form_validation.dart`: 3
- [ ] `lib/src/core/runtime/openui_runtime.dart`: 16
- [ ] `lib/src/core/runtime/query_manager.dart`: 4
- [ ] `lib/src/core/runtime/store.dart`: 1
- [ ] `lib/src/core/runtime/tool_provider.dart`: 1
- [ ] `lib/src/core/runtime/tree_reuse.dart`: 2
- [ ] `lib/src/core/values/js.dart`: 2
- [ ] `lib/src/core/values/openui_value.dart`: 3
- [ ] `lib/src/engine/openui_engine.dart`: 12
- [ ] `lib/src/library/components/openui_buttons.dart`: 4
- [ ] `lib/src/library/components/openui_callout.dart`: 4
- [ ] `lib/src/library/components/openui_card.dart`: 5
- [ ] `lib/src/library/components/openui_card_blocks.dart`: 8
- [ ] `lib/src/library/components/openui_card_header.dart`: 3
- [ ] `lib/src/library/components/openui_card_text.dart`: 4
- [ ] `lib/src/library/components/openui_charts.dart`: 5
- [ ] `lib/src/library/components/openui_choices.dart`: 10
- [ ] `lib/src/library/components/openui_data_display.dart`: 4
- [ ] `lib/src/library/components/openui_disclosures.dart`: 6
- [ ] `lib/src/library/components/openui_fields.dart`: 10
- [ ] `lib/src/library/components/openui_form.dart`: 7
- [ ] `lib/src/library/components/openui_images.dart`: 4
- [ ] `lib/src/library/components/openui_layout.dart`: 4
- [ ] `lib/src/library/components/openui_lists.dart`: 5
- [ ] `lib/src/library/components/openui_markdown_renderer.dart`: 3
- [ ] `lib/src/library/components/openui_metrics.dart`: 4
- [ ] `lib/src/library/components/openui_modal.dart`: 4
- [ ] `lib/src/library/components/openui_tables.dart`: 7
- [ ] `lib/src/library/components/openui_text_blocks.dart`: 3
- [ ] `lib/src/library/components/openui_text_content.dart`: 4
- [ ] `lib/src/library/openui_component_name.dart`: 1
- [ ] `lib/src/library/openui_component_scope.dart`: 8
- [ ] `lib/src/library/openui_library.dart`: 23
- [ ] `lib/src/library/openui_resolved_theme.dart`: 2
- [ ] `lib/src/library/openui_translations.dart`: 1
- [ ] `lib/src/library/support/openui_actions.dart`: 7
- [ ] `lib/src/library/support/openui_form_fields.dart`: 4
- [ ] `lib/src/library/support/openui_item_context.dart`: 2
- [ ] `lib/src/library/support/openui_json.dart`: 1
- [ ] `lib/src/library/support/openui_node_props.dart`: 1
- [ ] `lib/src/library/support/openui_pickers.dart`: 1
- [ ] `lib/src/library/support/openui_support.dart`: 2
- [ ] `lib/src/openui_renderer.dart`: 7
- [ ] `lib/src/view/openui_stream_theme.dart`: 1
- [ ] `lib/src/view/openui_view.dart`: 8
- [ ] `lib/src/view/openui_view_scope.dart`: 4
- [ ] `lib/stream_agents_openui.dart`: 3

### Private members documented with `///`. Use `//`.

[Private members use `//`, not `///`](../../STYLE_GUIDE.md#private-members-use--not-) · 68 · breaking: no

- [ ] `lib/src/chart/chart_semantics.dart`: `ChartSemantics._formatValue` (370), `ChartSemantics._categoryCount` (384)
- [ ] `lib/src/chart/chart_strings.dart`: `DefaultChartStrings._names` (156), `DefaultChartStrings._count` (166)
- [ ] `lib/src/chart/chart_theme.dart`: `ChartThemeData._lerpPalette` (305)
- [ ] `lib/src/chart/chart_view.dart`: `ChartView._legendEntries` (248), `ChartView._piePercentage` (625), `ChartView._onSlice` (636), `ChartView._contrast` (645), `ChartView._hasNumericX` (868), `ChartView._sizeRange` (874), `ChartView._bubbleRadius` (882), `ChartView._makeBins` (925), `ChartView._toSpots` (956), `ChartView._categoryX` (973), `ChartView._hasCategoryKeys` (982), `ChartView._categoryLabels` (987), `ChartView._pointAt` (1022), `ChartView._titlesData` (1032), `_CategoryAxisLabel` (1081), `_PieSlice` (1144), `_LegendEntry` (1228), `_kMaxLegendEntries` (1231), `_ChartLegend` (1237), `_HistogramBin` (1450)
- [ ] `lib/src/chart/heatmap_chart_view.dart`: `_kRowLabelWidth` (9), `_kColumnLabelHeight` (14), `_kLegendBarHeight` (18), `HeatmapChartView._cellColor` (170), `_ScaleLegend` (181), `_HeatmapRow` (227), `_HeatmapGrid` (235)
- [ ] `lib/src/chart/resolved_chart_theme.dart`: `_kLightScale` (7), `_kDarkScale` (10)
- [ ] `lib/src/chart/uspec.dart`: `USpecParser._asPointValue` (489), `USpecParser._vegaLiteHeatmap` (745), `USpecParser._asDouble` (821)
- [ ] `lib/src/core/runtime/tree_reuse.dart`: `_reuseFields` (60), `_reuseItems` (74)
- [ ] `lib/src/library/components/openui_callout.dart`: `_dismissAfter` (43)
- [ ] `lib/src/library/components/openui_metrics.dart`: `_TrendBadge` (77)
- [ ] `lib/src/library/support/openui_form_fields.dart`: `_fieldTypes` (7)
- [ ] `lib/src/library/support/openui_support.dart`: `_maxDecodeWidth` (291)
- [ ] `test/src/chart/chart_semantics_kinds_test.dart`: `_twoSeries` (325), `_withUndrawn` (328)
- [ ] `test/src/chart/chart_view_horizontal_bar_test.dart`: `_categories` (261), `_single` (269), `_categoryGutter` (282), `_plotHeight` (286), `_wrapSized` (297)
- [ ] `test/src/chart/chart_view_pie_shape_test.dart`: `_plot` (176), `_wrapSized` (188)
- [ ] `test/src/chart/chart_view_radar_test.dart`: `_values` (189), `_wrapSized` (200)
- [ ] `test/src/chart/chart_view_radial_test.dart`: `_radial` (202), `_center` (217)
- [ ] `test/src/chart/chart_view_single_stacked_bar_test.dart`: `_bar` (204), `_labels` (219), `_labelColors` (226), `_wrapSized` (244)
- [ ] `test/src/chart/chart_view_stacked_bar_test.dart`: `_stacked` (332)
- [ ] `test/src/chart/chart_view_test.dart`: `_smallSlicesSpec` (1323), `_orderedFills` (1444), `_legendSwatchColors` (1474), `_wrapSized` (1485), `_wrapThemed` (1495), `_wrapDark` (1498), `_contrast` (1521)

### The first paragraph has more than one sentence. Move everything after the first sentence into its own paragraph.

[Dartdoc-specific requirements](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 5 · breaking: no

- [ ] `lib/src/library/openui_component_scope.dart`: `OpenUIComponentScope.string` (76)
- [ ] `lib/src/library/openui_theme.dart`: `OpenUIThemeData.title` (275), `OpenUIThemeData.merge` (353)
- [ ] `lib/src/library/openui_translations.dart`: `OpenUITranslations.saveChanges` (129), `OpenUITranslations.unnamedChartSlice` (208)

### The doc says "you", "your" or "we".

[Use the passive voice; recommend, do not require](../../STYLE_GUIDE.md#use-the-passive-voice-recommend-do-not-require) · 1 · breaking: no

- [ ] `lib/src/chart/chart_theme.dart`: 424

### British spelling in a comment or a Dart name. Values on the wire keep the backend's spelling and are not listed.

[Spelling](../../STYLE_GUIDE.md#spelling) · 16 · breaking: names: yes

- [ ] `lib/src/chart/heatmap_chart_view.dart`: 181
- [ ] `lib/src/chart/uspec.dart`: 167, 313, 320, 749, 753
- [ ] `lib/src/core/runtime/openui_runtime.dart`: 601, 610
- [ ] `lib/src/library/components/openui_buttons.dart`: 51
- [ ] `lib/src/library/components/openui_lists.dart`: 17
- [ ] `lib/src/library/components/openui_tables.dart`: 284
- [ ] `lib/src/library/openui_translations.dart`: 96, 99
- [ ] `lib/src/library/support/openui_actions.dart`: 35
- [ ] `test/src/chart/chart_view_test.dart`: 524
- [ ] `test/src/library/openui_component_scope_test.dart`: 16

### Uses `++` or `--`.

[Prefer `+=` over `++`](../../STYLE_GUIDE.md#prefer--over-) · 116 · breaking: no

- [ ] `lib/src/chart/chart_view.dart`: 355, 376, 394, 842, 942, 968, 1016, 1488, 1490, 1494, 1506, 1507
- [ ] `lib/src/chart/uspec.dart`: 416, 448, 459, 533, 538, 599, 662
- [ ] `lib/src/core/runtime/pattern_matcher.dart`: 231, 237, 260, 263, 266, 277, 295, 305, 316, 319, 322, 335, 341, 364, 369, 372, 393, 400, 421, 427, 466, 470, 477, 486, 508, 511, 612, 629, 643, 691
- [ ] `lib/src/core/runtime/tree_reuse.dart`: 80
- [ ] `lib/src/engine/openui_engine.dart`: 396, 401
- [ ] `lib/src/library/components/openui_callout.dart`: 90, 99
- [ ] `lib/src/library/components/openui_card_blocks.dart`: 590
- [ ] `lib/src/library/components/openui_disclosures.dart`: 610
- [ ] `lib/src/library/components/openui_fields.dart`: 688
- [ ] `lib/src/library/components/openui_tables.dart`: 142, 254, 258, 396
- [ ] `lib/src/library/openui_theme.dart`: 457
- [ ] `lib/src/library/support/openui_citations.dart`: 67, 92, 101
- [ ] `lib/src/library/support/openui_form_fields.dart`: 131
- [ ] `lib/src/library/support/openui_icon_map.dart`: 49
- [ ] `lib/src/library/support/openui_support.dart`: 139, 153, 162, 178, 183
- [ ] `test/src/chart/chart_semantics_test.dart`: 660, 672
- [ ] `test/src/chart/chart_view_curve_test.dart`: 72, 86
- [ ] `test/src/chart/chart_view_horizontal_bar_test.dart`: 75, 92, 109, 265
- [ ] `test/src/chart/chart_view_radar_test.dart`: 13
- [ ] `test/src/chart/chart_view_stacked_bar_test.dart`: 178, 200, 225, 228
- [ ] `test/src/chart/chart_view_test.dart`: 49, 804, 826, 844
- [ ] `test/src/core/library/portable_component_test.dart`: 964, 980, 994, 1008, 1018, 1139, 1142, 1170, 1179
- [ ] `test/src/core/library/prompt_generator_test.dart`: 1096
- [ ] `test/src/core/openui_library_definition_test.dart`: 490, 504
- [ ] `test/src/core/runtime/openui_runtime_test.dart`: 674
- [ ] `test/src/library/components/openui_chart_components_test.dart`: 362, 390
- [ ] `test/src/library/components/openui_layout_components_test.dart`: 60, 127, 131, 550
- [ ] `test/src/library/openui_translations_test.dart`: 284, 292, 293, 455, 468
- [ ] `test/src/openui_renderer_test.dart`: 932, 977, 1009

### Marked `@visibleForTesting`. Test through the public API, or prefix the name with `debug`.

[Avoid `@visibleForTesting`](../../STYLE_GUIDE.md#avoid-visiblefortesting) · 11 · breaking: no

- [ ] `lib/src/chart/chart_view.dart`: `monotoneCurveSpots` (1464)
- [ ] `lib/src/core/library/skipped_component_log.dart`: `skippedComponentLog` (15)
- [ ] `lib/src/core/openui_test_interface.dart`: `debugMergeStatements` (50), `debugParse` (57), `debugParseErrors` (63), `debugStreamParseSteps` (70), `debugStreamParseComplete` (79), `debugEvaluate` (100), `debugInteract` (189), `debugValidate` (288), `parseResultJson` (302)

### A library-level constant without the `k` prefix. Prefer a constant on the class it belongs to.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 9 · breaking: exported ones: yes

- [ ] `lib/src/core/library/schemas/chat_library.dart`: `chatRoot` (6)
- [ ] `lib/src/core/library/schemas/schema_dsl.dart`: `string` (11), `number` (14), `boolean` (17), `any` (20), `action` (23), `validationRules` (27)
- [ ] `lib/src/core/library/schemas/standard_library.dart`: `standardRoot` (6)
- [ ] `lib/src/library/support/openui_support.dart`: `openUIHighlightAlpha` (13)

### A private library-level constant without the `_k` prefix, where the same package uses `_k` elsewhere.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 84 · breaking: no

- [ ] `lib/src/core/parser/incremental_preprocessor.dart`: `_lineFeed` (295), `_doubleQuote` (296), `_hash` (297), `_singleQuote` (298), `_slash` (299), `_backslash` (300), `_backtick` (301)
- [ ] `lib/src/core/runtime/pattern_matcher.dart`: `_nul` (717), `_backspace` (718), `_tab` (719), `_lineFeed` (720), `_verticalTab` (721), `_formFeed` (722), `_carriageReturn` (723), `_space` (724), `_exclamation` (725), `_dollar` (726), `_openParen` (727), `_closeParen` (728), `_star` (729), `_plus` (730), `_comma` (731), `_hyphen` (732), `_dot` (733), `_digit0` (734), `_digit1` (735), `_digit9` (736), `_colon` (737), `_lessThan` (738), `_equals` (739), `_greaterThan` (740), `_question` (741), `_upperA` (742), `_upperB` (743), `_upperD` (744), `_upperP` (745), `_upperS` (746), `_upperW` (747), `_upperZ` (748), `_openBracket` (749), `_backslash` (750), `_closeBracket` (751), `_caret` (752), `_underscore` (753), `_lowerA` (754), `_lowerB` (755), `_lowerC` (756), `_lowerD` (757), `_lowerF` (758), `_lowerK` (759), `_lowerN` (760), `_lowerP` (761), `_lowerR` (762), `_lowerS` (763), `_lowerT` (764), `_lowerU` (765), `_lowerV` (766), `_lowerW` (767), `_lowerX` (768), `_lowerZ` (769), `_openBrace` (770), `_pipe` (771), `_closeBrace` (772), `_lowercaseBit` (775), `_maxCodePoint` (778)
- [ ] `lib/src/library/components/openui_callout.dart`: `_dismissAfter` (44)
- [ ] `lib/src/library/components/openui_card.dart`: `_borderOpacity` (60), `_sourceWidth` (182)
- [ ] `lib/src/library/components/openui_charts.dart`: `_defaultPalette` (146), `_minHeight` (158), `_maxHeight` (159), `_maxMagnitude` (291)
- [ ] `lib/src/library/components/openui_images.dart`: `_imageHeight` (41), `_tileExtent` (42)
- [ ] `lib/src/library/components/openui_layout.dart`: `_flexibleTypes` (68)
- [ ] `lib/src/library/components/openui_modal.dart`: `_smallSheetFloor` (157)
- [ ] `lib/src/library/components/openui_text_blocks.dart`: `_verticalSeparatorHeight` (82), `_barWidth` (155)
- [ ] `lib/src/library/support/openui_form_fields.dart`: `_fieldTypes` (8)
- [ ] `lib/src/library/support/openui_icon_map.dart`: `_inverting` (54), `_categoryFallbacks` (59)
- [ ] `lib/src/library/support/openui_json.dart`: `_maxSafeInteger` (57)
- [ ] `lib/src/library/support/openui_support.dart`: `_maxDecodeWidth` (292)
- [ ] `lib/src/openui_renderer.dart`: `_fence` (180)

### The callback or builder takes several values, so the next one is a breaking change. Pass one details or props object.

[Pass callbacks and builders a single details object](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 1 · breaking: yes

- [ ] `lib/src/openui_renderer.dart`: `OpenUIErrorHandler` (11)

### A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.

[Don't add abstract members to types consumers implement](../../style_guides/API_DESIGN.md#dont-add-abstract-members-to-types-consumers-implement) · 4 · breaking: yes

- [ ] `lib/src/library/openui_theme.dart`: `OpenUIThemeData` (108)
- [ ] `lib/src/library/openui_translations.dart`: `OpenUITranslations` (46), `DefaultOpenUITranslations` (224), `OpenUITranslationsDelegate` (424)

### A long `&&`/`||` chain over separate checks. Write one early return per check.

[Prefer early returns](../../STYLE_GUIDE.md#prefer-early-returns) · 2 · breaking: no

- [ ] `lib/src/core/parser/preprocessor.dart`: `Preprocessor._isFence` (189)
- [ ] `lib/src/core/runtime/pattern_matcher.dart`: `PatternMatcher.hasMatch` (79)

### Uses `setUp`. Call a local helper inside each test.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 5 · breaking: no

- [ ] `test/src/core/runtime/openui_runtime_image_link_test.dart`: 15
- [ ] `test/src/core/runtime/openui_runtime_test.dart`: 18, 178
- [ ] `test/src/core/runtime/query_manager_test.dart`: 25, 250

### Uses `tearDown`. Use `addTearDown` where the resource is created.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 3 · breaking: no

- [ ] `test/src/core/runtime/openui_runtime_image_link_test.dart`: 25
- [ ] `test/src/core/runtime/openui_runtime_test.dart`: 31, 187

### A group inside a group. Split the file.

[Use `group` sparingly, only for tight clusters](../../STYLE_GUIDE.md#use-group-sparingly-only-for-tight-clusters) · 30 · breaking: no

- [ ] `test/src/chart/chart_semantics_test.dart`: 90, 251, 394, 426
- [ ] `test/src/chart/chart_theme_test.dart`: 14, 247, 262, 402
- [ ] `test/src/chart/chart_view_test.dart`: 13, 86, 129, 165, 302, 343, 550, 592, 651, 1002, 1117
- [ ] `test/src/chart/uspec_test.dart`: 14, 125, 302, 333, 372, 396, 419, 519
- [ ] `test/src/core/runtime/openui_runtime_test.dart`: 175
- [ ] `test/src/library/components/openui_layout_components_test.dart`: 466
- [ ] `test/src/openui_renderer_test.dart`: 312

### No golden test

[Golden tests](../../STYLE_GUIDE.md#golden-tests) · 23

No golden test. The golden setup itself (`alchemist`, the test config, the `update_goldens` workflow) comes first. Listed by component file, and the two chart views.

- [ ] `openui_buttons`
- [ ] `openui_callout`
- [ ] `openui_card`
- [ ] `openui_card_blocks`
- [ ] `openui_card_header`
- [ ] `openui_card_text`
- [ ] `openui_charts`
- [ ] `openui_choices`
- [ ] `openui_data_display`
- [ ] `openui_disclosures`
- [ ] `openui_fields`
- [ ] `openui_form`
- [ ] `openui_images`
- [ ] `openui_layout`
- [ ] `openui_lists`
- [ ] `openui_markdown_renderer`
- [ ] `openui_metrics`
- [ ] `openui_modal`
- [ ] `openui_tables`
- [ ] `openui_text_blocks`
- [ ] `openui_text_content`
- [ ] `ChartView`
- [ ] `HeatmapChartView`
