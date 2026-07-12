import 'package:flutter/material.dart';

import '../../core/models/auth_models.dart';
import '../../core/models/policy_models.dart';
import '../../core/offline/offline_store.dart';
import '../../core/offline/sync_queue.dart';
import '../../core/services/workflow_service.dart';
import '../widgets/creation_confirmation_sheet.dart';

class PolicyCatalogScreen extends StatefulWidget {
  const PolicyCatalogScreen({
    super.key,
    required this.session,
    required this.isOnline,
    this.syncQueue,
    this.onSyncEnqueued,
    this.workflowService,
  });

  final MobileSession session;
  final bool isOnline;
  final SyncQueue? syncQueue;
  final VoidCallback? onSyncEnqueued;
  final WorkflowService? workflowService;

  @override
  State<PolicyCatalogScreen> createState() => _PolicyCatalogScreenState();
}

class _PolicyCatalogScreenState extends State<PolicyCatalogScreen> {
  late final _workflowService = widget.workflowService ?? WorkflowService();
  List<PolicySummary> _policies = const [];
  bool _loading = true;
  bool _stale = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _loading = true;
      _error = null;
      _stale = false;
    });

    // If offline, skip the network call entirely and go straight to cache.
    if (!widget.isOnline) {
      _loadFromCache();
      return;
    }

    try {
      final catalog = await _workflowService.fetchCatalog(
        widget.session.accessToken,
      );
      if (!mounted) return;

      // Persist successful catalog responses (best-effort, non-blocking).
      OfflineStore.savePolicies(catalog).catchError((_) {});

      setState(() {
        _policies = catalog;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      _loadFromCache();
    }
  }

  void _loadFromCache() {
    try {
      final cached = OfflineStore.getCachedPolicies();
      if (cached != null && cached.isNotEmpty) {
        setState(() {
          _policies = cached;
          _loading = false;
          _stale = true;
        });
        return;
      }
    } catch (_) {
      // Hive may not be initialized.
    }
    setState(() {
      _error = 'No se pudo cargar el catálogo de políticas.';
      _loading = false;
    });
  }

  Future<void> _startProcedure(PolicySummary policy) async {
    final isOnline = widget.isOnline;

    if (isOnline) {
      // Online — start immediately.
      _showCreatingSnackBar();
      try {
        final result = await _workflowService.startWorkflow(
          widget.session.accessToken,
          policyId: policy.id,
          subject: policy.name,
          summary: 'Iniciado desde catálogo móvil',
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        await CreationConfirmationSheet.show(
          context,
          caseCode: result.instance.caseCode,
          status: result.instance.status,
          nextStep: result.firstTask.nextAction.isNotEmpty
              ? result.firstTask.nextAction
              : 'Tu trámite fue creado. Seguí el avance desde Mis Trámites.',
        );
      } on WorkflowException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        _showError(e.message);
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        _showError('No se pudo crear el trámite. Reintentá en unos segundos.');
      }
    } else {
      // Offline — queue the procedure.
      final queue = widget.syncQueue ?? SyncQueue();
      await queue.enqueue('create_procedure', {
        'policy_id': policy.id,
        'subject': policy.name,
        'summary': 'Iniciado desde catálogo móvil',
        'cached_policy_version': policy.publishedAt?.toIso8601String(),
      });
      widget.onSyncEnqueued?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sin conexión. El trámite se creará cuando vuelvas a estar online.'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  void _showCreatingSnackBar() {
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
            Text('Creando trámite...'),
          ],
        ),
        duration: Duration(seconds: 30),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catálogo de trámites'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _loadCatalog,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48, color: Color(0xFF94A3B8)),
              const SizedBox(height: 16),
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF475569))),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadCatalog,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (_policies.isEmpty) {
      return const Center(
        child: Text('No hay trámites publicados todavía.', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCatalog,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: _policies.length + (_stale ? 1 : 0),
        itemBuilder: (context, index) {
          if (_stale && index == 0) {
            return const _StaleIndicator();
          }
          final policyIndex = _stale ? index - 1 : index;
          return _PolicyCard(
            policy: _policies[policyIndex],
            onTap: () => _startProcedure(_policies[policyIndex]),
          );
        },
      ),
    );
  }
}

class _StaleIndicator extends StatelessWidget {
  const _StaleIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: Color(0xFF92400E)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Mostrando datos en caché. Puede que el catálogo no esté actualizado.',
              style: TextStyle(color: Color(0xFF92400E), fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({required this.policy, required this.onTap});

  final PolicySummary policy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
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
                      policy.name,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                ],
              ),
              if (policy.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  policy.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF475569), height: 1.4),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (policy.category.isNotEmpty) _Pill(label: policy.category),
                  _Pill(label: '${policy.stepsCount} pasos'),
                  _Pill(label: '${policy.formsCount} forms'),
                  if (policy.targetDepartmentName != null) _Pill(label: policy.targetDepartmentName!),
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
