import 'dart:async';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as speech;

import '../../core/config/app_config.dart';
import '../../core/models/ai_client_flow_models.dart';
import '../../core/models/document_models.dart';
import '../../core/services/document_service.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/models/auth_models.dart';
import '../widgets/document_upload_sheet.dart';
import '../widgets/task_stepper.dart';
import '../view_models/home_view_model.dart';
import '../widgets/threshold_handler.dart';
import 'policy_catalog_screen.dart';

String _fieldHint(Map<String, dynamic> field) {
  final label = ((field['label'] ?? field['name'] ?? '') as String)
      .toLowerCase();
  if (label.contains('dni') ||
      label.contains('documento') ||
      label.contains('identidad')) {
    return 'Ej: 12345678';
  }
  if (label.contains('solicitante') || label.contains('nombre')) {
    return 'Tu nombre completo';
  }
  if (label.contains('equipo') || label.contains('bien')) {
    return 'Ej: Laptop, impresora, monitor...';
  }
  if (label.contains('justific') ||
      label.contains('motivo') ||
      label.contains('detalle')) {
    return 'Describe brevemente por qué necesitas este trámite';
  }
  if (label.contains('monto')) {
    return 'Ej: 1500';
  }
  return 'Opcional';
}

String _fieldLabel(Map<String, dynamic> field) {
  final label = (field['label'] ?? '').toString().trim();
  if (label.isNotEmpty) return label;
  final name = (field['name'] ?? '').toString().trim();
  if (name.isEmpty) return 'Campo';
  return name.replaceAll('_', ' ');
}

