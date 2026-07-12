import 'package:flutter/material.dart';

import '../../core/models/ai_client_flow_models.dart';

/// Callbacks emitted by [ThresholdHandler] based on the confidence level.
///
/// - [onDirectStart]: confidence > 0.75 — auto-starts with the top suggestion.
/// - [onSelectSuggestion]: confidence 0.4–0.75 — user picks from ranked cards.
/// - [onOpenCatalog]: confidence < 0.4 — no match, navigates to catalog.
/// - [onRefineQuery]: confidence < 0.4 — user wants to refine their query text.
typedef OnDirectStart = void Function(AiPolicySuggestion suggestion);
typedef OnSelectSuggestion = void Function(AiPolicySuggestion suggestion);
typedef OnOpenCatalog = VoidCallback;
typedef OnRefineQuery = VoidCallback;

/// Routes the classifier result based on confidence thresholds.
///
/// | Confidence | Behavior |
/// |------------|----------|
/// | > 0.75     | "Iniciar directo" — auto-selects top policy |
/// | 0.4–0.75   | Ranked suggestion cards with confidence % and reason |
/// | < 0.4      | Catalog link + refine prompt (exact PRD copy) |
class ThresholdHandler extends StatelessWidget {
  const ThresholdHandler({
    super.key,
    required this.confidence,
    required this.suggestions,
    this.onDirectStart,
    this.onSelectSuggestion,
    this.onOpenCatalog,
    this.onRefineQuery,
  });

  /// The overall classifier confidence (0.0 to 1.0). Typically the top suggestion's score.
  final double confidence;

  /// Ranked policy suggestions from the classifier.
  final List<AiPolicySuggestion> suggestions;

  /// Called when confidence > 0.75 with the top suggestion.
  final OnDirectStart? onDirectStart;

  /// Called when the user taps a suggestion card (0.4–0.75 band).
  final OnSelectSuggestion? onSelectSuggestion;

  /// Called when the user taps the "Ver catálogo completo" link (< 0.4 band).
  final OnOpenCatalog? onOpenCatalog;

  /// Called when the user wants to refine their query (< 0.4 band).
  final OnRefineQuery? onRefineQuery;

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) {
      return _buildNoMatch(context);
    }

    if (confidence > 0.75) {
      return _buildDirectStart(context);
    }

    if (confidence >= 0.4) {
      return _buildRankedSuggestions(context);
    }

    return _buildCatalogRefine(context);
  }

  /// > 0.75: Single "Iniciar directo" button that auto-selects the top policy.
  Widget _buildDirectStart(BuildContext context) {
    final top = suggestions.first;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF059669), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      top.policyName,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${(top.confidence * 100).round()}% de coincidencia',
                      style: const TextStyle(color: Color(0xFF065F46), fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => onDirectStart?.call(top),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Iniciar directo'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 0.4–0.75: Ranked suggestion cards with confidence % and reason.
  Widget _buildRankedSuggestions(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFD97706), size: 20),
            const SizedBox(width: 8),
            Text(
              'Sugerencias (${suggestions.length})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...suggestions.map((item) => _SuggestionCard(
              suggestion: item,
              onTap: () => onSelectSuggestion?.call(item),
            )),
      ],
    );
  }

  /// < 0.4: No match found — catalog link + refine query prompt (exact PRD copy).
  Widget _buildCatalogRefine(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.search_off_rounded, color: Color(0xFF92400E), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No encontramos un trámite que coincida.',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Detalla más tu necesidad o revisa el catálogo completo.',
            style: TextStyle(color: Color(0xFF78350F), height: 1.4),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRefineQuery,
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Detallar más'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF92400E),
                    side: const BorderSide(color: Color(0xFFFBBF24)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onOpenCatalog,
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: const Text('Ver catálogo'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF92400E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Fallback when suggestions are empty (treated as < 0.4 band).
  Widget _buildNoMatch(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.search_off_rounded, color: Color(0xFF92400E), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No encontramos un trámite que coincida.',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Detalla más tu necesidad o revisa el catálogo completo.',
            style: TextStyle(color: Color(0xFF78350F), height: 1.4),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRefineQuery,
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Detallar más'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF92400E),
                    side: const BorderSide(color: Color(0xFFFBBF24)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onOpenCatalog,
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: const Text('Ver catálogo'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF92400E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A tappable suggestion card showing policy name, confidence %, reason, and metadata pills.
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.suggestion, required this.onTap});

  final AiPolicySuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFDCE4F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      suggestion.policyName,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE9FE),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${(suggestion.confidence * 100).round()}%',
                      style: const TextStyle(
                        color: Color(0xFF6D28D9),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              if (suggestion.reason.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  suggestion.reason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF475569)),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (suggestion.category.isNotEmpty)
                    _Pill(label: suggestion.category),
                  _Pill(label: '${suggestion.stepsCount} pasos'),
                  if (suggestion.targetDepartmentName != null)
                    _Pill(label: suggestion.targetDepartmentName!),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}
