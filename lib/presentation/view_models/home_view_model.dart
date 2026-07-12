import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:flutter/foundation.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/models/ai_client_flow_models.dart';
import '../../core/models/document_models.dart';
import '../../core/models/workflow_models.dart';
import '../../core/offline/sync_queue.dart';
import '../../core/services/ai_client_flow_service.dart';
import '../../core/services/document_service.dart';
import '../../core/services/workflow_service.dart';

/// ViewModel for the HomeScreen.
///
/// Manages UI state: cases list, classification, document uploads, online
/// status, and pending sync count. Injects services via constructor for
/// testability.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required String accessToken,
    WorkflowService? workflowService,
    AiClientFlowService? aiService,
    DocumentService? documentService,
    ConnectivityService? connectivityService,
    SyncQueue? syncQueue,
    bool isOnline = true,
  }) : _accessToken = accessToken,
       _workflowService = workflowService ?? WorkflowService(),
       _aiService = aiService ?? AiClientFlowService(),
       _documentService = documentService ?? DocumentService(),
       _connectivityService = connectivityService,
       _syncQueue = syncQueue;

  final String _accessToken;
  final WorkflowService _workflowService;
  final AiClientFlowService _aiService;
  final DocumentService _documentService;
  final ConnectivityService? _connectivityService;
  final SyncQueue? _syncQueue;

  // ── Connectivity subscription ────────────────────────────────────────────
  StreamSubscription<bool>? _connectivitySub;

  // ── Cases ────────────────────────────────────────────────────────────────
  List<WorkflowCaseSummary> _cases = const [];
  List<WorkflowCaseSummary> get cases => _cases;

  // ── Suggestions ──────────────────────────────────────────────────────────
  List<AiPolicySuggestion> _suggestions = const [];
  List<AiPolicySuggestion> get suggestions => _suggestions;

  // ── Documents ────────────────────────────────────────────────────────────
  List<MobileDocument> _documents = const [];
  List<MobileDocument> get documents => _documents;

  // ── Selected case ────────────────────────────────────────────────────────
  WorkflowCaseDetail? _selectedDetail;
  WorkflowCaseDetail? get selectedDetail => _selectedDetail;

  String? _selectedCaseId;
  String? get selectedCaseId => _selectedCaseId;

  // ── Loading / Error ──────────────────────────────────────────────────────
  bool _loading = true;
  bool get loading => _loading;

  bool _loadingDetail = false;
  bool get loadingDetail => _loadingDetail;

  bool _classifying = false;
  bool get classifying => _classifying;

  bool _loadingDocuments = false;
  bool get loadingDocuments => _loadingDocuments;

  String? _error;
  String? get error => _error;

  int _errorSequence = 0;
  int get errorSequence => _errorSequence;

  String? _transientError;
  String? get transientError => _transientError;

  String? _assistantError;
  String? get assistantError => _assistantError;

  // ── Online / Sync ────────────────────────────────────────────────────────
  bool _isOnline = true;
  bool get isOnline => _isOnline;

  int _pendingSyncCount = 0;
  int get pendingSyncCount => _pendingSyncCount;

  bool _lastUploadWasQueued = false;
  bool get lastUploadWasQueued => _lastUploadWasQueued;

  SyncQueue? get syncQueue => _syncQueue;

  // ── Lifecycle ────────────────────────────────────────────────────────────

  /// Start listening to connectivity changes and load initial data.
  Future<void> init() async {
    if (_connectivityService != null) {
      _isOnline = await _connectivityService.isOnline();
      _connectivitySub = _connectivityService.isOnlineStream.listen((online) {
        _isOnline = online;
        notifyListeners();
      });
    }
    _pendingSyncCount = _syncQueue?.pendingCount() ?? 0;
    await loadCases();
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  // ── Cases ────────────────────────────────────────────────────────────────

  /// Fetches the current user's workflow cases.
  Future<void> loadCases() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _cases = await _workflowService.fetchMyCases(_accessToken);
      _selectedCaseId = _cases.isNotEmpty
          ? (_selectedCaseId ?? _cases.first.id)
          : null;
      _loading = false;
      notifyListeners();

      if (_selectedCaseId != null) {
        await loadDetail(_selectedCaseId!);
      }
    } on WorkflowException catch (e) {
      _setError(e.message);
      _loading = false;
      notifyListeners();
    } catch (_) {
      _setError('Error de conexión con workflow');
      _loading = false;
      notifyListeners();
    }
  }

  // ── Detail ───────────────────────────────────────────────────────────────

  /// Fetches the detail (tasks) for a specific case.
  Future<void> loadDetail(String caseId) async {
    _selectedCaseId = caseId;
    _loadingDetail = true;
    _error = null;
    notifyListeners();

    try {
      _selectedDetail = await _workflowService.fetchCaseDetail(
        _accessToken,
        caseId,
      );
      _loadingDetail = false;
      notifyListeners();

      await loadDocuments(caseId);
    } on WorkflowException catch (e) {
      _setError(e.message);
      _loadingDetail = false;
      notifyListeners();
    } catch (_) {
      _setError('Error al cargar el detalle del trámite');
      _loadingDetail = false;
      notifyListeners();
    }
  }

  // ── Documents ────────────────────────────────────────────────────────────

  /// Fetches documents for a case.
  Future<void> loadDocuments(String caseId) async {
    _loadingDocuments = true;
    notifyListeners();
    try {
      _documents = await _documentService.fetchInstanceDocuments(
        _accessToken,
        caseId,
      );
    } catch (_) {
      // Silently ignore — documents are secondary.
    } finally {
      _loadingDocuments = false;
      notifyListeners();
    }
  }

  /// Uploads a document to the selected case. Falls back to offline queue.
  ///
  /// Returns `null` on success, or an error message string on failure.
  Future<String?> uploadDocument(
    String instanceId,
    File file, {
    String? name,
    String? comment,
  }) async {
    final fileName = name ?? file.path.split(Platform.pathSeparator).last;
    try {
      _lastUploadWasQueued = false;
      await _documentService.uploadDocument(
        _accessToken,
        instanceId,
        file,
        name: fileName,
        comment: comment,
      );
      await loadDocuments(instanceId);
      return null; // success
    } on SocketException {
      // Offline — enqueue for later sync
      await _documentService.enqueueUpload(
        instanceId,
        file.path,
        fileName,
        comment ?? '',
      );
      _pendingSyncCount = _syncQueue?.pendingCount() ?? (_pendingSyncCount + 1);
      _lastUploadWasQueued = true;
      notifyListeners();
      return null; // queued — not a failure from user's perspective
    } on http.ClientException {
      // DNS / connection refused / timeout — also queue for later sync
      await _documentService.enqueueUpload(
        instanceId,
        file.path,
        fileName,
        comment ?? '',
      );
      _pendingSyncCount = _syncQueue?.pendingCount() ?? (_pendingSyncCount + 1);
      _lastUploadWasQueued = true;
      notifyListeners();
      return null; // queued
    } catch (_) {
      return 'Error al subir el documento';
    }
  }

  // ── Classification ───────────────────────────────────────────────────────

  /// Classifies a natural-language request and returns the top confidence.
  ///
  /// After the call, [suggestions] and [assistantError] are updated.
  /// Returns the top confidence value (for threshold routing),
  /// or -1.0 if classification failed.
  Future<double> classifyRequest(String text) async {
    if (text.trim().length < 3 || _classifying) return -1.0;

    _classifying = true;
    _assistantError = null;
    _suggestions = const [];
    notifyListeners();

    try {
      _suggestions = await _aiService.classifyRequest(_accessToken, text);
      _classifying = false;

      if (_suggestions.isEmpty) {
        _assistantError =
            'No encontramos un trámite que coincida. Detalla más tu necesidad o revisa el catálogo completo.';
        notifyListeners();
        return -1.0;
      }

      notifyListeners();
      return _suggestions.first.confidence;
    } on AiClientFlowException catch (e) {
      _assistantError = e.message;
      _classifying = false;
      notifyListeners();
      return -1.0;
    } catch (_) {
      _assistantError = 'Error al consultar el asistente';
      _classifying = false;
      notifyListeners();
      return -1.0;
    }
  }

  /// Clears the classification results (suggestions and error).
  void clearClassification() {
    _suggestions = const [];
    _assistantError = null;
    notifyListeners();
  }

  /// Prepares a selected AI suggestion for user review.
  Future<ClientFlowPreview?> previewPolicy(
    AiPolicySuggestion suggestion,
    String text,
  ) async {
    try {
      return await _aiService.previewPolicy(
        _accessToken,
        suggestion.policyId,
        text,
      );
    } on AiClientFlowException catch (e) {
      _assistantError = e.message;
    } catch (_) {
      _assistantError = 'Error al preparar el trámite';
    }
    notifyListeners();
    return null;
  }

  /// Starts a workflow from a reviewed preview and refreshes the selected case.
  Future<WorkflowStartResult?> createCase(
    ClientFlowPreview preview,
    Map<String, dynamic> prefill,
  ) async {
    try {
      final result = await _aiService.startWorkflow(
        _accessToken,
        preview.policyId,
        preview.originalText,
        prefill,
      );
      _selectedCaseId = result.instance.id;
      await loadCases();
      return result;
    } on AiClientFlowException catch (e) {
      _assistantError = e.message;
    } catch (_) {
      _assistantError = 'No se pudo crear el trámite';
    }
    notifyListeners();
    return null;
  }

  Future<File> downloadDocument(MobileDocument document) {
    return _documentService.downloadDocument(_accessToken, document);
  }

  /// Updates the pending sync count (e.g., after the sync worker runs).
  void refreshPendingCount() {
    _pendingSyncCount = _syncQueue?.pendingCount() ?? 0;
    notifyListeners();
  }

  /// Manual override for online status (used when no ConnectivityService is available).
  set isOnlineOverride(bool value) {
    _isOnline = value;
    notifyListeners();
  }

  void _setError(String message) {
    _error = message;
    _transientError = message;
    _errorSequence++;
  }
}
