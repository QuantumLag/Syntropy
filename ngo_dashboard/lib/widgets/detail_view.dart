import 'dart:ui';
import 'package:flutter/material.dart';

import '../models/volunteer.dart';
import '../theme/app_theme.dart';
import 'mira_gauge.dart';

class DetailView extends StatefulWidget {
  final Map<String, dynamic>? report;
  final StrategicMatchResult? strategicMatch;
  final Future<StrategicMatchResult?> Function(Map<String, dynamic> report)?
      onMatchRequested;
  final VoidCallback? onClose;

  const DetailView({
    super.key,
    this.report,
    this.strategicMatch,
    this.onMatchRequested,
    this.onClose,
  });

  @override
  State<DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<DetailView> {
  bool _matching = false;
  bool _deploying = false;
  String? _matchError;

  @override
  Widget build(BuildContext context) {
    if (widget.report == null) {
      return _buildEmptyState();
    }

    final report = widget.report!;

    // ── Safe extraction ──────────────────────────────────────────────────────
    final double priorityVal = (report['priority_score'] ?? 5).toDouble();

    // RAG-derived cluster; fall back to legacy 'category'
    final String clusterLabel =
        (report['un_cluster'] ?? report['category'] ?? 'General').toString();

    final String reasoning =
        (report['priority_reasoning'] ?? 'No reasoning provided.').toString();
    final String transcription = (report['raw_transcription'] ?? '').toString();
    final Map<String, dynamic> observations =
        Map<String, dynamic>.from(report['field_observations'] ?? {});
    final String contextData = (report['context'] ?? '').toString();

    // GAP ANALYSIS (new RAG field)
    final String gapAnalysis = (report['gap_analysis'] ?? '').toString();

    // PRIORITY BREAKDOWN (new RAG field)
    final Map<String, dynamic> rawBreakdown =
        Map<String, dynamic>.from(report['priority_breakdown'] ?? {});
    final double severityScore =
        (rawBreakdown['severity'] ?? 0).toDouble().clamp(0, 10);
    final double urgencyScore =
        (rawBreakdown['urgency'] ?? 0).toDouble().clamp(0, 10);
    final double vulnerabilityScore =
        (rawBreakdown['vulnerability'] ?? 0).toDouble().clamp(0, 10);

    // Priority colour (0-10 scale)
    Color priorityColor;
    if (priorityVal >= 8.0) {
      priorityColor = AppTheme.urgent;
    } else if (priorityVal >= 6.0) {
      priorityColor = AppTheme.warning;
    } else if (priorityVal >= 4.0) {
      priorityColor = const Color(0xFFEAB308);
    } else {
      priorityColor = AppTheme.stable;
    }

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          color: AppTheme.background.withValues(alpha: 0.4),
          child: Column(
            children: [
              // ── Top Bar with Close Button ─────────────────────────────────
              _buildTopBar(),

              // ── Main Content ──────────────────────────────────────────────
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Media Preview Section
                      _buildMediaPreview(clusterLabel),
                      const SizedBox(height: 32),

                      // 2. Primary Metrics (Large Gauge + Badge)
                      _buildPrimaryMetrics(clusterLabel, priorityVal, priorityColor),
                      const SizedBox(height: 32),

                      // 3. Priority Breakdown (Mini Gauges)
                      _buildPriorityMetricsRow(context, severityScore, urgencyScore, vulnerabilityScore),
                      const SizedBox(height: 32),

                      // 4. Intelligence & Context
                      _buildGapAnalysisCallout(context, gapAnalysis),
                      const SizedBox(height: 24),
                      _buildReasoningCard(context, reasoning, severityScore, urgencyScore, vulnerabilityScore, priorityColor),
                      const SizedBox(height: 24),
                      _buildInfoSection('Field Intelligence', transcription, AppTheme.accent, isItalic: true),
                      const SizedBox(height: 24),
                      if (contextData.isNotEmpty && contextData != 'Not clear')
                        _buildInfoSection('Background Context', contextData, AppTheme.textSecondary),
                      const SizedBox(height: 24),
                      _buildObservationsSection(observations),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),

              // ── Action Buttons Footer ─────────────────────────────────────
              _buildActionFooter(report),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.border.withValues(alpha: 0.5))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'INCIDENT DETAIL',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
          IconButton(
            onPressed: widget.onClose,
            icon: const Icon(Icons.close, color: AppTheme.textPrimary),
            style: IconButton.styleFrom(
              backgroundColor: AppTheme.surfaceElevated,
              padding: const EdgeInsets.all(8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPreview(String cluster) {
    return Container(
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: AppTheme.surfaceElevated,
        image: const DecorationImage(
          image: NetworkImage('https://images.unsplash.com/photo-1532938911079-1b06ac7ceec7?auto=format&fit=crop&q=80&w=1000'),
          fit: BoxFit.cover,
          opacity: 0.6,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withValues(alpha: 0.7)],
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppTheme.accent,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40),
            ),
          ),
          Positioned(
            bottom: 16,
            left: 16,
            child: Row(
              children: [
                const Icon(Icons.audiotrack, color: Colors.white70, size: 16),
                const SizedBox(width: 8),
                Text(
                  'SITREP_AUDIO_${cluster.toUpperCase()}.MP3',
                  style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryMetrics(String cluster, double priority, Color color) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            height: 50,
            child: MiraGauge(score: priority),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cluster.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textPrimary,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: color.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    'PRIORITY SCORE: ${priority.toStringAsFixed(1)}',
                    style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionFooter(Map<String, dynamic> report) {
    return Container(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 40),
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.8),
        border: Border(top: BorderSide(color: AppTheme.border.withValues(alpha: 0.5))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildStrategicActionCard(report),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'DEPLOY RESPONSE', 
                  AppTheme.urgent, 
                  Icons.emergency,
                  _deploying,
                  () async {
                    setState(() => _deploying = true);
                    await Future.delayed(const Duration(seconds: 2));
                    if (mounted) setState(() => _deploying = false);
                  }
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildActionButton(
                  'GENERATE STRATEGY', 
                  AppTheme.accent, 
                  Icons.psychology,
                  _matching,
                  () async {
                    setState(() {
                      _matching = true;
                      _matchError = null;
                    });
                    try {
                      await widget.onMatchRequested!(report);
                    } catch (e) {
                      if (mounted) setState(() => _matchError = e.toString());
                    } finally {
                      if (mounted) setState(() => _matching = false);
                    }
                  }
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(String label, Color color, IconData icon, bool isLoading, VoidCallback onPressed) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withValues(alpha: 0.1),
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: color.withValues(alpha: 0.3)),
        ),
        elevation: 0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isLoading)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(icon, size: 20),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1),
          ),
        ],
      ),
    );
  }

  // ── Empty state ────────────────────────────────────────────────────────────
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.analytics_outlined,
              size: 80,
              color: AppTheme.textSecondary.withValues(alpha: 0.2)),
          const SizedBox(height: 24),
          const Text(
            'SELECT AN INCIDENT',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 14,
              letterSpacing: 2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Review real-time data from the field',
            style: TextStyle(
                color: AppTheme.textSecondary.withValues(alpha: 0.6),
                fontSize: 13),
          ),
        ],
      ),
    );
  }



  // ── Priority Metrics Row ───────────────────────────────────────────────────
  Widget _buildPriorityMetricsRow(BuildContext context, double severity,
      double urgency, double vulnerability) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('PRIORITY METRICS', AppTheme.accent),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            color: AppTheme.surface.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildGauge(context, 'Severity', severity, AppTheme.urgent),
              _buildGaugeDivider(),
              _buildGauge(context, 'Urgency', urgency, AppTheme.warning),
              _buildGaugeDivider(),
              _buildGauge(
                  context, 'Vulnerability', vulnerability, AppTheme.accent),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGaugeDivider() {
    return Container(
      height: 60,
      width: 1,
      color: AppTheme.border.withValues(alpha: 0.4),
    );
  }

  Widget _buildGauge(
      BuildContext context, String label, double value, Color color) {
    final double fraction = value / 10.0;
    return Column(
      children: [
        SizedBox(
          width: 80,
          height: 80,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Background track
              CircularProgressIndicator(
                value: 1.0,
                strokeWidth: 6,
                color: color.withValues(alpha: 0.12),
              ),
              // Filled arc
              CircularProgressIndicator(
                value: fraction,
                strokeWidth: 6,
                color: color,
                strokeCap: StrokeCap.round,
              ),
              // Score label
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value.toStringAsFixed(1),
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  Text(
                    '/ 10',
                    style: TextStyle(
                      color: AppTheme.textSecondary.withValues(alpha: 0.6),
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }

  // ── Gap Analysis Callout ───────────────────────────────────────────────────
  Widget _buildGapAnalysisCallout(BuildContext context, String gapText) {
    if (gapText.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('HUMANITARIAN GAP ANALYSIS', const Color(0xFF818CF8)),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF818CF8).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.crisis_alert_rounded, color: Color(0xFF818CF8), size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: SelectableText(
                  gapText,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 14,
                    height: 1.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Generic info section ───────────────────────────────────────────────────
  Widget _buildInfoSection(String title, String content, Color accentColor,
      {bool isItalic = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel(title.toUpperCase(), accentColor),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surface.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border.withValues(alpha: 0.3)),
          ),
          child: SelectableText(
            content,
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 14,
              height: 1.5,
              fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReasoningCard(BuildContext context, String reasoning, double severity, double urgency, double vulnerability, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('AI ASSESSMENT & MATH', color),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surface.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildMathChip('Sev: ${severity.toStringAsFixed(1)} * 0.4', AppTheme.urgent),
                    const Text(' + ', style: TextStyle(color: AppTheme.textSecondary)),
                    _buildMathChip('Urg: ${urgency.toStringAsFixed(1)} * 0.4', AppTheme.warning),
                    const Text(' + ', style: TextStyle(color: AppTheme.textSecondary)),
                    _buildMathChip('Vul: ${vulnerability.toStringAsFixed(1)} * 0.2', AppTheme.accent),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SelectableText(
                reasoning,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMathChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildSectionLabel(String title, Color accentColor) {
    return Row(
      children: [
        Container(width: 12, height: 2, color: accentColor),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.textSecondary.withValues(alpha: 0.7),
            letterSpacing: 2,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  // ── Field Observations ─────────────────────────────────────────────────────
  Widget _buildObservationsSection(Map<String, dynamic> observations) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('FIELD METRICS', AppTheme.stable),
        const SizedBox(height: 16),
        if (observations.isEmpty)
          const Text('No extra telemetry data.',
              style: TextStyle(color: Colors.white24))
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: observations.entries.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.key.toUpperCase(),
                      style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${e.value}',
                      style: const TextStyle(
                          color: AppTheme.accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 16),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildStrategicActionCard(Map<String, dynamic> report) {
    final hasStrategy = (widget.strategicMatch?.strategyText ?? '').isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.accent.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.hub_rounded, color: AppTheme.accent, size: 16),
              SizedBox(width: 8),
              Text(
                'STRATEGIC PLAN',
                style: TextStyle(color: AppTheme.accent, fontWeight: FontWeight.w800, letterSpacing: 1.2, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_matching)
            const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accent))
          else if (hasStrategy)
            SelectableText(
              widget.strategicMatch!.strategyText,
              style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13, height: 1.5),
            )
          else
            const Text(
              'Run AI Strategy to generate a deployment plan and match field volunteers.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.5),
            ),
          if (_matchError != null) ...[
            const SizedBox(height: 8),
            Text(
              _matchError!,
              style: const TextStyle(color: AppTheme.urgent, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ],
          if (hasStrategy && widget.strategicMatch!.volunteers.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.strategicMatch!.volunteers.map((v) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${v.name} (${v.distanceKm.toStringAsFixed(1)}km)',
                    style: const TextStyle(color: AppTheme.textPrimary, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
