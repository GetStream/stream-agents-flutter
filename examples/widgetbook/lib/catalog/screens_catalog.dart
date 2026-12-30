// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/fixtures.dart';
import '../support/mock_camera_surface.dart';
import '../support/preview_host.dart';

WidgetbookFolder buildScreensFolder() => WidgetbookFolder(
  name: '01 · Screens',
  children: [
    _buildChatViewComponent(),
    _buildConversationViewComponent(),
    _buildVoiceViewComponent(),
    _buildHeadlessBuildersComponent(),
  ],
);

WidgetbookComponent _buildChatViewComponent() => WidgetbookComponent(
  name: 'AgentSessionView',
  useCases: [
    WidgetbookUseCase(
      name: 'Interactive Playground',
      builder: (context) {
        final status = context.knobs.object.dropdown<ThinkingStatus>(
          label: 'Status',
          options: const [
            ThinkingStatusIdle(),
            ThinkingStatusThinking(label: 'Checking courier updates…'),
            ThinkingStatusStreaming(),
            ThinkingStatusError(message: 'Agent temporarily unavailable'),
          ],
          initialOption: const ThinkingStatusIdle(),
          labelBuilder: (value) => switch (value) {
            ThinkingStatusIdle() => 'idle',
            ThinkingStatusThinking() => 'thinking',
            ThinkingStatusStreaming() => 'streaming',
            ThinkingStatusError() => 'error',
          },
        );
        final isReconnecting = context.knobs.boolean(label: 'Reconnecting Banner');
        final isOffline = context.knobs.boolean(label: 'Offline Banner');
        final hasError = context.knobs.boolean(label: 'Inline Error Banner');
        final showActiveTools = context.knobs.boolean(label: 'Active Tool Calls Footer');
        final showToolCalls = context.knobs.boolean(label: 'Show Tool Calls', initialValue: true);
        final showReplyActions = context.knobs.boolean(
          label: 'Show Reply Actions',
          initialValue: true,
        );
        final showVoice = context.knobs.boolean(label: 'Voice Handoff Button', initialValue: true);

        final config = (
          status: status,
          isReconnecting: isReconnecting,
          isOffline: isOffline,
          hasError: hasError,
          showActiveTools: showActiveTools,
        );

        return Scaffold(
          appBar: AppBar(title: const Text('Stream Support')),
          body: PreviewControllerHost<AgentSessionController, Object>(
            config: config,
            create: (_) => AgentSessionController.preview(
              messages: previewSeededMessages,
              status: hasError
                  ? const ThinkingStatusError(
                      message: 'Agent temporarily unavailable',
                      cause: RouterException(
                        503,
                        'Agent temporarily unavailable',
                        requestId: 'req_9f',
                      ),
                    )
                  : status,
              isReconnecting: isReconnecting,
              isOffline: isOffline,
              activeToolCalls: showActiveTools ? previewActiveToolCalls : const [],
              onSend: (text) async => 'Preview reply to "$text".',
              onSignIn: (_) async => true,
            ),
            builder: (context, controller) => PreviewUIHost(
              send: (action) => controller.createResponse(action.label, uiAction: action.json),
              builder: (context, ui) => AgentSessionView(
                controller: controller,
                suggestions: previewSuggestionChips,
                showToolCalls: showToolCalls,
                showReplyActions: showReplyActions,
                useDollarDelimitersForMath: true,
                ui: ui,
                composerTrailingBuilder: showVoice
                    ? (_, _) => IconButton.filled(
                        tooltip: 'Start voice',
                        onPressed: () => showPreviewAction(context, 'Voice handoff tapped'),
                        icon: const Icon(Icons.graphic_eq_rounded),
                      )
                    : null,
                onShare: (reply) => showPreviewAction(context, 'Shared reply (${reply.id})'),
              ),
            ),
          ),
        );
      },
    ),
    WidgetbookUseCase(
      name: 'Empty — Suggestion Chips',
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Quick Prompts')),
        body: PreviewControllerHost<AgentSessionController, String>(
          config: 'empty-suggestion-chips',
          create: (_) =>
              AgentSessionController.preview(onSend: (text) async => 'Preview reply to "$text".'),
          builder: (context, controller) => AgentSessionView(
            controller: controller,
            suggestions: previewSuggestionChips,
            composerTrailingBuilder: (_, _) => IconButton.filled(
              tooltip: 'Start voice',
              onPressed: () => showPreviewAction(context, 'Voice handoff tapped'),
              icon: const Icon(Icons.graphic_eq_rounded),
            ),
          ),
        ),
      ),
    ),
    WidgetbookUseCase(
      name: 'Connecting (Initial Open)',
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Opening Session')),
        body: PreviewControllerHost<AgentSessionController, String>(
          config: 'connecting',
          create: (_) =>
              AgentSessionController.preview(connection: const SessionConnectionConnecting()),
          builder: (context, controller) => AgentSessionView(controller: controller),
        ),
      ),
    ),
    WidgetbookUseCase(
      name: 'Connection Failed (Full Screen)',
      builder: (context) {
        final offline = context.knobs.boolean(label: 'Offline Error', initialValue: true);
        return Scaffold(
          appBar: AppBar(title: const Text('Offline Session')),
          body: PreviewControllerHost<AgentSessionController, bool>(
            config: offline,
            create: (isOff) {
              final AgentsException failure = isOff
                  ? const TransportException('Network unreachable')
                  : const RouterException(502, 'Upstream gateway timed out', requestId: 'req_404');
              return AgentSessionController.preview(
                connection: SessionConnectionFailed(
                  message: failure.message,
                  cause: failure,
                  isOffline: isOff,
                ),
              );
            },
            builder: (context, controller) => AgentSessionView(controller: controller),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildConversationViewComponent() => WidgetbookComponent(
  name: 'MessageList',
  useCases: [
    WidgetbookUseCase(
      name: 'Multi-Turn Transcript',
      builder: (context) {
        final showToolCalls = context.knobs.boolean(label: 'Show Tool Calls', initialValue: true);
        final showReplyActions = context.knobs.boolean(
          label: 'Show Reply Actions',
          initialValue: true,
        );
        return Scaffold(
          body: PreviewControllerHost<AgentSessionController, String>(
            config: 'conversation-long',
            create: (_) => AgentSessionController.preview(
              messages: previewLongConversation,
              onSend: (text) async => 'Regenerated response for "$text".',
            ),
            builder: (context, controller) => PreviewUIHost(
              send: (action) => controller.createResponse(action.label, uiAction: action.json),
              builder: (context, ui) => MessageList(
                controller: controller,
                showToolCalls: showToolCalls,
                showReplyActions: showReplyActions,
                useDollarDelimitersForMath: true,
                ui: ui,
                onShare: (msg) => showPreviewAction(context, 'Shared ${msg.id}'),
              ),
            ),
          ),
        );
      },
    ),
    WidgetbookUseCase(
      name: 'Empty State Slot',
      builder: (context) => Scaffold(
        body: PreviewControllerHost<AgentSessionController, String>(
          config: 'conversation-empty',
          create: (_) => AgentSessionController.preview(),
          builder: (context, controller) => MessageList(
            controller: controller,
            emptyContent: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 36,
                  color: context.streamColorScheme.accentPrimary,
                ),
                Text(
                  'Ask anything about your orders',
                  style: TextStyle(
                    color: context.streamColorScheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ],
);

WidgetbookComponent _buildVoiceViewComponent() => WidgetbookComponent(
  name: 'VoiceView',
  useCases: [
    WidgetbookUseCase(
      name: 'Interactive Voice Call',
      builder: (context) {
        final agentState = context.knobs.object.dropdown<VoiceAgentState>(
          label: 'Agent State',
          options: VoiceAgentState.values,
          initialOption: VoiceAgentState.speaking,
          labelBuilder: (value) => value.name,
        );
        final style = context.knobs.object.segmented<VoiceVisual>(
          label: 'Visualizer Style',
          options: VoiceVisual.values,
          initialOption: VoiceVisual.glow,
          labelBuilder: (value) => value.name,
        );
        final isOnCall = context.knobs.boolean(label: 'On a Call', initialValue: true);
        final hasCaption = context.knobs.boolean(label: 'Caption', initialValue: true);
        final isUserSpeaking = context.knobs.boolean(label: 'User Speaking');
        final showCamera = context.knobs.boolean(label: 'Show Camera Button');
        final showChat = context.knobs.boolean(label: 'Show Chat Button', initialValue: true);
        final isCameraEnabled = context.knobs.boolean(label: 'Mock Camera Enabled');
        final isMuted = context.knobs.boolean(label: 'Muted');
        final showApproval = context.knobs.boolean(label: 'Pending Tool Approval');
        final showLiveUI = context.knobs.boolean(label: 'Live Generative UI Card');
        final hasFailure = context.knobs.boolean(label: 'Failure');
        final audioLevel = context.knobs.doubleOrNull.slider(
          label: 'Audio Level',
          min: 0,
          max: 1,
          initialValue: 0.65,
          precision: 2,
        );

        final config = (
          agentState: agentState,
          isOnCall: isOnCall,
          hasCaption: hasCaption,
          isUserSpeaking: isUserSpeaking,
          isCameraEnabled: isCameraEnabled,
          isMuted: isMuted,
          showApproval: showApproval,
          showLiveUI: showLiveUI,
          hasFailure: hasFailure,
          audioLevel: audioLevel,
        );

        return Scaffold(
          body: PreviewControllerHost<VoiceController, Object>(
            config: config,
            create: (_) => VoiceController.preview(
              isJoined: isOnCall && agentState != VoiceAgentState.connecting,
              isStarting: isOnCall && agentState == VoiceAgentState.connecting,
              callStartedAt: isOnCall ? DateTime.now() : null,
              isMuted: isMuted,
              isCameraEnabled: isCameraEnabled,
              presence: VoicePresence(
                agentState: isOnCall ? agentState : VoiceAgentState.idle,
                speaker: audioLevel == null
                    ? null
                    : VoiceSpeaker(isUser: isUserSpeaking, level: audioLevel),
              ),
              caption: isOnCall && hasCaption
                  ? VoiceCaption(
                      text: isUserSpeaking
                          ? 'Could you check when order A-1042 will arrive at my doorstep?'
                          : 'Your order A-1042 is on the courier van now and should arrive before '
                                '5:00 PM today.',
                      isUser: isUserSpeaking,
                    )
                  : null,
              pendingApproval: showApproval ? previewToolApprovalRequest : null,
              liveUITurn: showLiveUI ? previewVoiceLiveUITurn : null,
              failure: hasFailure
                  ? const TransportException('Audio route disconnected. Tap retry to rejoin.')
                  : null,
            ),
            builder: (context, voice) => PreviewUIHost(
              builder: (context, ui) => VoiceView(
                voice: voice,
                visual: style,
                cameraPreviewBuilder: (ctx, snap) =>
                    MockCameraSurface(voice: voice, snapshot: snap),
                ui: ui,
                showCamera: showCamera,
                onOpenChat: showChat ? () => showPreviewAction(context, 'Open chat tapped') : null,
              ),
            ),
          ),
        );
      },
    ),
    WidgetbookUseCase(
      name: 'Permission Denied',
      builder: (context) => Scaffold(
        body: PreviewControllerHost<VoiceController, String>(
          config: 'voice-permission-denied',
          create: (_) => VoiceController.preview(),
          builder: (context, voice) =>
              VoiceView(voice: voice, autoStart: true, onRequestPermission: () async => false),
        ),
      ),
    ),
  ],
);

WidgetbookComponent _buildHeadlessBuildersComponent() => WidgetbookComponent(
  name: 'Headless Builders',
  useCases: [
    WidgetbookUseCase(
      name: 'AgentSessionBuilder Snapshot',
      builder: (context) => WidgetbookSurface(
        child: PreviewControllerHost<AgentSessionController, String>(
          config: 'session-builder',
          create: (_) => AgentSessionController.preview(
            messages: previewSeededMessages,
            activeToolCalls: previewActiveToolCalls,
          ),
          builder: (context, controller) => AgentSessionBuilder(
            controller: controller,
            builder: (context, snapshot, _) {
              final colors = context.streamColorScheme;
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.backgroundSurfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Text(
                        'AgentSessionBuilder · Live Snapshot',
                        style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      Text('status: ${snapshot.status}'),
                      Text('messages: ${snapshot.messages.length}'),
                      Text('connection: ${snapshot.connection}'),
                      Text('hasMessages: ${snapshot.hasMessages}'),
                      Text('activeToolCalls: ${snapshot.activeToolCalls.length}'),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
    WidgetbookUseCase(
      name: 'VoiceBuilder Snapshot',
      builder: (context) => WidgetbookSurface(
        child: PreviewControllerHost<VoiceController, String>(
          config: 'voice-builder',
          create: (_) => VoiceController.preview(
            isJoined: true,
            presence: const VoicePresence(
              agentState: VoiceAgentState.listening,
              speaker: VoiceSpeaker(isUser: true, level: 0.42),
            ),
          ),
          builder: (context, voice) => VoiceBuilder(
            controller: voice,
            builder: (context, snapshot, _) {
              final colors = context.streamColorScheme;
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.backgroundSurfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Text(
                        'VoiceBuilder · Live Snapshot',
                        style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'agentState: ${snapshot.agentState.name} '
                        '(${voiceStatusLabel(snapshot.presence, VoiceTranslations.of(context), isJoined: snapshot.isJoined)})',
                      ),
                      Text('isJoined: ${snapshot.isJoined} · isMuted: ${snapshot.isMuted}'),
                      Text('audioLevel: ${snapshot.audioLevel.toStringAsFixed(2)}'),
                      const SizedBox(height: 6),
                      FilledButton.tonal(
                        onPressed: voice.toggleMute,
                        child: Text(snapshot.isMuted ? 'Unmute' : 'Toggle Mute'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  ],
);