List<String> _fieldOptions(Map<String, dynamic> field) {
  final raw = field['options'];
  if (raw is! List) return const [];
  final options = <String>[];
  for (final item in raw) {
    if (item is String && item.trim().isNotEmpty) {
      options.add(item.trim());
    }
  }
  return options;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.session,
    required this.viewModel,
    required this.onLogout,
    this.onSyncEnqueued,
  });

  final MobileSession session;
  final HomeViewModel viewModel;
  final VoidCallback onLogout;
  final VoidCallback? onSyncEnqueued;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _requestController = TextEditingController();
  final _speech = speech.SpeechToText();
  StreamSubscription<PushNotificationEvent>? _pushSubscription;
  bool _listening = false;
  bool _speechReady = false;
  String? _voiceError;
  int _lastErrorSequence = 0;

  @override
  void dispose() {
    _pushSubscription?.cancel();
    widget.viewModel.removeListener(_handleViewModelUpdate);
    _requestController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _pushSubscription = PushNotificationService.events.listen(_handlePushEvent);
    _lastErrorSequence = widget.viewModel.errorSequence;
    widget.viewModel.addListener(_handleViewModelUpdate);
  }

  void _handleViewModelUpdate() {
    final viewModel = widget.viewModel;
    if (!mounted || viewModel.errorSequence <= _lastErrorSequence) return;
    _lastErrorSequence = viewModel.errorSequence;
    final message = viewModel.transientError;
    if (message == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    });
  }

  void _handlePushEvent(PushNotificationEvent event) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${event.title}: ${event.body}')));
    if (event.instanceId != null) {
      widget.viewModel.loadDetail(event.instanceId!);
      widget.viewModel.loadCases();
    }
  }

  Future<void> _openDocument(MobileDocument document) async {
    try {
      final file = await widget.viewModel.downloadDocument(document);
      await OpenFilex.open(file.path);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el documento')),
      );
    }
  }

  Future<void> _attachDocument() async {
    final file = await DocumentUploadSheet.show(context);
    if (file == null || !mounted) return;

    final validationError = DocumentService.validateFile(file);
    if (validationError != null) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(validationError)));
      }
      return;
    }

    final instanceId = widget.viewModel.selectedCaseId;
    if (instanceId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Seleccioná un trámite primero')),
        );
      }
      return;
    }

    // Show uploading indicator
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 12),
              Text('Subiendo documento...'),
            ],
          ),
          duration: Duration(seconds: 30),
        ),
      );
    }

    try {
      final uploadError = await widget.viewModel.uploadDocument(
        instanceId,
        file,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (uploadError != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(uploadError)));
        return;
      }
      if (widget.viewModel.lastUploadWasQueued) {
        widget.onSyncEnqueued?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Sin conexión. El documento se subirá cuando vuelvas a estar online.',
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Documento subido correctamente')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al subir el documento')),
      );
    }
  }

  Future<void> _toggleVoice() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    final permission = await Permission.microphone.request();
    if (!permission.isGranted) {
      setState(() => _voiceError = 'Permiso de microfono denegado');
      return;
    }
    _speechReady = _speechReady || await _speech.initialize();
    if (!_speechReady) {
      setState(() => _voiceError = 'No se pudo iniciar reconocimiento de voz');
      return;
    }
    setState(() {
      _voiceError = null;
      _listening = true;
    });
    await _speech.listen(
      listenOptions: speech.SpeechListenOptions(
        partialResults: true,
        localeId: 'es_ES',
      ),
      onResult: (result) {
        setState(() => _requestController.text = result.recognizedWords);
        if (result.finalResult) setState(() => _listening = false);
      },
    );
  }

  Future<void> _showSuggestionPreview(AiPolicySuggestion suggestion) async {
    final text = _requestController.text.trim();
    final preview = await widget.viewModel.previewPolicy(suggestion, text);
    if (!mounted) return;
    if (preview != null) await _showPreviewSheet(preview);
  }

  Future<void> _showPreviewSheet(ClientFlowPreview preview) async {
    final controllers = <String, TextEditingController>{};
    final checkboxValues = <String, bool>{};
    final choiceValues = <String, String>{};
    for (final field in preview.fields) {
      final name = (field['name'] ?? '').toString();
      if (name.isEmpty) continue;
      final type = (field['type'] ?? 'text').toString();
      if (type == 'checkbox') {
        final suggested = preview.suggestions[name];
        checkboxValues[name] = suggested is bool ? suggested : false;
        continue;
      }
      if (type == 'select' || type == 'radio') {
        final options = _fieldOptions(field);
        if (options.isEmpty) continue;
        final suggested = preview.suggestions[name]?.toString();
        choiceValues[name] = options.contains(suggested)
            ? suggested!
            : options.first;
        continue;
      }
      final suggested = preview.suggestions[name];
      controllers[name] = TextEditingController(
        text: suggested == null ? '' : '$suggested',
      );
    }
    var creating = false;
    final homeContext = context;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            Future<void> createCase() async {
              if (creating) return;
              setSheetState(() => creating = true);
              final prefill = <String, dynamic>{
                for (final entry in controllers.entries)
                  entry.key: entry.value.text,
                for (final entry in checkboxValues.entries)
                  entry.key: entry.value,
                for (final entry in choiceValues.entries)
                  entry.key: entry.value,
              };
              try {
                final result = await widget.viewModel.createCase(
                  preview,
                  prefill,
                );
                if (!mounted) return;
                if (result == null) {
                  if (sheetContext.mounted) {
                    setSheetState(() => creating = false);
                  }
                  return;
                }
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
                if (!homeContext.mounted) return;
                ScaffoldMessenger.of(homeContext).showSnackBar(
                  SnackBar(
                    content: Text('Trámite ${result.instance.caseCode} creado'),
                  ),
                );
              } catch (_) {
                if (sheetContext.mounted) {
                  setSheetState(() => creating = false);
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Revisar datos',
                      style: Theme.of(sheetContext).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      preview.policyName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    if (preview.category.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          preview.category,
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (preview.description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          preview.description,
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            height: 1.4,
                          ),
                        ),
                      ),
                    if (preview.originalText.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tu solicitud',
                              style: TextStyle(
                                color: Color(0xFF1D4ED8),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              preview.originalText,
                              style: const TextStyle(
                                color: Color(0xFF334155),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (controllers.isNotEmpty ||
                        checkboxValues.isNotEmpty ||
                        choiceValues.isNotEmpty)
                      const Text(
                        'Completa o corrige los datos del formulario:',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 10),
                    if (controllers.isEmpty &&
                        checkboxValues.isEmpty &&
                        choiceValues.isEmpty)
                      const Text(
                        'Esta política no tiene formulario inicial. Puedes crear el trámite directo.',
                      )
                    else
                      ...preview.fields.map((field) {
                        final name = (field['name'] ?? '').toString();
                        final type = (field['type'] ?? 'text').toString();
                        if (type == 'checkbox') {
                          if (!checkboxValues.containsKey(name)) {
                            return const SizedBox.shrink();
                          }
                          return SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_fieldLabel(field)),
                            subtitle: const Text(
                              'Marca solo si aplica a tu caso',
                            ),
                            value: checkboxValues[name] ?? false,
                            onChanged: (value) => setSheetState(
                              () => checkboxValues[name] = value,
                            ),
                          );
                        }
                        if ((type == 'select' || type == 'radio') &&
                            choiceValues.containsKey(name)) {
                          final options = _fieldOptions(field);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: DropdownButtonFormField<String>(
                              initialValue: choiceValues[name],
                              decoration: InputDecoration(
                                labelText: _fieldLabel(field),
                                border: const OutlineInputBorder(),
                              ),
                              items: options
                                  .map(
                                    (option) => DropdownMenuItem<String>(
                                      value: option,
                                      child: Text(option),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setSheetState(() => choiceValues[name] = value);
                              },
                            ),
                          );
                        }
                        if (!controllers.containsKey(name)) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TextField(
                            controller: controllers[name],
                            minLines: type == 'textarea' ? 3 : 1,
                            maxLines: type == 'textarea' ? 5 : 1,
                            decoration: InputDecoration(
                              labelText: _fieldLabel(field),
                              hintText: _fieldHint(field),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        );
                      }),
                    FilledButton.icon(
                      onPressed: creating ? null : createCase,
                      icon: creating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_arrow_rounded),
                      label: const Text('Crear trámite'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final theme = Theme.of(context);
        final user = widget.session.user;
        final viewModel = widget.viewModel;
        return Scaffold(
          appBar: AppBar(
            title: const Text('SW1 Mobile'),
            actions: [
              IconButton(
                onPressed: viewModel.loadCases,
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh_rounded),
              ),
              IconButton(
                onPressed: widget.onLogout,
                tooltip: 'Cerrar sesión',
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: viewModel.loadCases,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Seguimiento móvil completo',
                        style: TextStyle(
                          color: Color(0xFF93C5FD),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Bienvenido, ${user.fullName}',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Rol: ${user.roleName} · ${user.departmentName ?? 'Sin departamento'}\nAPI: ${AppConfig.apiUrl}',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: const Color(0xFFE2E8F0),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _CatalogCard(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PolicyCatalogScreen(
                          session: widget.session,
                          isOnline: viewModel.isOnline,
                          syncQueue: viewModel.syncQueue,
                          onSyncEnqueued: widget.onSyncEnqueued,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _AssistantCard(
                  controller: _requestController,
                  classifying: viewModel.classifying,
                  listening: _listening,
                  error: _voiceError ?? viewModel.assistantError,
                  suggestions: viewModel.suggestions,
                  confidence: viewModel.suggestions.isNotEmpty
                      ? viewModel.suggestions.first.confidence
                      : 0.0,
                  onClassify: () =>
                      viewModel.classifyRequest(_requestController.text.trim()),
                  onVoice: _toggleVoice,
                  onSelectSuggestion: _showSuggestionPreview,
                  onDirectStart: _showSuggestionPreview,
                  onOpenCatalog: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PolicyCatalogScreen(
                          session: widget.session,
                          isOnline: viewModel.isOnline,
                          syncQueue: viewModel.syncQueue,
                          onSyncEnqueued: widget.onSyncEnqueued,
                        ),
                      ),
                    );
                  },
                  onRefineQuery: () =>
                      _requestController.clear(),
                ),
                const SizedBox(height: 18),
                const SizedBox(height: 12),
                Text(
                  'Mis trámites',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                if (viewModel.loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (viewModel.cases.isEmpty)
                  _InfoCard(
                    icon: Icons.folder_open_outlined,
                    title: 'Sin trámites',
                    content:
                        'No hay trámites visibles para este usuario todavía.',
                  )
                else ...[
                  ...viewModel.cases.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => viewModel.loadDetail(item.id),
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: viewModel.selectedCaseId == item.id
                                ? const Color(0xFFEFF6FF)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: viewModel.selectedCaseId == item.id
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFFDCE4F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.caseCode,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  _Pill(label: item.status),
                                  const SizedBox(width: 8),
                                  _Pill(label: 'Riesgo ${item.riskLevel}'),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.policyName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.currentTaskName ?? 'Sin tarea actual',
                                style: const TextStyle(
                                  color: Color(0xFF475569),
                                ),
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: item.progress / 100,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${item.progress}% · ${item.currentDepartmentName ?? 'Sin departamento'}',
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              if (item.anomalyFlags.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Anomalías: ${item.anomalyFlags.join(', ')}',
                                  style: const TextStyle(
                                    color: Color(0xFF92400E),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Detalle del trámite',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (viewModel.loadingDetail)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (viewModel.selectedDetail != null)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x14111C2D),
                            blurRadius: 24,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            viewModel.selectedDetail!.instance.policyName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            viewModel.selectedDetail!.instance.summary.isEmpty
                                ? 'Sin resumen adicional'
                                : viewModel.selectedDetail!.instance.summary,
                            style: const TextStyle(color: Color(0xFF475569)),
                          ),
                          const SizedBox(height: 16),
                          TaskStepper(tasks: viewModel.selectedDetail!.tasks),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  _DocumentsCard(
                    documents: viewModel.documents,
                    loading: viewModel.loadingDocuments,
                    canRead:
                        widget.session.user.hasPermission('documents:read') ||
                        widget.session.user.hasPermission('*'),
                    onOpen: _openDocument,
                    onAttach: _attachDocument,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

}

class _AssistantCard extends StatelessWidget {
  const _AssistantCard({
    required this.controller,
    required this.classifying,
    required this.listening,
    required this.error,
    required this.suggestions,
    required this.confidence,
    required this.onClassify,
    required this.onVoice,
    required this.onSelectSuggestion,
    this.onDirectStart,
    this.onOpenCatalog,
    this.onRefineQuery,
  });

  final TextEditingController controller;
  final bool classifying;
  final bool listening;
  final String? error;
  final List<AiPolicySuggestion> suggestions;
  final double confidence;
  final VoidCallback onClassify;
  final VoidCallback onVoice;
  final ValueChanged<AiPolicySuggestion> onSelectSuggestion;
  final ValueChanged<AiPolicySuggestion>? onDirectStart;
  final VoidCallback? onOpenCatalog;
  final VoidCallback? onRefineQuery;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14111C2D),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Color(0xFF1D4ED8)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Asistente inteligente',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            minLines: 3,
            maxLines: 5,
            decoration: InputDecoration(
              hintText:
                  'Ej: Necesito solicitar vacaciones desde el 20/12/2026 hasta el 05/01/2027',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: classifying ? null : onClassify,
                icon: classifying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search_rounded),
                label: const Text('Buscar trámite'),
              ),
              IconButton.filledTonal(
                onPressed: onVoice,
                tooltip: listening ? 'Detener voz' : 'Hablar',
                icon: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded),
              ),
              if (listening)
                const Text(
                  'Escuchando...',
                  style: TextStyle(
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              style: const TextStyle(
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 14),
            ThresholdHandler(
              confidence: confidence,
              suggestions: suggestions,
              onDirectStart: onDirectStart,
              onSelectSuggestion: onSelectSuggestion,
              onOpenCatalog: onOpenCatalog,
              onRefineQuery: onRefineQuery,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.content,
  });

  final IconData icon;
  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14111C2D),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: const Color(0xFF1D4ED8)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  content,
                  style: const TextStyle(
                    color: Color(0xFF475569),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentsCard extends StatelessWidget {
  const _DocumentsCard({
    required this.documents,
    required this.loading,
    required this.canRead,
    required this.onOpen,
    required this.onAttach,
  });

  final List<MobileDocument> documents;
  final bool loading;
  final bool canRead;
  final ValueChanged<MobileDocument> onOpen;
  final VoidCallback onAttach;

  @override
  Widget build(BuildContext context) {
    if (!canRead) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14111C2D),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Repositorio documental',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onAttach,
                icon: const Icon(Icons.attach_file_rounded, size: 18),
                label: const Text('Adjuntar'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (loading)
            const LinearProgressIndicator()
          else if (documents.isEmpty)
            const Text(
              'Sin documentos cacheados para este trámite.',
              style: TextStyle(color: Color(0xFF64748B)),
            )
          else
            ...documents.map(
              (document) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text(document.fileName),
                subtitle: Text(
                  'v${document.version} · ${document.uploadedByName}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.open_in_new),
                  onPressed: () => onOpen(document),
                ),
              ),
            ),
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFDCE4F0)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                color: Color(0xFF1D4ED8),
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Explorar catálogo de trámites',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Ver todos los trámites disponibles e iniciar uno nuevo',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}
