# examples

Part of the [conformance report](README.md): how to read it is explained there.

140 findings from reading the code, and 0 places found by script.

## From reading the code

### Getters should be cheap

[Rule](../../STYLE_GUIDE.md#getters-should-be-cheap) · 1

- [ ] `flutter_assistant/lib/agent_chat.dart:106` `AgentChat.ui`: Reading it creates an AIUIHost with two renderers that dispose then has to free. (S)

### Avoid secret (or global) state

[Rule](../../STYLE_GUIDE.md#avoid-secret-or-global-state) · 6

- [ ] `flutter_assistant/lib/assistant.dart:57` `Assistant.agents`: The StreamAgents client is a global static that widgets and AgentChat reach for, where the guide has the app create it and pass it down. Assistant.sessions and Assistant.tools follow it. (M)
- [ ] `flutter_assistant/lib/brand_theme.dart:56` `BrandProfile.active`: The chosen brand is a mutable global ValueNotifier, with a static _keeping flag beside it. Tests have to reset it, and the save listener added by load stays for every later test. (M)
- [ ] `flutter_assistant/lib/permissions.dart:16` `Permissions._asking`: A static future serializes permission requests across the whole app, hidden from callers. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:29` `TripComponents.all`: A mutable static list that is empty until load has run; anything reading it earlier silently gets no components. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:232` `Wikipedia._summaries`: Two static maps (_summaries and _loaded) cache results for the whole process and hold the same summaries twice. (S)
- [ ] `flutter_demo/lib/demo.dart:50` `Demo.agents`: The StreamAgents client is a global static that ChatView and DemoVoiceView read, rather than one the app creates and passes down. (M)

### Only log actionable messages to the console

[Rule](../../STYLE_GUIDE.md#only-log-actionable-messages-to-the-console) · 2

- [ ] `flutter_assistant/lib/agent_chat.dart:252` `AgentChat.close`: An unexpected error goes to debugPrint in release builds rather than to FlutterError.reportError with its stack trace. (S)
- [ ] `flutter_assistant/lib/brand_theme.dart:70` `BrandProfile.load`: debugPrint also runs in release builds, and the error is printed without its stack trace. Line 84 does the same. (S)

### Public docs describe the contract, not implementation

[Rule](../../STYLE_GUIDE.md#public-docs-describe-the-contract-not-implementation) · 3

- [ ] `flutter_assistant/lib/agent_chat.dart:117` `AgentChat.messages`: "Convenience accessors delegating to controller" is meant for four getters but documents only messages, and says nothing of what it is. (S)
- [ ] `flutter_assistant/lib/chat_screen.dart:34` `ChatScreen.starters`: Says "Whether the starters are open" of a field that is an ExpansibleController, not a bool. (S)
- [ ] `flutter_assistant/lib/device_tools.dart:282` `DeviceTools.calendarDays`: Says null means the calendar is not shared with the app, but any PlatformException gives null too. (S)

### No cross-framework justification in comments

[Rule](../../STYLE_GUIDE.md#no-cross-framework-justification-in-comments) · 2

- [ ] `flutter_assistant/lib/smooth_size.dart:7` `SmoothSize`: Justifies the one-microsecond duration by how AnimatedSize lays out and what Flutter refuses. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:931` `_SeatSelectorViewState._picker`: Justifies the struck-through label with "as iOS shows it". (S)

### Avoid empty prose

[Rule](../../STYLE_GUIDE.md#avoid-empty-prose) · 1

- [ ] `flutter_assistant/lib/chat_screen.dart:16` `ChatScreen`: "Attaches progressively" and "hands off seamlessly" describe nothing the reader can check. (S)

### Errors vs exceptions

[Rule](../../STYLE_GUIDE.md#errors-vs-exceptions) · 9

- [ ] `flutter_assistant/lib/agent_chat.dart:228` `AgentChat._syncTool`: on Object catch puts the raw error text in toolFailure for the person to read and drops the stack trace. (S)
- [ ] `flutter_assistant/lib/assistant.dart:79` `Assistant._streamToken`: A backend refusing a token is a runtime condition, but it throws a StateError. The flutter_demo sample throws an http.ClientException for the same case. (S)
- [ ] `flutter_assistant/lib/device_tools.dart:304` `DeviceTools.calendarDays`: A PlatformException becomes null, which the doc defines as a calendar that is not shared, so CalendarCheck tells the person to change Settings for any platform failure. Nothing is reported. (S)
- [ ] `flutter_assistant/lib/device_tools.dart:322` `ToolFailure`: A thrown type that implements Exception is named ToolFailure rather than ending in Exception. (S)
- [ ] `flutter_assistant/lib/settings.dart:47` `ReplyFormat._read`: Throws a bare Exception, which callers cannot tell apart, and the sheet shows its toString, so the person reads "Exception: The backend did not answer." (S)
- [ ] `flutter_assistant/lib/settings.dart:108` `_SettingsSheetState._choose`: on Object catch shows any bug as text in the sheet and drops the stack trace. The onError at line 89 does the same. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:49` `TripComponents._component`: A definition in UIComponents.json that the app has no component for is dropped without a report, though the file is copied from another repository and can gain entries. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:268` `Wikipedia._fetch`: on Object returns null for everything, so a TypeError from a changed response looks like a place with no article and is never reported. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:168` `_VoiceScreenState._toggleCamera`: on Object catch shows any error, a bug included, as a permission failure and drops the stack trace. (S)

### Avoid `if` chains or `?:` with enum values

[Rule](../../STYLE_GUIDE.md#avoid-if-chains-or--with-enum-values) · 1

- [ ] `widgetbook/lib/support/mock_camera_surface.dart:19` `MockCameraSurface.build`: Compares the CameraFacing enum with == and picks colors and text with ?: rather than a switch. (S)

### Import conventions inside the package

[Rule](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 4

- [ ] `flutter_assistant/lib/trip_components.dart:6`: Imports are out of order: flutter/material.dart comes before flutter/foundation.dart. (S)
- Imports are out of order: stream_agents_voice comes before stream_agents_openui. (S)
  - [ ] `flutter_assistant/test/brand_theme_test.dart:10`
  - [ ] `flutter_assistant/test/openui_showcase_test.dart:6`
  - [ ] `flutter_assistant/test/trip_components_test.dart:7`

### Avoid magic numbers

[Rule](../../STYLE_GUIDE.md#avoid-magic-numbers) · 2

- [ ] `flutter_assistant/lib/main.dart:272` `isLocalNetwork`: The address masks 0xfe, 0xfc and 0xf0 and the bytes 10, 172, 192 and 168 do not say which address ranges they stand for. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:704` `_GaugePainter.paint`: The insets 6, 8 and 12 depend on the stroke width of 10 but are written as bare numbers. (S)

### Be explicit about `dispose()` and the object lifecycle

[Rule](../../STYLE_GUIDE.md#be-explicit-about-dispose-and-the-object-lifecycle) · 2

- [ ] `flutter_assistant/lib/voice_screen.dart:162` `_VoiceScreenState._toggleCamera`: setState runs after awaiting the camera permission without a mounted check, so closing the call screen during the prompt while a failure shows makes setState throw, which the catch of line 168 then hides. (S)
- [ ] `flutter_demo/lib/voice_view.dart:59` `_DemoVoiceViewState._start`: Starts the call after awaiting the permission without checking mounted, so a passed-in controller starts a call whose screen is gone. (S)

### Prefer early returns

[Rule](../../STYLE_GUIDE.md#prefer-early-returns) · 1

- [ ] `widgetbook/lib/support/preview_host.dart:140` `WidgetbookSurface.build`: content is assigned, then reassigned when scrollable, then used. (S)

### Make each test entirely self-contained

[Rule](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 4

- [ ] `flutter_assistant/test/brand_theme_test.dart:64`: BrandProfile.load adds a save listener that stays for the whole file, so what this test shows depends on the tests before it. (S)
- [ ] `flutter_assistant/test/seat_selector_test.dart:33`: The late chat variable is shared by every test of the group and set by the open helper, rather than returned by it. (S)
- [ ] `flutter_demo/test/chat_view_test.dart:36`: Closes the controller and the client at the end of the body, also at line 72, so a failed expectation skips it. addTearDown would not. (S)
- [ ] `flutter_demo/test/voice_view_test.dart:30`: Disposes the controller and closes the client at the end of the body, also at line 56, so a failed expectation skips it. addTearDown would not. (S)

### Prefer more test files, avoid long test files

[Rule](../../STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files) · 1

- [ ] `flutter_assistant/test/agent_chat_test.dart:104`: About 300 of the 401 lines are the seat selector group, which could be a file of its own. (S)

### Avoid abbreviations

[Rule](../../STYLE_GUIDE.md#avoid-abbreviations) · 7

- [ ] `flutter_assistant/lib/trip_components.dart:640` `AvailabilityArguments.occupancyPct`: Pct stands for percent. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:707` `_GaugePainter.paint`: bgPaint and fgPaint shorten background and foreground. (S)
- [ ] `flutter_assistant/test/agent_chat_test.dart:130`: One-letter closure parameters m and r for a message and a route, here and on lines 160, 186, 230, 268 and 296. (S)
- [ ] `widgetbook/lib/catalog/composer_onboarding_catalog.dart:90` `_buildChatComposerComponent`: ctrl stands for controller. (S)
- [ ] `widgetbook/lib/catalog/messages_content_catalog.dart:170` `_buildMessagePartsComponent`: One-letter parameters: c for a tool call on lines 170 to 173, and a for an attachment on lines 47 and 62. (S)
- [ ] `widgetbook/lib/catalog/screens_catalog.dart:292` `_buildVoiceViewComponent`: ctx and snap shorten context and snapshot; isOff at line 135 and msg at line 176 are shortened too. (S)
- [ ] `widgetbook/lib/catalog/tools_approvals_catalog.dart:131` `_buildToolApprovalCardComponent`: req stands for request, here and on line 132. (S)

### Naming rules for callbacks and typedefs

[Rule](../../STYLE_GUIDE.md#naming-rules-for-callbacks-and-typedefs) · 4

- [ ] `flutter_assistant/lib/agent_chat.dart:80` `AgentChat._onSessionUsed`: A method named onFoo rather than handleFoo. _onControllerChanged (line 140) is too. (S)
- [ ] `flutter_assistant/lib/main.dart:211` `_LocalNetworkState._onLocalNetwork`: A bool getter named like a callback; it should read as a check, such as _isOnLocalNetwork. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:38` `_VoiceScreenState._onCall`: A field named onFoo that holds a StreamSubscription. Such a name is only for a function. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:76` `_VoiceScreenState._onVoiceChanged`: A method named onFoo rather than handleFoo. (S)

### Avoid double negatives in APIs

[Rule](../../STYLE_GUIDE.md#avoid-double-negatives-in-apis) · 2

- [ ] `flutter_assistant/lib/agent_chat.dart:209` `AgentChat._bookable`: A bool getter that does not read as a check, such as hasBookableTable. (S)
- [ ] `flutter_assistant/lib/sign_in.dart:36` `SignIn.connected`: Returns a bool but does not read as a check, such as isConnected. (S)

### Order other class members in a way that makes sense

[Rule](../../STYLE_GUIDE.md#order-other-class-members-in-a-way-that-makes-sense) · 4

- [ ] `flutter_assistant/lib/agent_chat.dart:124` `AgentChat._offers`: Fields, getters and static constants alternate with methods from line 54 to line 138. (S)
- [ ] `flutter_assistant/lib/brand_theme.dart:78` `BrandProfile._keeping`: A static field sits between the two methods that use it. (S)
- [ ] `flutter_assistant/lib/settings.dart:42` `ReplyFormat._answering`: A static constant sits between methods that use it. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:35` `_VoiceScreenState._voice`: A getter stands between the fields of the state. (S)

### Use braces for long function bodies

[Rule](../../STYLE_GUIDE.md#use-braces-for-long-function-bodies) · 16

- [ ] `flutter_assistant/lib/agent_chat.dart:111` `AgentChat.makeUI`: An arrow body that wraps over several lines. Also: 209. (S)
- [ ] `flutter_assistant/lib/brand_theme.dart:43` `BrandProfile.a2uiTheme`: An arrow body that wraps over several lines. Also: 49. (S)
- [ ] `flutter_assistant/lib/chat_screen.dart:399` `_Frosted.build`: An arrow body that wraps over several lines. Also: 195. (S)
- [ ] `flutter_assistant/lib/main.dart:219` `_LocalNetworkState.build`: An arrow body that wraps over several lines. Also: 252. (S)
- [ ] `flutter_assistant/lib/settings.dart:32` `ReplyFormat.choose`: An arrow body that wraps over several lines. Also: 58. (S)
- An arrow body that wraps over several lines. (S)
  - [ ] `flutter_assistant/lib/smooth_size.dart:30` `SmoothSize.build`
  - [ ] `flutter_demo/lib/main.dart:103` `_HomePageState._pickStyle`
  - [ ] `widgetbook/lib/main.dart:18` `buildWidgetbookDirectories`
- [ ] `flutter_assistant/lib/trip_components.dart:753` `SeatSelectorComponent.reserveTable`: An arrow body that wraps over several lines. Also: 67, 240, 285, 295, 589, 803 and 814. (S)
- [ ] `widgetbook/lib/catalog/composer_onboarding_catalog.dart:14` `_buildChatComposerComponent`: An arrow body that wraps over several lines. Also: 9 and 123. (S)
- [ ] `widgetbook/lib/catalog/errors_themes_catalog.dart:62` `_buildThemeTokensComponent`: An arrow body that wraps over several lines. Also: 8, 17 and 42. (S)
- An arrow body that wraps over several lines. Also: every other build function in the file. (S)
  - [ ] `widgetbook/lib/catalog/messages_content_catalog.dart:75` `_buildAssistantMessageComponent`
  - [ ] `widgetbook/lib/catalog/voice_catalog.dart:43` `_buildVoiceIndicatorComponent`
- [ ] `widgetbook/lib/catalog/screens_catalog.dart:20` `_buildChatViewComponent`: An arrow body that wraps over several lines. Also: 10, 150, 217 and 320. (S)
- [ ] `widgetbook/lib/catalog/tools_approvals_catalog.dart:85` `_buildToolApprovalCardComponent`: An arrow body that wraps over several lines. Also: 7, 17, 62 and 141. (S)
- [ ] `widgetbook/lib/support/preview_host.dart:11` `buildWidgetbookThemes`: An arrow body that wraps over several lines. Also: 25. (S)

### Component structure

[Rule](../../STYLE_GUIDE.md#component-structure) · 15

- [ ] `flutter_assistant/lib/chat_screen.dart:414` `_FailureBanner`: The failure is not a live region, so a screen reader does not announce it, and its buttons are shrunk to a 32 high tap target. (S)
- [ ] `flutter_assistant/lib/conversations.dart:199` `_ConversationListState.build`: EdgeInsets.only(right:) puts the padding on the wrong side in RTL. (S)
- [ ] `flutter_assistant/lib/conversations.dart:313` `_ConversationRow.build`: The swipe goes endToStart, but its Delete label is aligned with centerRight, the wrong side in RTL. (S)
- [ ] `flutter_assistant/lib/settings.dart:137` `_SettingsSheetState.build`: The chosen format is only shown by an unlabeled check icon, so a screen reader cannot tell which one is selected. The brands at line 176 have the same problem. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:27` `TripComponents`: One file of 1001 lines holds six components with their views; the guide asks for one file per component. (M)
- [ ] `flutter_assistant/lib/trip_components.dart:162` `_PlaceCardState.build`: The photo fades in over 300 ms whatever the reduced-motion setting says. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:408` `_TripMapState.build`: The pins drop one after another and bounce in without checking the reduced-motion setting. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:534` `_CalendarCheckState.build`: The date column is a fixed 96 wide, so the date wraps at a larger text scale. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:543` `_CalendarCheckState.build`: The loading placeholder is aligned with centerLeft rather than the start. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:550` `_CalendarCheckState.build`: While the calendar loads, each day holds the text "Free" in a transparent color. Screen readers still read it, so a busy day is announced as free. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:608` `RestaurantCardComponent.build`: The tappable card has no button role in its semantics; PlaceCard adds one. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:212` `_VoiceScreenState.build`: The close button is aligned with centerRight rather than the end. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:263` `_VoiceScreenState.build`: The status label animates for 200 ms without checking reduceMotion, which the same build method reads for the card. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:278` `_VoiceScreenState.build`: The captions get a fixed height of 72 meant for two lines, which a larger text scale does not fit. (S)
- [ ] `widgetbook/lib/support/mock_camera_surface.dart:62` `MockCameraSurface.build`: The two overlays are placed with left (line 64) and right (line 93) rather than start and end. (S)

### Theme system

[Rule](../../STYLE_GUIDE.md#theme-system) · 18

- [ ] `flutter_assistant/lib/brand_theme.dart:90` `BrandThemeData`: The InheritedWidget is named like a theme data class, its of returns a BrandProfile, and it extends InheritedWidget rather than InheritedTheme, so a route does not carry it. (S)
- [ ] `flutter_assistant/lib/chat_screen.dart:316`: Literal spacing where a spacing token has the same value; also at line(s) 320, 323, 342, 439 and 441. (S)
- [ ] `flutter_assistant/lib/chat_screen.dart:424` `_FailureBanner.build`: A literal text size and height rather than a text token. The corner radius of 12 at line 435 is a literal too. (S)
- [ ] `flutter_assistant/lib/conversations.dart:236`: Literal spacing where a spacing token has the same value; also at line(s) 263. (S)
- [ ] `flutter_assistant/lib/settings.dart:131`: Literal spacing where a spacing token has the same value; also at line(s) 141, 155 and 183. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:184`: Literal spacing where a spacing token has the same value; also at line(s) 189, 514, 517, 531, 615, 618, 664, 897, 917, 924 and 977. (S)
- [ ] `flutter_assistant/lib/voice_screen.dart:207`: Literal spacing where a spacing token has the same value; also at line(s) 210, 224, 237, 243, 284, 313, 317, 339, 344, 349, 365 and 405. (S)
- [ ] `flutter_demo/lib/main.dart:22` `FlutterDemoApp._voiceTheme`: Hard-codes the Stream blue that accentPrimary, the default palette, already gives in light mode. The listening red is a literal too, and neither changes with the brightness. (S)
- [ ] `flutter_demo/lib/notice.dart:23`: Literal spacing where a spacing token has the same value; also at line(s) 26. (S)
- [ ] `flutter_demo/lib/voice_view.dart:108`: Literal spacing where a spacing token has the same value; also at line(s) 127, 179, 182, 186 and 208. (S)
- [ ] `widgetbook/lib/catalog/errors_themes_catalog.dart:99`: Literal spacing where a spacing token has the same value; also at line(s) 156, 158 and 211. (S)
- [ ] `widgetbook/lib/catalog/errors_themes_catalog.dart:103` `_buildThemeTokensComponent`: Literal text styles rather than text tokens, also at lines 119, 177, 185 and 217. (S)
- [ ] `widgetbook/lib/catalog/messages_content_catalog.dart:122`: Literal spacing where a spacing token has the same value; also at line(s) 221 and 224. (S)
- [ ] `widgetbook/lib/catalog/screens_catalog.dart:193`: Literal spacing where a spacing token has the same value; also at line(s) 343 and 389. (S)
- [ ] `widgetbook/lib/catalog/screens_catalog.dart:202` `_buildConversationViewComponent`: Literal text styles rather than text tokens, also at lines 351 and 397, and literal radii of 14 at lines 339 and 385. (S)
- [ ] `widgetbook/lib/catalog/voice_catalog.dart:295`: Literal spacing where a spacing token has the same value; also at line(s) 342. (S)
- [ ] `widgetbook/lib/catalog/voice_catalog.dart:347` `_buildCameraPreviewComponent`: Literal text styles rather than text tokens, also at lines 305 and 351. (S)
- [ ] `widgetbook/lib/support/mock_camera_surface.dart:44`: Literal spacing where a spacing token has the same value; also at line(s) 71. (S)

### Icons

[Rule](../../STYLE_GUIDE.md#icons) · 13

- [ ] `flutter_assistant/lib/chat_screen.dart:49`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 58, 67, 78, 381 and 443; streamIcons has calendar, notification and exclamationCircleFill. (S)
- [ ] `flutter_assistant/lib/conversations.dart:99`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 120, 205 and 323; streamIcons has pin, unpin, delete and settings. (S)
- [ ] `flutter_assistant/lib/settings.dart:137`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 176; streamIcons has checkmark. (S)
- [ ] `flutter_assistant/lib/trip_components.dart:413`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 522 and 973; streamIcons has location and calendar. (S)
- [ ] `flutter_demo/lib/chat_view.dart:61`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 67; streamIcons has lock. (S)
- [ ] `flutter_demo/lib/main.dart:122`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 138, 146, 165, 166, 170 and 171; streamIcons has lock, unlock and messageBubble. (S)
- [ ] `flutter_demo/lib/voice_view.dart:118`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 137, 148 and 227; streamIcons has phoneFill, voiceFill and phoneDownFill. (S)
- [ ] `widgetbook/lib/catalog/composer_onboarding_catalog.dart:61`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 113. (S)
- [ ] `widgetbook/lib/catalog/messages_content_catalog.dart:228`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. In place of it, streamIcons has retry. (S)
- [ ] `widgetbook/lib/catalog/screens_catalog.dart:86`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 110 and 196; streamIcons has sparkle. (S)
- [ ] `widgetbook/lib/catalog/voice_catalog.dart:344`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. In place of it, streamIcons has videoOffFill. (S)
- [ ] `widgetbook/lib/support/fixtures.dart:78`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 84. (S)
- [ ] `widgetbook/lib/support/mock_camera_surface.dart:46`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. Also at line(s) 76 and 100; streamIcons has videoFill and cameraFlipFill. (S)

### Translations

[Rule](../../STYLE_GUIDE.md#translations) · 3

- [ ] `flutter_assistant/lib/voice_screen.dart:419` `_CallControls.build`: Literal "Unmute", "Mute" and "Hang up" (line 426) tooltips, though VoiceTranslations has all three. (S)
- [ ] `flutter_demo/lib/voice_view.dart:132` `_VoiceControls.build`: Literal "Unmute", "Mute" and "Hang up" (line 146) tooltips, though VoiceTranslations has all three. (S)
- [ ] `widgetbook/lib/support/mock_camera_surface.dart:99` `MockCameraSurface.build`: A literal "Switch camera" tooltip, though VoiceTranslations has it. (S)

### Name tests based on the behavior being tested

[Rule](../../TESTING.md#name-tests-based-on-the-behavior-being-tested) · 3

- [ ] `flutter_assistant/test/agent_chat_test.dart:28`: A test of requestOptionsFor sits in the group of reasoningEffortOf, so the report names the wrong function. (S)
- [ ] `flutter_demo/test/chat_view_test.dart:43`: Named "renders incognito empty notice when incognito is true", which repeats the parameter rather than what a person sees. (S)
- [ ] `widgetbook/test/smoke_test.dart:42`: Named "catalog exposes every planned use case", but only checks that there are at least 35, so a removed use case can pass. (S)

### One behavior per test

[Rule](../../TESTING.md#one-behavior-per-test) · 7

- [ ] `flutter_assistant/test/agent_chat_test.dart:351`: One test covers booking a table, keeping the booking and removing the tool. The test at line 365 also covers three behaviors. (S)
- [ ] `flutter_assistant/test/brand_theme_test.dart:24`: One test covers restoring the saved brand and saving the next one. The test at line 37 does the same for an unreadable brand. (S)
- [ ] `flutter_assistant/test/openui_showcase_test.dart:38`: One test covers progressive drawing of a restaurant card, a gauge and a seat selector and then tapping a table. (S)
- [ ] `flutter_demo/test/chat_view_test.dart:9`: One test covers the view, the empty notice and the starters. (S)
- [ ] `flutter_demo/test/demo_test.dart:37`: Named for issue_refund asking first, but also asserts that lookup_order needs no approval. (S)
- [ ] `flutter_demo/test/voice_view_test.dart:62`: One test covers showing the options and reporting the choice. (S)
- [ ] `widgetbook/test/smoke_test.dart:53`: One test pumps every use case in a loop, so the first failure hides the rest. A test per use case would name the broken one. (S)

### Only include relevant details in a test

[Rule](../../TESTING.md#only-include-relevant-details-in-a-test) · 1

- [ ] `flutter_assistant/test/openui_showcase_test.dart:60`: Sets the ember brand, though no assertion looks at the brand. The app setup is also written inline twice (lines 63 and 90). (S)

### `group` is for shared preconditions, not for organizing a file

[Rule](../../TESTING.md#group-is-for-shared-preconditions-not-for-organizing-a-file) · 8

- [ ] `flutter_assistant/test/agent_chat_test.dart:14`: Groups tests by the class or function under test: AgentChat.reasoningEffortOf and AgentChat (line 36). (S)
- [ ] `flutter_assistant/test/brand_theme_test.dart:23`: Groups tests by the class or function under test: BrandProfile. (S)
- [ ] `flutter_assistant/test/main_test.dart:5`: Groups tests by the class or function under test: isLocalNetwork. (S)
- [ ] `flutter_assistant/test/permissions_test.dart:6`: Groups tests by the class or function under test: Permissions.isRefused. (S)
- [ ] `flutter_assistant/test/reply_format_test.dart:8`: Groups tests by the class or function under test: ReplyFormat. (S)
- [ ] `flutter_assistant/test/seat_selector_test.dart:31`: Groups tests by the class or function under test: SeatSelectorComponent. (S)
- [ ] `flutter_assistant/test/smooth_size_test.dart:7`: Groups tests by the class or function under test: SmoothSize. (S)
- [ ] `flutter_assistant/test/trip_components_test.dart:18`: Groups tests by the class or function under test: SeatSelectorComponent, PlaceCard (line 108) and TripMap (line 164). (S)

## Found by script
