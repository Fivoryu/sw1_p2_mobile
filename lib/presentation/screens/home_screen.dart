import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as speech;

import '../../core/config/app_config.dart';
import '../../core/models/ai_client_flow_models.dart';
import '../../core/models/audit_models.dart';
import '../../core/models/document_models.dart';
import '../../core/models/report_models.dart';
import '../../core/models/workflow_models.dart';
import '../../core/services/audit_service.dart';
import '../../core/services/ai_client_flow_service.dart';
import '../../core/services/document_service.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/models/auth_models.dart';
import '../../core/services/report_service.dart';
import '../../core/services/workflow_service.dart';

String _fieldHint(Map<String, dynamic> field) {
  final label = ((field['label'] ?? field['name'] ?? '') as String).toLowerCase();
  if (label.contains('dni') || label.contains('documento') || label.contains('identidad')) {
    return 'Ej: 12345678';
  }
  if (label.contains('solicitante') || label.contains('nombre')) {
    return 'Tu nombre completo';
  }
  if (label.contains('equipo') || label.contains('bien')) {
    return 'Ej: Laptop, impresora, monitor...';
  }
  if (label.contains('justific') || label.contains('motivo') || label.contains('detalle')) {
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
  const HomeScreen({super.key, required this.session, required this.onLogout});

  final MobileSession session;
  final VoidCallback onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _workflowService = WorkflowService();
  final _aiService = AiClientFlowService();
  final _documentService = DocumentService();
  final _reportService = ReportService();
  final _auditService = AuditService();
  final _requestController = TextEditingController();
  final _reportController = TextEditingController(text: 'Trámites pendientes por departamento');
  final _speech = speech.SpeechToText();
  StreamSubscription<PushNotificationEvent>? _pushSubscription;
  List<WorkflowCaseSummary> _cases = const [];
  List<AiPolicySuggestion> _suggestions = const [];
  List<MobileDocument> _documents = const [];
  List<MobileAuditEntry> _auditEntries = const [];
  WorkflowCaseDetail? _selectedDetail;
  MobileAiReport? _lastReport;
  bool _loading = true;
  bool _loadingDetail = false;
  bool _classifying = false;
  bool _loadingDocuments = false;
  bool _loadingReport = false;
  bool _loadingAudit = false;
  bool _listening = false;
  bool _speechReady = false;
  String? _error;
  String? _assistantError;
  String? _selectedCaseId;

  @override
  void dispose() {
    _pushSubscription?.cancel();
    _requestController.dispose();
    _reportController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _pushSubscription = PushNotificationService.events.listen(_handlePushEvent);
    _loadCases();
  }

  void _handlePushEvent(PushNotificationEvent event) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${event.title}: ${event.body}')));
    if (event.instanceId != null) {
      _selectedCaseId = event.instanceId;
      _loadCases();
    }
  }

  Future<void> _loadCases() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cases = await _workflowService.fetchMyCases(widget.session.accessToken);
      if (!mounted) return;
      setState(() {
        _cases = cases;
        _selectedCaseId = cases.isNotEmpty ? (_selectedCaseId ?? cases.first.id) : null;
        _loading = false;
      });
      if (_selectedCaseId != null) {
        await _loadDetail(_selectedCaseId!);
      }
    } on WorkflowException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Error de conexión con workflow';
        _loading = false;
      });
    }
  }

  Future<void> _loadDetail(String caseId) async {
    setState(() {
      _loadingDetail = true;
      _error = null;
      _selectedCaseId = caseId;
    });
    try {
      final detail = await _workflowService.fetchCaseDetail(widget.session.accessToken, caseId);
      if (!mounted) return;
      setState(() {
        _selectedDetail = detail;
        _loadingDetail = false;
      });
      await _loadDocuments(caseId);
    } on WorkflowException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loadingDetail = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Error al cargar el detalle del trámite';
        _loadingDetail = false;
      });
    }
  }

  Future<void> _loadDocuments(String caseId) async {
    setState(() => _loadingDocuments = true);
    try {
      final documents = await _documentService.fetchInstanceDocuments(widget.session.accessToken, caseId);
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _loadingDocuments = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDocuments = false);
    }
  }

  Future<void> _openDocument(MobileDocument document) async {
    try {
      final file = await _documentService.downloadDocument(widget.session.accessToken, document);
      await OpenFilex.open(file.path);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo abrir el documento')));
    }
  }

  Future<void> _generateReport() async {
    final query = _reportController.text.trim();
    if (query.length < 3 || _loadingReport) return;
    setState(() => _loadingReport = true);
    try {
      final report = await _reportService.generateTextReport(widget.session.accessToken, query);
      if (!mounted) return;
      setState(() {
        _lastReport = report;
        _loadingReport = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingReport = false);
    }
  }

  Future<void> _loadAudit() async {
    if (_loadingAudit) return;
    setState(() => _loadingAudit = true);
    try {
      final entries = await _auditService.fetchAudit(widget.session.accessToken);
      if (!mounted) return;
      setState(() {
        _auditEntries = entries;
        _loadingAudit = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingAudit = false);
    }
  }

  Future<void> _classifyRequest() async {
    final text = _requestController.text.trim();
    if (text.length < 3 || _classifying) return;
    setState(() {
      _classifying = true;
      _assistantError = null;
      _suggestions = const [];
    });
    try {
      final suggestions = await _aiService.classifyRequest(widget.session.accessToken, text);
      if (!mounted) return;
      setState(() {
        _suggestions = suggestions;
        _classifying = false;
        _assistantError = suggestions.isEmpty ? 'No encontre políticas publicadas similares.' : null;
      });
    } on AiClientFlowException catch (error) {
      if (!mounted) return;
      setState(() {
        _assistantError = error.message;
        _classifying = false;
      });
    } on Exception catch (_) {
      if (!mounted) return;
      setState(() {
        _assistantError = 'No se pudo conectar con el backend (${AppConfig.apiBaseUrl})';
        _classifying = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _assistantError = 'Error al consultar el asistente';
        _classifying = false;
      });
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
      setState(() => _assistantError = 'Permiso de microfono denegado');
      return;
    }
    _speechReady = _speechReady || await _speech.initialize();
    if (!_speechReady) {
      setState(() => _assistantError = 'No se pudo iniciar reconocimiento de voz');
      return;
    }
    setState(() {
      _assistantError = null;
      _listening = true;
    });
    await _speech.listen(
      listenOptions: speech.SpeechListenOptions(partialResults: true, localeId: 'es_ES'),
      onResult: (result) {
        setState(() => _requestController.text = result.recognizedWords);
        if (result.finalResult) setState(() => _listening = false);
      },
    );
  }

  Future<void> _openPreview(AiPolicySuggestion suggestion) async {
    final text = _requestController.text.trim();
    try {
      final preview = await _aiService.previewPolicy(widget.session.accessToken, suggestion.policyId, text);
      if (!mounted) return;
      await _showPreviewSheet(preview);
    } on AiClientFlowException catch (error) {
      if (!mounted) return;
      setState(() => _assistantError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _assistantError = 'Error al preparar el trámite');
    }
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
        choiceValues[name] = options.contains(suggested) ? suggested! : options.first;
        continue;
      }
      final suggested = preview.suggestions[name];
      controllers[name] = TextEditingController(text: suggested == null ? '' : '$suggested');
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
                for (final entry in controllers.entries) entry.key: entry.value.text,
                for (final entry in checkboxValues.entries) entry.key: entry.value,
                for (final entry in choiceValues.entries) entry.key: entry.value,
              };
              try {
                final result = await _aiService.startWorkflow(
                  widget.session.accessToken,
                  preview.policyId,
                  preview.originalText,
                  prefill,
                );
                if (!mounted) return;
                _selectedCaseId = result.instance.id;
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
                if (!homeContext.mounted) return;
                ScaffoldMessenger.of(homeContext).showSnackBar(
                  SnackBar(content: Text('Trámite ${result.instance.caseCode} creado')),
                );
                await _loadCases();
              } on AiClientFlowException catch (error) {
                if (sheetContext.mounted) {
                  setSheetState(() => creating = false);
                }
                if (mounted) setState(() => _assistantError = error.message);
              } catch (_) {
                if (sheetContext.mounted) {
                  setSheetState(() => creating = false);
                }
                if (mounted) setState(() => _assistantError = 'No se pudo crear el trámite');
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(sheetContext).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Revisar datos', style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(preview.policyName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    if (preview.category.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(preview.category, style: const TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
                      ),
                    if (preview.description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(preview.description, style: const TextStyle(color: Color(0xFF475569), height: 1.4)),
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
                            const Text('Tu solicitud', style: TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w700, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(preview.originalText, style: const TextStyle(color: Color(0xFF334155), height: 1.35)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (controllers.isNotEmpty || checkboxValues.isNotEmpty || choiceValues.isNotEmpty)
                      const Text(
                        'Completa o corrige los datos del formulario:',
                        style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                      ),
                    const SizedBox(height: 10),
                    if (controllers.isEmpty && checkboxValues.isEmpty && choiceValues.isEmpty)
                      const Text('Esta política no tiene formulario inicial. Puedes crear el trámite directo.')
                    else
                      ...preview.fields.map((field) {
                        final name = (field['name'] ?? '').toString();
                        final type = (field['type'] ?? 'text').toString();
                        if (type == 'checkbox') {
                          if (!checkboxValues.containsKey(name)) return const SizedBox.shrink();
                          return SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_fieldLabel(field)),
                            subtitle: const Text('Marca solo si aplica a tu caso'),
                            value: checkboxValues[name] ?? false,
                            onChanged: (value) => setSheetState(() => checkboxValues[name] = value),
                          );
                        }
                        if ((type == 'select' || type == 'radio') && choiceValues.containsKey(name)) {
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
                        if (!controllers.containsKey(name)) return const SizedBox.shrink();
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
                      icon: creating ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_arrow_rounded),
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
    final theme = Theme.of(context);
    final user = widget.session.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SW1 Mobile'),
        actions: [
          IconButton(onPressed: _loadCases, tooltip: 'Actualizar', icon: const Icon(Icons.refresh_rounded)),
          IconButton(onPressed: widget.onLogout, tooltip: 'Cerrar sesión', icon: const Icon(Icons.logout_rounded)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCases,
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
                  const Text('Seguimiento móvil completo', style: TextStyle(color: Color(0xFF93C5FD), fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text('Bienvenido, ${user.fullName}', style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    'Rol: ${user.roleName} · ${user.departmentName ?? 'Sin departamento'}\nAPI: ${AppConfig.apiUrl}',
                    style: theme.textTheme.bodyLarge?.copyWith(color: const Color(0xFFE2E8F0)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _AssistantCard(
              controller: _requestController,
              classifying: _classifying,
              listening: _listening,
              error: _assistantError,
              suggestions: _suggestions,
              onClassify: _classifyRequest,
              onVoice: _toggleVoice,
              onSuggestionTap: _openPreview,
            ),
            const SizedBox(height: 18),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Text('Mis trámites', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            else if (_cases.isEmpty)
              _InfoCard(icon: Icons.folder_open_outlined, title: 'Sin trámites', content: 'No hay trámites visibles para este usuario todavía.')
            else ...[
              ..._cases.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => _loadDetail(item.id),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: _selectedCaseId == item.id ? const Color(0xFFEFF6FF) : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: _selectedCaseId == item.id ? const Color(0xFF60A5FA) : const Color(0xFFDCE4F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(item.caseCode, style: const TextStyle(fontWeight: FontWeight.w700))),
                              _Pill(label: item.status),
                              const SizedBox(width: 8),
                              _Pill(label: 'Riesgo ${item.riskLevel}'),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(item.policyName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(item.currentTaskName ?? 'Sin tarea actual', style: const TextStyle(color: Color(0xFF475569))),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(value: item.progress / 100, minHeight: 8, borderRadius: BorderRadius.circular(999)),
                          const SizedBox(height: 6),
                          Text('${item.progress}% · ${item.currentDepartmentName ?? 'Sin departamento'}', style: const TextStyle(color: Color(0xFF64748B))),
                          if (item.anomalyFlags.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text('Anomalías: ${item.anomalyFlags.join(', ')}', style: const TextStyle(color: Color(0xFF92400E), fontWeight: FontWeight.w600)),
                          ]
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Detalle del trámite', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (_loadingDetail)
                const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
              else if (_selectedDetail != null)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x14111C2D), blurRadius: 24, offset: Offset(0, 10))]),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_selectedDetail!.instance.policyName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                      const SizedBox(height: 8),
                      Text(_selectedDetail!.instance.summary.isEmpty ? 'Sin resumen adicional' : _selectedDetail!.instance.summary, style: const TextStyle(color: Color(0xFF475569))),
                      const SizedBox(height: 16),
                      ..._selectedDetail!.tasks.map(
                        (task) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(task.taskName),
                          subtitle: Text('${task.departmentName ?? 'Sin departamento'} · ${task.status}'),
                          trailing: Text(_formatDate(task.createdAt)),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              _DocumentsCard(
                documents: _documents,
                loading: _loadingDocuments,
                canRead: widget.session.user.hasPermission('documents:read') || widget.session.user.hasPermission('*'),
                onOpen: _openDocument,
              ),
              if (widget.session.user.hasPermission('reports:ai') || widget.session.user.hasPermission('*')) ...[
                const SizedBox(height: 12),
                _ReportCard(
                  controller: _reportController,
                  loading: _loadingReport,
                  report: _lastReport,
                  onGenerate: _generateReport,
                ),
              ],
              if (widget.session.user.hasPermission('audit:read') || widget.session.user.hasPermission('*')) ...[
                const SizedBox(height: 12),
                _AuditCard(
                  entries: _auditEntries,
                  loading: _loadingAudit,
                  onLoad: _loadAudit,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    return '${value.day}/${value.month}/${value.year}';
  }
}

class _AssistantCard extends StatelessWidget {
  const _AssistantCard({
    required this.controller,
    required this.classifying,
    required this.listening,
    required this.error,
    required this.suggestions,
    required this.onClassify,
    required this.onVoice,
    required this.onSuggestionTap,
  });

  final TextEditingController controller;
  final bool classifying;
  final bool listening;
  final String? error;
  final List<AiPolicySuggestion> suggestions;
  final VoidCallback onClassify;
  final VoidCallback onVoice;
  final ValueChanged<AiPolicySuggestion> onSuggestionTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x14111C2D), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Color(0xFF1D4ED8)),
              const SizedBox(width: 8),
              Expanded(child: Text('Asistente inteligente', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            minLines: 3,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: 'Ej: Necesito solicitar vacaciones desde el 20/12/2026 hasta el 05/01/2027',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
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
                icon: classifying ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search_rounded),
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
                  style: TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.w600),
                ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: const TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.w600)),
          ],
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 14),
            ...suggestions.map((item) => _SuggestionCard(suggestion: item, onTap: () => onSuggestionTap(item))),
          ],
        ],
      ),
    );
  }
}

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
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDCE4F0))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(suggestion.policyName, style: const TextStyle(fontWeight: FontWeight.w800))),
                  _Pill(label: '${(suggestion.confidence * 100).round()}%'),
                ],
              ),
              const SizedBox(height: 6),
              Text(suggestion.description.isEmpty ? suggestion.reason : suggestion.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF475569))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (suggestion.category.isNotEmpty) _Pill(label: suggestion.category),
                  _Pill(label: '${suggestion.stepsCount} pasos'),
                  _Pill(label: '${suggestion.formsCount} forms'),
                  if (suggestion.targetDepartmentName != null) _Pill(label: suggestion.targetDepartmentName!),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.content});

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
        boxShadow: const [BoxShadow(color: Color(0x14111C2D), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: const Color(0xFF1D4ED8)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 6),
                Text(content, style: const TextStyle(color: Color(0xFF475569), height: 1.45)),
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
  });

  final List<MobileDocument> documents;
  final bool loading;
  final bool canRead;
  final ValueChanged<MobileDocument> onOpen;

  @override
  Widget build(BuildContext context) {
    if (!canRead) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x14111C2D), blurRadius: 24, offset: Offset(0, 10))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Repositorio documental', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (loading)
            const LinearProgressIndicator()
          else if (documents.isEmpty)
            const Text('Sin documentos cacheados para este trámite.', style: TextStyle(color: Color(0xFF64748B)))
          else
            ...documents.map(
              (document) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text(document.fileName),
                subtitle: Text('v${document.version} · ${document.uploadedByName}'),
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

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.controller,
    required this.loading,
    required this.report,
    required this.onGenerate,
  });

  final TextEditingController controller;
  final bool loading;
  final MobileAiReport? report;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x14111C2D), blurRadius: 24, offset: Offset(0, 10))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Reportes IA', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            decoration: InputDecoration(
              labelText: 'Prompt de reporte',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: loading ? null : onGenerate,
            icon: loading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_graph),
            label: const Text('Generar reporte'),
          ),
          if (report != null) ...[
            const SizedBox(height: 12),
            Text(report!.title, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(report!.summary, style: const TextStyle(color: Color(0xFF475569))),
            const SizedBox(height: 8),
            Text('${report!.rows.length} fila(s) · intérprete ${report!.interpreter}', style: const TextStyle(color: Color(0xFF64748B))),
          ],
        ],
      ),
    );
  }
}

class _AuditCard extends StatelessWidget {
  const _AuditCard({
    required this.entries,
    required this.loading,
    required this.onLoad,
  });

  final List<MobileAuditEntry> entries;
  final bool loading;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x14111C2D), blurRadius: 24, offset: Offset(0, 10))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Auditoría', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              TextButton(onPressed: loading ? null : onLoad, child: const Text('Cargar')),
            ],
          ),
          if (loading)
            const LinearProgressIndicator()
          else if (entries.isEmpty)
            const Text('Sin eventos cargados.', style: TextStyle(color: Color(0xFF64748B)))
          else
            ...entries.take(5).map(
              (entry) => ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('${entry.action} · ${entry.resource}'),
                subtitle: Text(entry.userEmail),
                trailing: Text('${entry.createdAt.day}/${entry.createdAt.month}'),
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
      decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}
