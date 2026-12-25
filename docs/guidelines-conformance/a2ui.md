# stream_agents_a2ui

Part of the [conformance report](README.md): how to read it is explained there.

296 findings from reading the code, and 224 places found by script.

## From reading the code

### Pass callbacks and builders a single details object

[Rule](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 2

- [ ] `lib/src/catalog/a2ui_component_scope.dart:47` `A2UIComponentScope`: The builder input lacks what the default builders use: `a2uiReportOnce`, `a2uiAccessibilityOf`, `a2uiTypeOf`, `a2uiFillsWidth`, the resolved theme and the media URL function are all internal. An app can wrap a default through `A2UICatalog.basic[type]`, but can't rebuild one with a change. (**breaking**, L)
- [ ] `lib/src/surface/a2ui_surface_scope.dart:13` `A2UIMediaUrl`: The callback gets a bare `Uri` and gives a bare `Uri?`. It can't learn whether the media is an image, a video or audio, or which reply it is in, and can't answer with request headers or a signed URL that needs an await, without a breaking change. (**breaking**, M)

### Don't add abstract members to types consumers implement

[Rule](../../style_guides/API_DESIGN.md#dont-add-abstract-members-to-types-consumers-implement) · 1

- [ ] `lib/src/localization/a2ui_translations.dart:39` `A2UITranslations`: Apps are told to implement this abstract class and that new strings will be added as abstract members, which breaks every implementation in a minor release. The style guide's own Translations section asks for this shape, so the two guides disagree. (**breaking**, M)

### Accept the most general type that works

[Rule](../../style_guides/API_DESIGN.md#accept-the-most-general-type-that-works) · 3

- [ ] `lib/src/catalog/a2ui_theme.dart:117` `A2UIThemeData.cornerRadius`: Typed as one `double` radius, while the card and `StreamSheetThemeData` take a `BorderRadiusGeometry`, so an app can't round corners separately. (**breaking**, M)
- [ ] `lib/src/catalog/a2ui_theme.dart:122` `A2UIThemeData.buttonCornerRadius`: Typed as one `double` radius, while the button shape it feeds takes a `BorderRadiusGeometry`. (**breaking**, M)
- [ ] `lib/src/catalog/a2ui_theme.dart:127` `A2UIThemeData.controlCornerRadius`: Typed as one `double` radius, while the text input style and `ClipRRect` it feeds take a `BorderRadiusGeometry`. (**breaking**, M)

### Wrap values that might grow

[Rule](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) · 1

- [ ] `lib/src/catalog/a2ui_component_scope.dart:166` `A2UIComponentScope.validationErrors`: Failing checks reach a builder as bare message strings, though each already has a severity and a code. A custom builder can't show warnings or information, which every basic input draws through the internal `a2uiCheckFailuresOf`. (**breaking**, M)

### Introduction

[Rule](../../STYLE_GUIDE.md#introduction) · 1

- [ ] `analysis_options.yaml:1`: Doesn't include `all_lint_rules.yaml` through the root options, but lists its own older set. 89 lints the root turns on are off here, among them `discarded_futures`, `unawaited_futures`, `use_build_context_synchronously`, `avoid_print`, `avoid_dynamic_calls` and `depend_on_referenced_packages`. (L)

### Getters should be cheap

[Rule](../../STYLE_GUIDE.md#getters-should-be-cheap) · 5

- [ ] `lib/src/catalog/a2ui_component_scope.dart:170` `A2UIComponentScope.isValid`: Both this and `validationErrors` evaluate the component's checks on first read, and `validationErrors` builds a list on every read, though builders read them during `build`. (**breaking**, M)
- [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:58` `_A2UIChoicePickerState._options`: Parses all options into a list on every read, in each build and each tap. (S)
- [ ] `lib/src/core/a2ui_node.dart:220` `A2UINode.failingChecks`: The first read after a change evaluates every check, runs the functions they call, and reports malformed results. That is work with side effects behind a getter. (M)
- [ ] `lib/src/core/a2ui_processor.dart:131` `A2UIProcessor.surfaceIds`: Copies the keys into a list on every read, and `A2UIEngine.view` reads it up to twice on each build. (S)
- [ ] `lib/src/engine/a2ui_instructions.dart:49` `A2UIInstructions.text`: Each read sorts and encodes the whole catalog as JSON and joins the prompt. (S)

### Layers

[Rule](../../STYLE_GUIDE.md#layers) · 3

- [ ] `lib/src/a2ui_error.dart:3`: The error type imports the renderer above it for a doc link only, which makes `core`, `catalog` and `engine` depend on the renderer in a circle. (S)
- [ ] `lib/src/catalog/a2ui_resolved_theme.dart:4` `A2UIResolvedTheme`: `catalog` imports `surface`, which imports `catalog` back; the two files import each other. The basic components import `surface/a2ui_surface_scope.dart` too, which imports the catalog. (M)
- [ ] `lib/src/engine/a2ui_engine.dart:7` `A2UIEngine`: The engine imports the renderer that creates it and reads five of its fields, so the two files depend on each other. Pass the engine the values it needs. (M)

### Avoid interleaving multiple concepts together

[Rule](../../STYLE_GUIDE.md#avoid-interleaving-multiple-concepts-together) · 4

- [ ] `lib/src/catalog/a2ui_node_view.dart:251` `a2uiFillsWidth`: A row decides how to size a child by a list of type names. A `TextField` an app replaced with a narrow builder still takes a share of the row, and an app component that fills its width isn't. (**breaking**, L)
- [ ] `lib/src/catalog/a2ui_node_view.dart:265` `a2uiFillsHeight`: A row checks that its child is a vertical `Divider` to give it the row's height, whatever builder draws it. (**breaking**, M)
- [ ] `lib/src/catalog/basic/a2ui_button.dart:52` `buildA2UIButton`: The button changes its own widget by checking that its child's type is `Icon`. (**breaking**, M)
- [ ] `lib/src/catalog/basic/a2ui_modal.dart:30` `buildA2UIModal`: The modal checks that its trigger's type is `Button`. If the app's own `Button` builder doesn't call `performAction`, nothing opens the sheet. (**breaking**, M)

### Avoid secret (or global) state

[Rule](../../STYLE_GUIDE.md#avoid-secret-or-global-state) · 2

- [ ] `lib/src/catalog/basic/a2ui_debug_log.dart:4` `_logged`: A global set remembers every printed message for the life of the process, so a second conversation or test never sees the message. (S)
- [ ] `lib/src/engine/a2ui_engine.dart:40` `A2UIEngine`: The format functions take the device's locale from the global binding, once. An app pinned to another language gets dates and numbers in the device's, and a language change never reaches them. (**breaking**, M)

### Avoid APIs that encourage bad practices

[Rule](../../STYLE_GUIDE.md#avoid-apis-that-encourage-bad-practices) · 1

- [ ] `lib/src/catalog/basic/a2ui_icon.dart:127` `a2uiSvgOf`: Builds an SVG document by pasting the agent's path into a string that is then parsed, with four hand-written escapes. Parse the path, or build the element with an XML encoder. (M)

### Only log actionable messages to the console

[Rule](../../STYLE_GUIDE.md#only-log-actionable-messages-to-the-console) · 3

- [ ] `example/analysis_options.yaml:21`: Turns off `avoid_print` for the example, though the guide says never to use `print` and the example doesn't. (S)
- [ ] `lib/src/engine/a2ui_engine.dart:312` `A2UIEngine._debugReportLeftOut`: A component the agent can't place is reported with `FlutterError.reportError` in debug builds instead of the `debugPrint` reporter. (**breaking**, S)
- [ ] `lib/src/engine/a2ui_engine.dart:316` `A2UIEngine._debugReport`: Problems with the agent's UI go to `FlutterError.reportError` in debug builds, so they reach the app's crash handler and fail its widget tests. The rule sends them through a debug reporter that uses `debugPrint`, and the docs of `A2UIRenderer` say they are printed. (**breaking**, S)

### Error messages should be useful

[Rule](../../STYLE_GUIDE.md#error-messages-should-be-useful) · 3

- [ ] `lib/src/catalog/basic/a2ui_image.dart:179` `A2UIImageView._image`: The report names the URL the app's `mediaUrl` returned, not the one the agent wrote, so the agent can't match it, and a signed or proxied URL ends up in a message meant for the agent. (**breaking**, S)
- [ ] `lib/src/core/a2ui_processor.dart:183` `A2UIProcessor._applyText`: The `FormatException` is dropped and `onUnreadable` carries nothing, so the reported error can't say which message was unreadable or why. (S)
- [ ] `lib/src/engine/a2ui_engine.dart:378` `_A2UIReply._unreadable`: One fixed text for every unreadable message: it names neither the message nor what is wrong with its JSON. (S)

### Workarounds

[Rule](../../STYLE_GUIDE.md#workarounds) · 1

- [ ] `analysis_options.yaml:8`: Ignores every deprecated member to silence the `material.dart` import, so real deprecations of any dependency are hidden too. The comment has no tracking issue. (M)

### Public libraries

[Rule](../../STYLE_GUIDE.md#public-libraries) · 1

- [ ] `analysis_options.yaml:3`: The root makes `implementation_imports` and `invalid_use_of_internal_member` errors. Here neither has a severity, so breaking either is less than an error. (S)

### Package and area boundaries

[Rule](../../STYLE_GUIDE.md#package-and-area-boundaries) · 1

- [ ] `lib/src/a2ui_renderer.dart:5`: `core`, `catalog`, `engine`, `surface` and `localization` have no `<area>.dart`. Areas reach into each other's files everywhere, starting here, and the boundary check has no rule between this package's areas. (L)

### Cross-repo work with `stream_core_flutter`

[Rule](../../STYLE_GUIDE.md#cross-repo-work-with-stream_core_flutter) · 1

- [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:197` `_Row.build`: The radio mark is hand-made from two Material icons, next to a `StreamCheckbox` in the other branch. The design system has `StreamRadioIndicator` for a row that owns the tap, so an app's radio theme isn't followed. (**breaking**, S)

### Avoid useless documentation

[Rule](../../STYLE_GUIDE.md#avoid-useless-documentation) · 4

- The doc says only 'See the constructor.', without naming what the field holds. (S)
  - [ ] `lib/src/a2ui_renderer.dart:108` `A2UIRenderer.instructions`
  - [ ] `lib/src/a2ui_renderer.dart:112` `A2UIRenderer.theme`
  - [ ] `lib/src/a2ui_renderer.dart:116` `A2UIRenderer.mediaUrl`
  - [ ] `lib/src/a2ui_renderer.dart:120` `A2UIRenderer.onError`

### Public docs describe the contract, not implementation

[Rule](../../STYLE_GUIDE.md#public-docs-describe-the-contract-not-implementation) · 2

- [ ] `lib/src/a2ui_error.dart:79` `A2UIErrorCode.executionError`: The doc says only a function reports it, but an action, a component builder and an app component that throw report it too. (S)
- [ ] `lib/src/catalog/a2ui_theme.dart:246` `A2UITheme`: Says unset values come from the app's `StreamTheme`, but `of` first lays the `A2UIThemeData` registered on the app's `ThemeData` under it, as the docs of `of` say. (S)

### No cross-framework justification in comments

[Rule](../../STYLE_GUIDE.md#no-cross-framework-justification-in-comments) · 4

- [ ] `lib/src/catalog/a2ui_catalog.dart:37` `A2UIComponentBuilder`: The doc explains the layout of a child 'as in a Flutter [Row]' instead of describing it alone. (S)
- [ ] `lib/src/catalog/a2ui_theme.dart:256` `A2UITheme`: The doc explains nesting as 'the way [IconTheme] does' instead of describing it alone. (S)
- [ ] `test/src/engine/a2ui_app_components_test.dart:136`: Comment explains the expected type by what iOS produces; lines 134-135 already say the behaviour. (S)
- [ ] `test/src/engine/a2ui_instructions_test.dart:146`: The group and its variables (iosComponents, line 173) point at other SDKs instead of describing the expected text. (S)

### Dartdoc-specific requirements

[Rule](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 7

- Names its own parameter in backticks instead of square brackets, so it isn't checked or linked. (S)
  - [ ] `lib/src/a2ui_renderer.dart:124` `A2UIRenderer.webUrl`
  - [ ] `lib/src/a2ui_renderer.dart:138` `A2UIRenderer.supports`
  - [ ] `lib/src/a2ui_renderer.dart:180` `A2UIRenderer.makeEngine`
  - [ ] `lib/src/catalog/a2ui_component_scope.dart:122` `A2UIComponentScope.write`
  - [ ] `lib/src/core/a2ui_surface.dart:151` `A2UISurface.buttonTextOf`
  - [ ] `lib/src/core/a2ui_test_interface.dart:447` `A2UIDebugDataModel`
  - [ ] `lib/src/engine/a2ui_action_label.dart:4` `a2uiWords`

### Use asserts liberally to detect contract violations

[Rule](../../STYLE_GUIDE.md#use-asserts-liberally-to-detect-contract-violations) · 1

- [ ] `analysis_options.yaml:93`: Turns on `prefer_asserts_with_message`, which the guide says is off in this repo. (S)

### Errors vs exceptions

[Rule](../../STYLE_GUIDE.md#errors-vs-exceptions) · 10

- [ ] `example/lib/main.dart:222` `_ExamplesPageState.build`: A failed load of the examples is never read from the snapshot, so the page spins forever and the error isn't shown or reported. (S)
- [ ] `lib/src/a2ui_renderer.dart:155` `A2UIRenderer.capabilities`: Components that can't be placed are left out of the agent's instructions and the reason is thrown away. A backend prompt built from `capabilities` without an engine never hears of it. (S)
- [ ] `lib/src/catalog/a2ui_catalog.dart:122` `A2UICatalog.replacing`: A type the catalog doesn't have is misuse, but in release builds the replacement is ignored without a word: only an assert checks it. It should throw an `ArgumentError`. (**breaking**, S)
- [ ] `lib/src/catalog/a2ui_catalog.dart:134` `A2UICatalog.removing`: A type the catalog doesn't have is misuse, but only an assert checks it, so a misspelled type stays in the catalog in release builds. It should throw an `ArgumentError`. (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_audio_player.dart:211` `_ignore`: Every error of `pause` and of the seek to the start is swallowed without a report, programming errors included. (S)
- [ ] `lib/src/catalog/basic/a2ui_slider.dart:65` `_A2UISliderState._writeShownValue`: A missing or unreadable value is replaced by the fallback `min`, which is then written to the data model without the person touching the slider. That changes the arguments of functions bound to it and what the next action sends to the agent. (**breaking**, M)
- [ ] `lib/src/catalog/basic/a2ui_video.dart:249` `_ignore`: Every error of `pause` is swallowed without a report, programming errors included. (S)
- [ ] `lib/src/core/a2ui_core_errors.dart:80` `_isCircular`: Decides the error code by matching the English text of the core's message, so a reworded message changes the code apps get. Branch on a code or type instead. (M)
- [ ] `lib/src/core/a2ui_processor.dart:512` `A2UIProcessor._handleOutbound`: The handler takes only the error, so the stack trace the engine carefully rethrows is lost, and a host that throws anything but `AIUIToolException` has its bug reported as the agent's expression error. (S)
- [ ] `lib/src/engine/a2ui_app_components.dart:50` `a2uiPlaceableComponents`: An app component whose `definition` throws is a bug in the app, but the stack trace is lost and the error becomes text in a message that is reported in debug builds only. Release builds drop the component silently. (**breaking**, S)

### Avoid `if` chains or `?:` with enum values

[Rule](../../STYLE_GUIDE.md#avoid-if-chains-or--with-enum-values) · 7

- A `?:` or `==` on an enum value instead of an exhaustive `switch`. (S)
  - [ ] `example/lib/main.dart:36` `_GalleryAppState._toggleMode`
  - [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:92` `buildA2UIDateTimeInput`
  - [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:276` `a2uiClampDateTime`
  - [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:314` `_bounds`
  - [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:344` `_pick`
  - [ ] `lib/src/catalog/basic/a2ui_flex.dart:466` `_RenderA2UIFlex.performLayout`
  - [ ] `lib/src/catalog/basic/a2ui_flex.dart:469` `_RenderA2UIFlex.performLayout`

### Prefer explicit types on public APIs, avoid `dynamic`

[Rule](../../STYLE_GUIDE.md#prefer-explicit-types-on-public-apis-avoid-dynamic) · 5

- [ ] `analysis_options.yaml:3`: The root sets `strict-casts`, `strict-inference` and `strict-raw-types`; this file sets none of them, so the package is analyzed without them. (M)
- [ ] `example/lib/main.dart:113` `Example._missingOf`: Raw `Map` and `List` (line 114) in type tests, so their items are `dynamic`. (S)
- The override copies `Map<String, dynamic>` from the core; `Map<String, Object?>` is a valid override. (S)
  - [ ] `lib/src/core/a2ui_catalogs.dart:436` `_NumericStringFunction.execute`
  - [ ] `lib/src/core/a2ui_test_interface.dart:201` `_DebugFunction.execute`
- [ ] `lib/src/core/a2ui_stream.dart:63` `A2UIStream._isObject`: A raw `Map` in a type test, so its keys are `dynamic`. (S)

### Import conventions inside the package

[Rule](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 1

- [ ] `analysis_options.yaml:26`: Turns on `always_use_package_imports`, which forbids the relative imports the guide asks for inside `lib/src/`. (M)

### Never add timeouts, and avoid other race conditions

[Rule](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 3

- [ ] `lib/src/core/a2ui_processor.dart:118` `A2UIProcessor.agentFunctionTimeout`: A tool the UI calls fails after 30 seconds, but only this internal class says so. Neither `A2UIRenderer`, the README nor `doc/` mentions the deadline. (S)
- _until polls the event queue up to 50 turns instead of awaiting an event such as the fake player reporting load or play. (M)
  - [ ] `test/src/catalog/basic/a2ui_audio_player_test.dart:665` `_until`
  - [ ] `test/src/engine/a2ui_engine_streaming_test.dart:181` `_until`

### Avoid magic numbers

[Rule](../../STYLE_GUIDE.md#avoid-magic-numbers) · 1

- [ ] `lib/src/catalog/basic/a2ui_text_field.dart:190` `_A2UITextFieldState._buildObscured`: The default cursor width is a bare `2` in the middle of the build method. (S)

### Override `toString` on debuggable objects

[Rule](../../STYLE_GUIDE.md#override-tostring-on-debuggable-objects) · 2

- [ ] `lib/src/core/a2ui_node.dart:248` `A2UINode._reportMalformedCheck`: A bare `runtimeType` goes into an error message for the agent, such as `_Map<String, Object?>`, or a minified name in web release builds. (S)
- [ ] `lib/src/core/a2ui_processor.dart:225` `A2UIProcessor._jsonKind`: A bare `runtimeType` goes into an error message, which reads as a minified name in web release builds. (S)

### Prefer early returns

[Rule](../../STYLE_GUIDE.md#prefer-early-returns) · 4

- [ ] `lib/src/catalog/basic/a2ui_flex.dart:147` `a2uiFlexOffsets`: `start` and `gap` are reassigned in each case of the switch and used after it. A switch expression that gives both avoids it. (S)
- [ ] `lib/src/catalog/basic/a2ui_flex.dart:388` `_RenderA2UIFlex._arrange`: `maxLengths` is assigned in four branches and used after them. Move the choice into a method that returns in each branch. (S)
- [ ] `lib/src/catalog/basic/a2ui_image.dart:138` `A2UIImageView.build`: `content` is assigned in three branches and used after them. Move the choice into a method that returns in each branch. (S)
- [ ] `lib/src/core/a2ui_processor.dart:299` `A2UIProcessor._expansionAfter`: `read` is assigned in three branches and used after them. Move the choice into a method that returns in each branch. (S)

### Make each test entirely self-contained

[Rule](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 3

- [ ] `test/src/a2ui_test_app.dart:21` `pumpSurface`: pumpSurface arranges a whole scenario and is shared by many test files; only stateless value builders may be shared. (L)
- [ ] `test/src/core/a2ui_test_surfaces.dart:75` `planSurface`: testProcessor and planSurface create processors and arrange scenarios in a file shared across core tests. (M)
- [ ] `test/src/engine/a2ui_reply_test_support.dart:296` `pumpReplies`: pumpReplies and showReplies arrange a scenario with a stateful harness and are shared by the engine tests. (L)

### Prefer more test files, avoid long test files

[Rule](../../STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files) · 8

- [ ] `test/src/catalog/basic/a2ui_audio_player_test.dart:1`: 669 lines. Split into audio_player_playback, audio_player_source, audio_player_lifecycle and audio_player_layout test files. (M)
- [ ] `test/src/catalog/basic/a2ui_date_time_input_test.dart:1`: 526 lines. Split into date_input, time_input (with limits) and date_time_input_appearance (theming, semantics) test files. (M)
- [ ] `test/src/catalog/basic/a2ui_text_field_test.dart:1`: 530 lines. Split into text_field_value, text_field_variants (obscured styling), text_field_builder and text_field_accessibility test files. (M)
- [ ] `test/src/catalog/basic/a2ui_video_test.dart:1`: 876 lines. Split into video_playback, video_source (URL, poster, media function), video_lifecycle (dispose, hidden, routes, URL change), video_failure and video_layout test files. (M)
- [ ] `test/src/core/a2ui_node_checks_test.dart:1`: 534 lines. Split into node_check_results (messages, severity), node_check_unreadable and node_check_agent_function test files. (M)
- [ ] `test/src/core/a2ui_surface_cap_test.dart:1`: 749 lines. Split into surface_cap_fan_out, surface_cap_template, surface_cap_depth and surface_cap_recovery (releases and rebuilds) test files. (M)
- [ ] `test/src/engine/a2ui_engine_agent_functions_test.dart:1`: 503 lines. Split into tool_gating (read-only and taps), tool_failure (errors, timeouts) and tool_call_lifecycle test files. (M)
- [ ] `test/src/engine/a2ui_engine_app_components_test.dart:1`: 712 lines. Split into app_component_values, app_component_errors, app_component_events and app_component_reply_status test files. (M)

### Fake only at the seam

[Rule](../../STYLE_GUIDE.md#fake-only-at-the-seam) · 2

- [ ] `test/src/engine/a2ui_reply_test_support.dart:132` `TestHost`: TestHost re-implements the SDK's AIUIHost (tool gating, send order, link filter, reply caching), so most engine tests run against a copy rather than the real host, which a2ui_engine_host_test shows is usable. (L)
- [ ] `test/src/surface/a2ui_entrance_test.dart:167` `_SurfaceRenderer`: Fakes the renderer and engine with _SurfaceRenderer and _SurfaceEngine instead of showing a reply through A2UIRenderer. (M)

### Test through the public API

[Rule](../../STYLE_GUIDE.md#test-through-the-public-api) · 72

- [ ] `test/src/a2ui_docs_test.dart:5`: Imports from lib/src/ (a2ui_error, a2ui_catalog). (S)
- Imports from lib/src/ (a2ui_error). (S)
  - [ ] `test/src/a2ui_error_test.dart:2`
  - [ ] `test/src/core/a2ui_node_write_test.dart:2`
- [ ] `test/src/a2ui_test_app.dart:5`: Imports from lib/src/ (a2ui_error, a2ui_catalog, a2ui_resolved_theme, a2ui_theme, a2ui_action_event, a2ui_adapter, a2ui_translations, a2ui_surface_scope, a2ui_surface_view). (M)
- Imports from lib/src/ (a2ui_catalog). (S)
  - [ ] `test/src/catalog/a2ui_catalog_test.dart:3`
  - [ ] `test/src/catalog/basic/a2ui_flex_layout_count_test.dart:3`
- Imports from lib/src/ (a2ui_adapter). (S)
  - [ ] `test/src/catalog/a2ui_component_scope_children_test.dart:3`
  - [ ] `test/src/catalog/basic/a2ui_tabs_test.dart:3`
  - [ ] `test/src/core/a2ui_catalogs_test.dart:4`
  - [ ] `test/src/core/a2ui_node_lifecycle_test.dart:3`
  - [ ] `test/src/core/a2ui_node_property_test.dart:2`
  - [ ] `test/src/core/a2ui_processor_lifecycle_test.dart:5`
  - [ ] `test/src/core/a2ui_processor_surfaces_test.dart:4`
  - [ ] `test/src/core/a2ui_surface_release_test.dart:2`
- [ ] `test/src/catalog/a2ui_component_scope_write_test.dart:3`: Imports from lib/src/ (a2ui_error, a2ui_catalog, a2ui_component_scope, a2ui_action_event, a2ui_adapter). (M)
- [ ] `test/src/catalog/a2ui_resolved_theme_test.dart:3`: Imports from lib/src/ (a2ui_resolved_theme). (S)
- [ ] `test/src/catalog/a2ui_theme_test.dart:3`: Imports from lib/src/ (a2ui_theme). (S)
- [ ] `test/src/catalog/basic/a2ui_audio_player_test.dart:7`: Imports from lib/src/ (a2ui_error, a2ui_resolved_theme, a2ui_theme, a2ui_media, a2ui_adapter, a2ui_translations, a2ui_surface_scope, a2ui_surface_view). (M)
- [ ] `test/src/catalog/basic/a2ui_button_test.dart:4`: Imports from lib/src/ (a2ui_theme, a2ui_action_event, a2ui_surface_view). (M)
- [ ] `test/src/catalog/basic/a2ui_card_test.dart:3`: Imports from lib/src/ (a2ui_fill). (S)
- [ ] `test/src/catalog/basic/a2ui_check_box_test.dart:4`: Imports from lib/src/ (a2ui_error, a2ui_theme, a2ui_adapter, a2ui_surface_view). (M)
- [ ] `test/src/catalog/basic/a2ui_choice_picker_test.dart:4`: Imports from lib/src/ (a2ui_error, a2ui_adapter, a2ui_surface_view). (M)
- Imports from lib/src/ (a2ui_flex). (S)
  - [ ] `test/src/catalog/basic/a2ui_column_test.dart:3`
  - [ ] `test/src/catalog/basic/a2ui_flex_fills_test.dart:3`
  - [ ] `test/src/catalog/basic/a2ui_flex_math_test.dart:5`
  - [ ] `test/src/catalog/basic/a2ui_row_test.dart:4`
  - [ ] `test/src/engine/a2ui_engine_app_components_test.dart:6`
- [ ] `test/src/catalog/basic/a2ui_date_time_input_test.dart:3`: Imports from lib/src/ (a2ui_error, a2ui_date_time_input, a2ui_input, a2ui_adapter, a2ui_surface_view). (M)
- [ ] `test/src/catalog/basic/a2ui_date_time_value_test.dart:5`: Imports from lib/src/ (a2ui_date_time_input). (S)
- [ ] `test/src/catalog/basic/a2ui_divider_test.dart:3`: Imports from lib/src/ (a2ui_fill, a2ui_adapter). (S)
- [ ] `test/src/catalog/basic/a2ui_flex_update_test.dart:3`: Imports from lib/src/ (a2ui_fill, a2ui_flex, a2ui_adapter). (M)
- [ ] `test/src/catalog/basic/a2ui_icon_test.dart:7`: Imports from lib/src/ (a2ui_icon). (S)
- [ ] `test/src/catalog/basic/a2ui_image_test.dart:3`: Imports from lib/src/ (a2ui_error, a2ui_image, a2ui_media, a2ui_surface_scope). (M)
- [ ] `test/src/catalog/basic/a2ui_layout_test_support.dart:2`: Imports from lib/src/ (a2ui_image). (S)
- [ ] `test/src/catalog/basic/a2ui_list_test.dart:3`: Imports from lib/src/ (a2ui_fill, a2ui_flex, a2ui_surface_view). (M)
- [ ] `test/src/catalog/basic/a2ui_media_test.dart:3`: Imports from lib/src/ (a2ui_catalog, a2ui_media, a2ui_surface_scope). (M)
- [ ] `test/src/catalog/basic/a2ui_modal_test.dart:3`: Imports from lib/src/ (a2ui_error, a2ui_catalog, a2ui_action_event, a2ui_adapter, a2ui_surface_view). (M)
- [ ] `test/src/catalog/basic/a2ui_slider_test.dart:3`: Imports from lib/src/ (a2ui_error, a2ui_slider). (S)
- [ ] `test/src/catalog/basic/a2ui_text_field_test.dart:3`: Imports from lib/src/ (a2ui_error, a2ui_theme, a2ui_action_event, a2ui_adapter, a2ui_surface_view). (M)
- [ ] `test/src/catalog/basic/a2ui_video_test.dart:7`: Imports from lib/src/ (a2ui_error, a2ui_media, a2ui_adapter, a2ui_translations, a2ui_surface_scope). (M)
- [ ] `test/src/core/a2ui_action_event_test.dart:2`: Imports from lib/src/ (a2ui_action_event). (S)
- Imports from lib/src/ (a2ui_error, a2ui_adapter). (S)
  - [ ] `test/src/core/a2ui_catalogs_numeric_test.dart:2`
  - [ ] `test/src/core/a2ui_catalogs_style_test.dart:4`
  - [ ] `test/src/core/a2ui_open_url_test.dart:2`
  - [ ] `test/src/core/a2ui_surface_cap_test.dart:4`
  - [ ] `test/src/core/a2ui_surface_data_test.dart:4`
- [ ] `test/src/core/a2ui_core_errors_test.dart:3`: Imports from lib/src/ (a2ui_error, a2ui_adapter) and uses debug-only members (A2UIDebugCatalog, A2UIDebugFunction, A2UIDebugScope, debugEvaluateFunction). (S)
- [ ] `test/src/core/a2ui_node_act_test.dart:5`: Imports from lib/src/ (a2ui_error, a2ui_action_event, a2ui_adapter) and uses debug-only members (debugAct, debugReplaceCore). (M)
- [ ] `test/src/core/a2ui_node_checks_test.dart:4`: Imports from lib/src/ (a2ui_error, a2ui_adapter) and uses debug-only members (A2UIDebugCatalog, A2UIDebugFunction, debugCatalogs, debugProcessor). (S)
- [ ] `test/src/core/a2ui_node_obscured_test.dart:4`: Imports from lib/src/ (a2ui_error, a2ui_action_event, a2ui_adapter) and uses debug-only members (debugProcessor). (M)
- [ ] `test/src/core/a2ui_processor_apply_test.dart:5`: Imports from lib/src/ (a2ui_error, a2ui_adapter) and uses debug-only members (debugReplaceCore). (S)
- [ ] `test/src/core/a2ui_processor_errors_test.dart:5`: Imports from lib/src/ (a2ui_error, a2ui_adapter) and uses debug-only members (A2UIDebugChecks, debugProcessor). (S)
- Imports from lib/src/ (a2ui_stream). (S)
  - [ ] `test/src/core/a2ui_stream_added_test.dart:2`
  - [ ] `test/src/core/a2ui_stream_fixture_test.dart:5`
  - [ ] `test/src/core/a2ui_stream_test.dart:2`
- [ ] `test/src/core/a2ui_test_surfaces.dart:5`: Imports from lib/src/ (a2ui_error, a2ui_action_event, a2ui_adapter). (M)
- [ ] `test/src/core/a2ui_versions_check_test.dart:2`: Imports from lib/src/ (a2ui_error, a2ui_versions). (S)
- [ ] `test/src/core/a2ui_versions_supports_test.dart:2`: Imports from lib/src/ (a2ui_versions). (S)
- [ ] `test/src/engine/a2ui_action_label_test.dart:5`: Imports from lib/src/ (a2ui_action_label). (S)
- [ ] `test/src/engine/a2ui_app_components_test.dart:6`: Imports from lib/src/ (a2ui_app_components). (S)
- [ ] `test/src/engine/a2ui_engine_options_test.dart:5`: Imports from lib/src/ (a2ui_media). (S)
- [ ] `test/src/engine/a2ui_engine_streaming_test.dart:5`: Imports from lib/src/ (a2ui_surface_view). (S)
- [ ] `test/src/engine/a2ui_instructions_test.dart:6`: Imports from lib/src/ (a2ui_instructions). (S)
- Imports from lib/src/ (a2ui_error, a2ui_catalog, a2ui_adapter). (M)
  - [ ] `test/src/examples/a2ui_component_examples_test.dart:5`
  - [ ] `test/src/examples/a2ui_examples_test.dart:5`
- [ ] `test/src/ohrid_form_test.dart:5`: Imports from lib/src/ (a2ui_action_event, a2ui_adapter, a2ui_stream). (M)
- [ ] `test/src/ohrid_test.dart:4`: Imports from lib/src/ (a2ui_error, a2ui_adapter, a2ui_stream). (M)
- Imports from lib/src/ (a2ui_adapter, a2ui_surface_view). (S)
  - [ ] `test/src/surface/a2ui_entrance_test.dart:3`
  - [ ] `test/src/surface/a2ui_surface_view_test.dart:3`
- Imports from lib/src/ (a2ui_surface_scope). (S)
  - [ ] `test/src/surface/a2ui_media_source_test.dart:2`
  - [ ] `test/src/surface/a2ui_media_url_test.dart:2`
- [ ] `test/src/surface/a2ui_stream_theme_test.dart:3`: Imports from lib/src/ (a2ui_resolved_theme, a2ui_theme, a2ui_stream_theme). (M)

### Avoid abbreviations

[Rule](../../STYLE_GUIDE.md#avoid-abbreviations) · 1

- [ ] `test/src/catalog/a2ui_theme_test.dart:113`: One-letter constant names _a and _b for two colors. (S)

### Naming rules for callbacks and typedefs

[Rule](../../STYLE_GUIDE.md#naming-rules-for-callbacks-and-typedefs) · 5

- [ ] `lib/src/a2ui_renderer.dart:15` `A2UIErrorHandler`: A callback typedef named `…Handler`; the rule asks for `…Callback`, which the package's internal `A2UIErrorCallback` already uses for the same thing. (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_image.dart:130` `A2UIImageView.onProblem`: The callback has an inline function type instead of a documented typedef. (S)
- [ ] `lib/src/catalog/basic/a2ui_video.dart:213` `_A2UIVideoControls.onFailed`: A callback named in the past tense, with an inline function type; `onFail` or `onError` with a typedef fits the rule. (S)
- [ ] `lib/src/core/a2ui_processor.dart:13` `A2UIOpenLink`: A callback typedef named after a verb, without the `Callback` suffix. (S)
- [ ] `lib/src/engine/a2ui_app_components.dart:42` `a2uiPlaceableComponents`: A callback named in the past tense, with an inline function type instead of a typedef. (S)

### Avoid double negatives in APIs

[Rule](../../STYLE_GUIDE.md#avoid-double-negatives-in-apis) · 12

- Returns a `bool` but isn't named as a check with `is`, `has`, `can` or `should`. (S)
  - [ ] `lib/src/catalog/a2ui_node_view.dart:181` `_NodeScope._shows`
  - [ ] `lib/src/catalog/a2ui_node_view.dart:251` `a2uiFillsWidth`
  - [ ] `lib/src/catalog/a2ui_node_view.dart:265` `a2uiFillsHeight`
  - [ ] `lib/src/catalog/basic/a2ui_flex.dart:339` `_RenderA2UIFlex._fillsWithoutWeight`
  - [ ] `lib/src/catalog/basic/a2ui_flex.dart:420` `_RenderA2UIFlex._fits`
  - [ ] `lib/src/catalog/basic/a2ui_input.dart:118` `a2uiBlocks`
  - [ ] `lib/src/core/a2ui_processor.dart:229` `A2UIProcessor._namesAMessage`
  - [ ] `lib/src/core/a2ui_stream.dart:79` `A2UIStream.endsInMessage`
  - [ ] `lib/src/core/a2ui_surface.dart:60` `A2UISurface.sendDataModel`
  - [ ] `lib/src/core/a2ui_surface.dart:175` `A2UISurface._readsSecret`
  - [ ] `lib/src/core/a2ui_versions.dart:114` `A2UIVersions._readsMessageVersion`
  - [ ] `lib/src/engine/a2ui_engine.dart:218` `A2UIEngine._shows`

### Minimize inline comments

[Rule](../../STYLE_GUIDE.md#minimize-inline-comments) · 8

- [ ] `example/lib/main.dart:231` `_ExamplesPageState.build`: The comment repeats the list built right after it. (S)
- The comment repeats the name of the constant without saying why it has this value. (S)
  - [ ] `lib/src/catalog/basic/a2ui_audio_player.dart:55` `_A2UIAudioPlayerState._buttonSize`
  - [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:108` `_labelSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_divider.dart:28` `_thickness`
  - [ ] `lib/src/catalog/basic/a2ui_media.dart:226` `A2UIMediaProgress._height`
  - [ ] `lib/src/catalog/basic/a2ui_text_field.dart:199` `_labelSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_video.dart:251` `_buttonSize`
- [ ] `test/src/engine/a2ui_engine_actions_test.dart:347`: The comment describes _signIn (line 389) but sits above the _pins constant. (S)

### Order other class members in a way that makes sense

[Rule](../../STYLE_GUIDE.md#order-other-class-members-in-a-way-that-makes-sense) · 10

- `dispose` comes before `build`; the lifecycle order is `initState`, `build`, `dispose`. (S)
  - [ ] `example/lib/main.dart:340` `_ExamplePageState`
  - [ ] `lib/src/catalog/a2ui_node_view.dart:398` `_A2UIAccessibilityState`
  - [ ] `lib/src/catalog/basic/a2ui_audio_player.dart:85` `_A2UIAudioPlayerState`
  - [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:47` `_A2UIChoicePickerState`
  - [ ] `lib/src/catalog/basic/a2ui_modal.dart:89` `_A2UIModalState`
  - [ ] `lib/src/catalog/basic/a2ui_text_field.dart:59` `_A2UITextFieldState`
  - [ ] `lib/src/catalog/basic/a2ui_video.dart:81` `_A2UIVideoState`
- [ ] `lib/src/a2ui_renderer.dart:129` `A2UIRenderer`: The static constants (lines 92 to 99) come before the final fields, and the static method `webUrl` after them, the reverse of the listed order. (S)
- [ ] `lib/src/core/a2ui_catalogs.dart:348` `A2UICatalogs`: The constant `_numericFunctions` is declared between methods, away from the other constants. (S)
- [ ] `lib/src/core/a2ui_surface.dart:192` `A2UISurface`: The field `_secretPaths` is declared between methods, away from the other fields. (S)

### Use braces for long function bodies

[Rule](../../STYLE_GUIDE.md#use-braces-for-long-function-bodies) · 5

- [ ] `example/lib/main.dart:437` `PlaceCardComponent`: `=>` bodies that wrap over several lines: lines 437 and 454. (S)
- [ ] `lib/src/catalog/a2ui_resolved_theme.dart:193` `A2UIResolvedTheme.hashCode`: `=>` bodies that wrap over several lines: line 193. (S)
- [ ] `lib/src/catalog/a2ui_theme.dart:187`: `=>` bodies that wrap over several lines: lines 187, 190, 193, 224 and 264. (S)
- [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:276` `a2uiClampDateTime`: `=>` bodies that wrap over several lines: line 276. (S)
- [ ] `lib/src/engine/a2ui_instructions.dart:62` `A2UIInstructions._writing`: `=>` bodies that wrap over several lines: line 62, a getter of ten lines. (S)

### Component structure

[Rule](../../STYLE_GUIDE.md#component-structure) · 11

- [ ] `lib/src/catalog/basic/a2ui_audio_player.dart:52` `_A2UIAudioPlayerState`: The box has a fixed height whatever the text scale, so large text runs under the play button, as the comment on line 186 accepts. (**breaking**, M)
- [ ] `lib/src/catalog/basic/a2ui_text.dart:89` `_A2UIText._styleSheet`: A quote's rule and indent stay on the left in right-to-left text. The comment says the style sheet takes no start and end, but its decoration takes any `Decoration`, so `BorderDirectional` works, and the padding can be resolved from `Directionality`. (**breaking**, S)
- [ ] `test/src/catalog/basic/a2ui_card_test.dart:1`: The card aligns its child to the start but has no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_check_box_test.dart:1`: The check box lays its box and label in a row but has no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_choice_picker_test.dart:1`: Option rows and chips have no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_date_time_input_test.dart:1`: The field row (value and icon) has no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_list_test.dart:1`: The horizontal list has no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_media_test.dart:1`: The progress line fills from the start but has no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_slider_test.dart:1`: The label and value row and the track have no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_tabs_test.dart:1`: The row of tab titles has no test under TextDirection.rtl. (S)
- [ ] `test/src/catalog/basic/a2ui_text_test.dart:1`: No test under TextDirection.rtl; the quote tests (lines 128-138) assert a left rule and left indent only. (S)

### Theme system

[Rule](../../STYLE_GUIDE.md#theme-system) · 27

- [ ] `lib/src/catalog/a2ui_theme.dart:134` `A2UIThemeData.merge`: `merge` is written by hand with all 16 fields, so a new field can be forgotten. `@themeGen` generates one. (M)
- The spacing is a literal instead of the `context.streamSpacing` token, so an app's spacing theme doesn't reach it (6, which no token has). (**breaking**, S)
  - [ ] `lib/src/catalog/basic/a2ui_audio_player.dart:59` `_A2UIAudioPlayerState._captionInset`
  - [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:161` `_spacing`
- The spacing is a literal instead of the `context.streamSpacing` token, so an app's spacing theme doesn't reach it (12, `sm`). (**breaking**, S)
  - [ ] `lib/src/catalog/basic/a2ui_card.dart:36` `_padding`
  - [ ] `lib/src/surface/a2ui_reply_view.dart:46` `A2UIReplyView._spacing`
- The spacing is a literal instead of the `context.streamSpacing` token, so an app's spacing theme doesn't reach it (8, `xs`). (**breaking**, S)
  - [ ] `lib/src/catalog/basic/a2ui_check_box.dart:71` `_labelSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:164` `_chipSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:183` `_Row._spacing`
  - [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:115` `_iconSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_flex.dart:56` `a2uiSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_slider.dart:172` `_headerSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_text.dart:39` `_A2UIText._codeBlockPadding`
  - [ ] `lib/src/catalog/basic/a2ui_text.dart:45` `_A2UIText._quoteIndent`
- The spacing is a literal instead of the `context.streamSpacing` token, so an app's spacing theme doesn't reach it (12 and 8, `sm` and `xs`). (**breaking**, S)
  - [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:242` `_Chip._padding`
  - [ ] `lib/src/catalog/basic/a2ui_tabs.dart:95` `_TabHeader._padding`
- [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart:245` `_Chip._pickedOpacity`: A picked chip's background is the accent at a literal 0.18 opacity instead of a token such as `accentPrimarySubtle` or `backgroundSelected`, and the theme can't change it. (**breaking**, S)
- The spacing is a literal instead of the `context.streamSpacing` token, so an app's spacing theme doesn't reach it (4, `xxs`). (**breaking**, S)
  - [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:109` `_labelSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_input.dart:100` `_messageSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_tabs.dart:49` `_A2UITabsState._headerSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_text.dart:48` `_A2UIText._blockSpacing`
  - [ ] `lib/src/catalog/basic/a2ui_text_field.dart:200` `_labelSpacing`
- [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:423` `_selectedOpacity`: The selected part of a picker is the accent at a literal 0.15 opacity instead of a token such as `accentPrimarySubtle` or `backgroundSelected`. (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_input.dart:75` `A2UIValidationMessages._spacing`: The spacing is a literal instead of the `context.streamSpacing` token, so an app's spacing theme doesn't reach it (2, `xxxs`). (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_modal.dart:185` `_A2UIModalSheet._padding`: The spacing is a literal instead of the `context.streamSpacing` token, so an app's spacing theme doesn't reach it (16, `md`). (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_tabs.dart:98` `_TabHeader._highlightOpacity`: The selected tab's highlight is the accent at a literal 0.15 opacity instead of a token such as `accentPrimarySubtle` or `backgroundSelected`, and the theme can't change it. (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_text.dart:83` `_A2UIText._styleSheet`: The table header's weight is a literal instead of the `semibold` weight of the design system's typography. (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_video.dart:255` `_overPicture`: White is hard-coded for the play button over a picture, though the `backgroundOnAccent` token exists for media controls over video. (**breaking**, S)

### Icons

[Rule](../../STYLE_GUIDE.md#icons) · 9

- [ ] `example/lib/main.dart:174` `_Toggles.actionsOf`: The app bar uses Material icons for language, theme (line 179) and replay (line 379), though `translate`, `darkMode` and `refresh` exist in the Stream icons. (S)
- [ ] `lib/src/catalog/basic/a2ui_audio_player.dart:195` `_A2UIAudioPlayerState._buildControl`: A Material icon is drawn where the rule asks for `context.streamIcons` (`audio`). (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:92` `buildA2UIDateTimeInput`: A Material icon is drawn where the rule asks for `context.streamIcons` (`clock` and `calendar`). (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_icon.dart:25` `_fallback`: A Material icon is drawn where the rule asks for `context.streamIcons` (`questionCircleFill`). (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_icon.dart:31` `a2uiIcons`: All 59 names of the catalog map to Material icons. The Stream icons cover part of them, such as `search`, `send`, `settings`, `camera` and `location`; the missing ones belong in `stream_core_flutter`. (**breaking**, L)
- A Material icon is drawn where the rule asks for `context.streamIcons` (`image`). (**breaking**, S)
  - [ ] `lib/src/catalog/basic/a2ui_image.dart:145` `A2UIImageView.build`
  - [ ] `lib/src/catalog/basic/a2ui_image.dart:180` `A2UIImageView._image`
- [ ] `lib/src/catalog/basic/a2ui_media.dart:196` `A2UIPlayButton.build`: A Material icon is drawn where the rule asks for `context.streamIcons` (`playFill` and `pauseFill`), scaled by a factor taken from the Material glyph. (**breaking**, M)
- [ ] `lib/src/catalog/basic/a2ui_video.dart:189` `_A2UIVideoState._buildCover`: A Material icon is drawn where the rule asks for `context.streamIcons` (`video`). (**breaking**, S)

### Translations

[Rule](../../STYLE_GUIDE.md#translations) · 4

- [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart:247` `_display`: The date and the time are joined by a literal in a fixed order, so a language can't order or separate them its own way. (**breaking**, S)
- [ ] `lib/src/catalog/basic/a2ui_icon.dart:21` `buildA2UIIcon`: Screen readers read the catalog's identifier, such as 'accountCircle' or 'moreVert', as the icon's label in every language. (**breaking**, M)
- [ ] `lib/src/core/a2ui_checks.dart:59` `_uncheckableMessage`: 'This value could not be checked.' is an English literal drawn below an input whose check can't be evaluated. It isn't in `A2UITranslations`. (**breaking**, M)
- [ ] `lib/src/core/a2ui_checks.dart:99` `_failureOf`: When the agent writes no message, the person sees the English text `a2ui_core` hard-codes for its validation functions, such as 'This field is required.', in every language. (**breaking**, M)

### Name tests based on the behavior being tested

[Rule](../../TESTING.md#name-tests-based-on-the-behavior-being-tested) · 2

- [ ] `test/src/engine/a2ui_action_label_test.dart:8`: Names another platform and the fixture instead of the behaviour (an event name reads as separate words). (S)
- [ ] `test/src/surface/a2ui_surface_view_test.dart:204`: Has the same name as the test at line 148, so a failure can't be told apart; this one is about winning over the app's custom StreamTheme. (S)

### One behavior per test

[Rule](../../TESTING.md#one-behavior-per-test) · 16

- [ ] `test/src/catalog/basic/a2ui_check_box_test.dart:105`: Checks both that the box is drawn fainter and that the problem is reported. (S)
- [ ] `test/src/catalog/basic/a2ui_choice_picker_test.dart:58`: Checks both that nothing is picked and that the problem is reported. (S)
- [ ] `test/src/catalog/basic/a2ui_date_time_input_test.dart:214`: Checks both that the bad minimum is reported and that it limits nothing. (S)
- [ ] `test/src/catalog/basic/a2ui_date_time_input_test.dart:405`: Checks both that no picker opens and that the problem is reported. (S)
- [ ] `test/src/catalog/basic/a2ui_modal_test.dart:61`: Checks both that the event is sent and that the missing Navigator is reported. (S)
- [ ] `test/src/catalog/basic/a2ui_slider_test.dart:128`: Checks both that the minimum is written and that the problem is reported. (S)
- [ ] `test/src/catalog/basic/a2ui_slider_test.dart:144`: Checks both that the slider cannot be moved and that the problem is reported. (S)
- [ ] `test/src/catalog/basic/a2ui_text_field_test.dart:84`: Checks read-only state, shown text and the report in one test. (S)
- [ ] `test/src/core/a2ui_node_act_test.dart:70`: Checks completion, the A2UIError and its message, and the FlutterError report with its stack in one test. (S)
- [ ] `test/src/core/a2ui_processor_apply_test.dart:11`: Checks both that the core fault is reported and that the next message still applies. (S)
- [ ] `test/src/engine/a2ui_engine_agent_functions_test.dart:35`: Checks that the tool does not run and that it is reported; the report already has its own test right below. (S)
- [ ] `test/src/engine/a2ui_engine_agent_functions_test.dart:254`: Checks the debug report, that the answer is dropped and the error count in one test. (S)
- [ ] `test/src/engine/a2ui_engine_app_components_test.dart:145`: Checks both that the component shows nothing and that nothing is reported. (S)
- [ ] `test/src/engine/a2ui_instructions_test.dart:53`: Checks one-line JSON, catalog id, dropped guidelines, key order, components and functions in one test. (S)
- [ ] `test/src/engine/a2ui_instructions_test.dart:226`: Covers a tool without a schema and a tool with one, two behaviours. (S)
- [ ] `test/src/examples/a2ui_component_examples_test.dart:21`: Checks the example file has name and description, uses its own component, builds roots and reports only expected errors. (S)

### Only include relevant details in a test

[Rule](../../TESTING.md#only-include-relevant-details-in-a-test) · 15

- Processor or host construction and a hand-built widget tree are inline and dwarf the behaviour; move them into a helper named for its purpose. (S)
  - [ ] `test/src/catalog/basic/a2ui_audio_player_test.dart:431`
  - [ ] `test/src/catalog/basic/a2ui_check_box_test.dart:165`
  - [ ] `test/src/catalog/basic/a2ui_choice_picker_test.dart:121`
  - [ ] `test/src/catalog/basic/a2ui_modal_test.dart:28`
  - [ ] `test/src/catalog/basic/a2ui_modal_test.dart:61`
  - [ ] `test/src/catalog/basic/a2ui_text_field_test.dart:41`
  - [ ] `test/src/catalog/basic/a2ui_video_test.dart:384`
  - [ ] `test/src/catalog/basic/a2ui_video_test.dart:402`
  - [ ] `test/src/catalog/basic/a2ui_video_test.dart:551`
  - [ ] `test/src/engine/a2ui_engine_agent_functions_test.dart:104`
  - [ ] `test/src/engine/a2ui_engine_agent_functions_test.dart:201`
  - [ ] `test/src/engine/a2ui_engine_errors_test.dart:120`
  - [ ] `test/src/engine/a2ui_engine_errors_test.dart:148`
  - [ ] `test/src/engine/a2ui_engine_lifecycle_test.dart:41`
  - [ ] `test/src/engine/a2ui_engine_lifecycle_test.dart:72`

### `group` is for shared preconditions, not for organizing a file

[Rule](../../TESTING.md#group-is-for-shared-preconditions-not-for-organizing-a-file) · 2

- [ ] `test/src/engine/a2ui_instructions_test.dart:11`: Group is named after a method, 'A2UIRenderer.capabilities'; the file itself should carry that. (S)
- [ ] `test/src/engine/a2ui_instructions_test.dart:179`: Group is named after a class, 'A2UIInstructions'; move these tests to their own file. (M)

## Found by script

### Imports the package's own files with `package:`. Use a relative import; another area is reached through its `<area>.dart`.

[Import conventions inside the package](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 136 · breaking: no

- [ ] `lib/src/a2ui_error.dart`: 1
- [ ] `lib/src/a2ui_renderer.dart`: 9
- [ ] `lib/src/catalog/a2ui_catalog.dart`: 18
- [ ] `lib/src/catalog/a2ui_component_scope.dart`: 5
- [ ] `lib/src/catalog/a2ui_resolved_theme.dart`: 2
- [ ] `lib/src/catalog/basic/a2ui_audio_player.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_button.dart`: 5
- [ ] `lib/src/catalog/basic/a2ui_card.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_check_box.dart`: 4
- [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart`: 6
- [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart`: 4
- [ ] `lib/src/catalog/basic/a2ui_divider.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_flex.dart`: 1
- [ ] `lib/src/catalog/basic/a2ui_icon.dart`: 2
- [ ] `lib/src/catalog/basic/a2ui_image.dart`: 5
- [ ] `lib/src/catalog/basic/a2ui_input.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_list.dart`: 2
- [ ] `lib/src/catalog/basic/a2ui_media.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_modal.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_slider.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_tabs.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_text.dart`: 3
- [ ] `lib/src/catalog/basic/a2ui_text_field.dart`: 4
- [ ] `lib/src/catalog/basic/a2ui_video.dart`: 6
- [ ] `lib/src/core/a2ui_action_event.dart`: 1
- [ ] `lib/src/core/a2ui_adapter.dart`: 4
- [ ] `lib/src/core/a2ui_stream.dart`: 1
- [ ] `lib/src/core/a2ui_versions.dart`: 1
- [ ] `lib/src/engine/a2ui_app_components.dart`: 1
- [ ] `lib/src/engine/a2ui_engine.dart`: 10
- [ ] `lib/src/surface/a2ui_reply_view.dart`: 5
- [ ] `lib/src/surface/a2ui_stream_theme.dart`: 2
- [ ] `lib/src/surface/a2ui_surface_scope.dart`: 3
- [ ] `lib/src/surface/a2ui_surface_view.dart`: 7

### Private members documented with `///`. Use `//`.

[Private members use `//`, not `///`](../../STYLE_GUIDE.md#private-members-use--not-) · 2 · breaking: no

- [ ] `test/src/core/a2ui_node_lifecycle_test.dart`: `_throwsDisposed` (83)
- [ ] `test/src/core/a2ui_processor_lifecycle_test.dart`: `_throwsDisposed` (119)

### The first paragraph has more than one sentence. Move everything after the first sentence into its own paragraph.

[Dartdoc-specific requirements](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 18 · breaking: no

- [ ] `lib/src/a2ui_error.dart`: `A2UIError.path` (28)
- [ ] `lib/src/catalog/a2ui_theme.dart`: `A2UIThemeData.accent` (62), `A2UIThemeData.onAccent` (67), `A2UIThemeData.text` (71), `A2UIThemeData.secondaryText` (74), `A2UIThemeData.surface` (78), `A2UIThemeData.subtleSurface` (81), `A2UIThemeData.border` (85), `A2UIThemeData.error` (88), `A2UIThemeData.warning` (91), `A2UIThemeData.body` (94), `A2UIThemeData.caption` (97), `A2UIThemeData.label` (102), `A2UIThemeData.headings` (106), `A2UIThemeData.cornerRadius` (114), `A2UIThemeData.buttonCornerRadius` (119), `A2UIThemeData.controlCornerRadius` (124), `A2UIThemeData.merge` (131)

### The doc says "you", "your" or "we".

[Use the passive voice; recommend, do not require](../../STYLE_GUIDE.md#use-the-passive-voice-recommend-do-not-require) · 3 · breaking: no

- [ ] `lib/src/localization/a2ui_translations.dart`: 31, 32, 34

### British spelling in a comment or a Dart name. Values on the wire keep the backend's spelling and are not listed.

[Spelling](../../STYLE_GUIDE.md#spelling) · 3 · breaking: names: yes

- [ ] `lib/src/core/a2ui_core_errors.dart`: 32, 36
- [ ] `test/src/surface/a2ui_interactive_accessibility_test.dart`: 7

### Uses `++` or `--`.

[Prefer `+=` over `++`](../../STYLE_GUIDE.md#prefer--over-) · 3 · breaking: no

- [ ] `lib/src/catalog/a2ui_theme.dart`: 198
- [ ] `test/src/localization/a2ui_translations_test.dart`: 151, 164

### Marked `@visibleForTesting`. Test through the public API, or prefix the name with `debug`.

[Avoid `@visibleForTesting`](../../STYLE_GUIDE.md#avoid-visiblefortesting) · 21 · breaking: no

- [ ] `lib/src/core/a2ui_test_interface.dart`: `A2UIDebugFunctionBody` (31), `A2UIDebugFunction` (39), `A2UIDebugScope` (61), `A2UIDebugCatalog` (78), `A2UIDebugChecks` (215), `A2UIDebugOutboundCallback` (244), `A2UIDebugCoreFactory` (252), `debugCatalogs` (263), `debugProcessor` (275), `debugReplaceCore` (306), `A2UIDebugComponent` (317), `debugParseExpression` (327), `debugResolvePath` (341), `debugEvaluateFunction` (361), `A2UIDebugDataModel` (445), `debugRendererDataModel` (499), `debugComponents` (511), `debugMetadata` (530), `debugAct` (545), `debugBind` (598), `debugBindAction` (631)

### A library-level constant without the `k` prefix. Prefer a constant on the class it belongs to.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 4 · breaking: exported ones: yes

- [ ] `lib/src/catalog/a2ui_component_scope.dart`: `a2uiReadOnlyOpacity` (235)
- [ ] `lib/src/catalog/basic/a2ui_flex.dart`: `a2uiSpacing` (56)
- [ ] `lib/src/catalog/basic/a2ui_icon.dart`: `a2uiIcons` (31)
- [ ] `lib/src/catalog/basic/a2ui_image.dart`: `a2uiMaxDecodeWidth` (191)

### A private library-level constant without the `_k` prefix, where the same package uses `_k` elsewhere.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 27 · breaking: no

- [ ] `lib/src/catalog/a2ui_node_view.dart`: `_maxExactWhole` (309)
- [ ] `lib/src/catalog/basic/a2ui_card.dart`: `_padding` (36)
- [ ] `lib/src/catalog/basic/a2ui_check_box.dart`: `_labelSpacing` (71)
- [ ] `lib/src/catalog/basic/a2ui_choice_picker.dart`: `_spacing` (161), `_chipSpacing` (164)
- [ ] `lib/src/catalog/basic/a2ui_date_time_input.dart`: `_labelSpacing` (109), `_iconSize` (112), `_iconSpacing` (115), `_maxOffset` (369), `_selectedOpacity` (423)
- [ ] `lib/src/catalog/basic/a2ui_divider.dart`: `_thickness` (29)
- [ ] `lib/src/catalog/basic/a2ui_icon.dart`: `_fallback` (25), `_viewBox` (118)
- [ ] `lib/src/catalog/basic/a2ui_input.dart`: `_messageSpacing` (100)
- [ ] `lib/src/catalog/basic/a2ui_slider.dart`: `_maxMagnitude` (169), `_headerSpacing` (172), `_thumbRadius` (175), `_overlayOpacity` (179)
- [ ] `lib/src/catalog/basic/a2ui_text_field.dart`: `_labelSpacing` (200), `_longTextMinLines` (203)
- [ ] `lib/src/catalog/basic/a2ui_video.dart`: `_buttonSize` (252), `_overPicture` (255)
- [ ] `lib/src/core/a2ui_checks.dart`: `_uncheckableMessage` (59)
- [ ] `lib/src/core/a2ui_core_errors.dart`: `_pathErrorCodes` (4), `_messageKeys` (103)
- [ ] `lib/src/core/a2ui_expansion.dart`: `_maxExpandedComponents` (8), `_maxDepth` (13)

### The callback or builder takes several values, so the next one is a breaking change. Pass one details or props object.

[Pass callbacks and builders a single details object](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 1 · breaking: yes

- [ ] `lib/src/a2ui_renderer.dart`: `A2UIErrorHandler` (13)

### An optional positional parameter in the public API.

[Use named parameters for anything optional](../../style_guides/API_DESIGN.md#use-named-parameters-for-anything-optional) · 2 · breaking: yes

- [ ] `lib/src/catalog/a2ui_component_scope.dart`: `A2UIComponentScope.child` (99), `A2UIComponentScope.children` (104)

### A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.

[Don't add abstract members to types consumers implement](../../style_guides/API_DESIGN.md#dont-add-abstract-members-to-types-consumers-implement) · 4 · breaking: yes

- [ ] `lib/src/catalog/a2ui_theme.dart`: `A2UIThemeData` (38)
- [ ] `lib/src/localization/a2ui_translations.dart`: `A2UITranslations` (39), `DefaultA2UITranslations` (75), `A2UITranslationsDelegate` (155)

### No golden test

[Golden tests](../../STYLE_GUIDE.md#golden-tests) · 18

No golden test. The golden setup itself (`alchemist`, the test config, the `update_goldens` workflow) comes first. Listed by component.

- [ ] `AudioPlayer`
- [ ] `Button`
- [ ] `Card`
- [ ] `CheckBox`
- [ ] `ChoicePicker`
- [ ] `Column`
- [ ] `DateTimeInput`
- [ ] `Divider`
- [ ] `Icon`
- [ ] `Image`
- [ ] `List`
- [ ] `Modal`
- [ ] `Row`
- [ ] `Slider`
- [ ] `Tabs`
- [ ] `Text`
- [ ] `TextField`
- [ ] `Video`
