// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/preview_host.dart';

WidgetbookFolder buildErrorsThemesFolder() => WidgetbookFolder(
  name: '06 · Errors & Themes',
  children: [
    _buildErrorViewComponent(),
    _buildOfflineBannerComponent(),
    _buildThemeTokensComponent(),
  ],
);

WidgetbookComponent _buildErrorViewComponent() => WidgetbookComponent(
  name: 'SessionErrorState',
  useCases: [
    WidgetbookUseCase(
      name: 'Connection Failure vs Offline',
      builder: (context) {
        final isOffline = context.knobs.boolean(label: 'Offline Variant');
        final customTitle = context.knobs.stringOrNull(label: 'Custom Title', defaultToNull: true);
        final retryLabel = context.knobs.string(label: 'Retry Label', initialValue: 'Retry');
        return Scaffold(
          body: SessionErrorState(
            error: isOffline
                ? const TransportException('Network unreachable')
                : const RouterException(503, 'Service unavailable', requestId: 'req_503'),
            isOffline: isOffline,
            title: customTitle?.isEmpty == true ? null : customTitle,
            retryLabel: retryLabel,
            onRetry: () => showPreviewAction(context, 'Retry tapped'),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildOfflineBannerComponent() => WidgetbookComponent(
  name: 'OfflineBanner',
  useCases: [
    WidgetbookUseCase(
      name: 'Inline Banner',
      builder: (context) {
        final title = context.knobs.stringOrNull(label: 'Custom Title', defaultToNull: true);
        final retryLabel = context.knobs.string(label: 'Retry Label', initialValue: 'Retry');
        return WidgetbookSurface(
          child: OfflineBanner(
            title: title?.isEmpty == true ? null : title,
            retryLabel: retryLabel,
            onRetry: () => showPreviewAction(context, 'Reconnect tapped'),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildThemeTokensComponent() => WidgetbookComponent(
  name: 'Theme Tokens (StreamTheme, AITheme & VoiceTheme)',
  useCases: [
    WidgetbookUseCase(
      name: 'Tokens and Theme Overrides',
      builder: (context) {
        final ai = AITheme.of(context);
        final voice = VoiceTheme.of(context);
        final colors = context.streamColorScheme;
        final tokens = <(String, Color?)>[
          ('backgroundApp', colors.backgroundApp),
          ('backgroundElevation1', colors.backgroundElevation1),
          ('backgroundSurfaceSubtle', colors.backgroundSurfaceSubtle),
          ('borderDefault', colors.borderDefault),
          ('accentPrimary', colors.accentPrimary),
          ('textOnAccent', colors.textOnAccent),
          ('textPrimary', colors.textPrimary),
          ('textSecondary', colors.textSecondary),
          ('accentError', colors.accentError),
          ('accentSuccess', colors.accentSuccess),
          ('accentWarning', colors.accentWarning),
          (
            'ai.conversation.userMessageBackground',
            ai.conversationTheme.userMessageBackgroundColor,
          ),
          ('ai.composer.backgroundColor', ai.composerTheme.backgroundColor),
          ('ai.codeBlock.backgroundColor', ai.codeBlockTheme.backgroundColor),
          ('voice.controls.backgroundColor', voice.controlsTheme.backgroundColor),
          ('voice.controls.activeBackgroundColor', voice.controlsTheme.activeBackgroundColor),
          ('voice.controls.endCallBackgroundColor', voice.controlsTheme.endCallBackgroundColor),
          ('voice.captions.backgroundColor', voice.captionsTheme.backgroundColor),
        ];

        return WidgetbookSurface(
          maxWidth: 640,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Text(
                'Active Theme Tokens',
                style: TextStyle(
                  color: context.streamColorScheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (name, color) in tokens)
                    _TokenSwatch(name: name, color: color ?? Colors.transparent),
                ],
              ),
              Text(
                'Voice Visualizer Palettes',
                style: TextStyle(
                  color: context.streamColorScheme.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _PaletteRow(label: 'Agent', colors: VoiceVisualizationTheme.paletteOf(context)),
              _PaletteRow(
                label: 'Listening',
                colors: VoiceVisualizationTheme.paletteOf(context, listening: true),
              ),
            ],
          ),
        );
      },
    ),
  ],
);

class _TokenSwatch extends StatelessWidget {
  const _TokenSwatch({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hex = '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
    return SizedBox(
      width: 190,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.streamColorScheme.backgroundSurfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.streamColorScheme.borderDefault),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            spacing: 8,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: context.streamColorScheme.borderDefault),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.streamColorScheme.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      hex,
                      style: TextStyle(
                        color: context.streamColorScheme.textTertiary,
                        fontSize: 10,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaletteRow extends StatelessWidget {
  const _PaletteRow({required this.label, required this.colors});

  final String label;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 8,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: TextStyle(color: context.streamColorScheme.textSecondary, fontSize: 12),
          ),
        ),
        for (final color in colors)
          Container(
            width: 32,
            height: 20,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: context.streamColorScheme.borderDefault),
            ),
          ),
      ],
    );
  }
}
