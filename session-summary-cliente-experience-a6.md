# Session Summary — Cliente/Solicitante (A6) Mobile Experience

## Goal
Completar el SDD cycle completo para el cambio Cliente/Solicitante en la app mobile Flutter, desde preflight hasta archivo.

## Instructions
- Modo interactivo, artefactos en Engram (MCP intermitente)
- PRs: preguntame antes de encadenar → chained PRs stacked-to-main
- Review budget: 400 líneas (excedido, resuelto con 4 PRs chained)
- Rol app: rechazar login si no es Cliente/Solicitante
- Subida docs: cámara primero, galería/archivo después
- Stepper: basado en tareas del workflow
- Catálogo: pantalla separada
- Conflicto offline (política desactualizada): rechazar + notificar + reabrir borrador

## Discoveries
- SyncWorker + SyncQueue existen pero nunca se llamaban — ahora tienen timer 30s
- La connectivity_service.dart existe en lib/core/connectivity/ pero no estaba cableada
- OfflineBanner widget existe pero no estaba renderizado — ahora a nivel AppShell
- Hive `clear()` + `put()` cuelga en test zones → fire-and-forget pattern mitigación
- Engram MCP tools disponibles al inicio pero se pierden mid-session

## Accomplished
- ✅ SDD Session Preflight (interactivo, engram, ask-always, 400 líneas)
- ✅ sdd-explore: mapeó mobile/ completa
- ✅ sdd-propose: alcance Fase 1 (Must) + Fase 2 (Should)
- ✅ sdd-spec: 4 dominios, 12+ escenarios
- ✅ sdd-design: 5 decisiones clave, plano de cambios
- ✅ Quality gate + 2 jueces adversariales + fixes consolidados
- ✅ sdd-tasks: 26 tareas en 6 fases
- ✅ sdd-apply × 4 PRs: Foundation, Upload+Sync, Catalog+Offline, Progress+Threshold
- ✅ sdd-verify: flutter analyze clean, 68/68 tests pass
- ✅ sdd-archive: Engram archive-report guardado

## Next Steps
- Commitear y pushear los 4 PRs a GitHub cuando quieras
- Hacer merge stacked-to-main (PR 1 → main, PR 2 → main, etc.)
- Si querés, ejecutar review formal post-apply
- Próximo cambio: lo que necesites

## Artifacts (Engram — puede necesitar restore si hubo compactación)
- sdd/cliente-experience-a6/explore (#846)
- sdd/cliente-experience-a6/proposal (#847)
- sdd/cliente-experience-a6/design (#848)
- sdd/cliente-experience-a6/spec (#849)
- sdd/cliente-experience-a6/tasks (#851)
- sdd/cliente-experience-a6/archive-report (#852)
- Local backups: mobile/sdd-cliente-experience-a6-apply-progress-pr*.md

## Relevant Files
- mobile/lib/core/services/auth_service.dart — isClienteSolicitante()
- mobile/lib/presentation/app_shell.dart — role gate, connectivity, sync timer, executors, offline banner
- mobile/lib/presentation/screens/home_screen.dart — cards removidos, adjuntar button
- mobile/lib/core/services/document_service.dart — validateFile(), uploadDocument() multipart
- mobile/lib/core/offline/sync_worker.dart — upload_document + create_procedure executors
- mobile/lib/core/offline/offline_store.dart — policies cache
- mobile/lib/presentation/widgets/document_upload_sheet.dart — camera/gallery/file
- mobile/lib/presentation/widgets/offline_banner.dart — shell-level + sync count chip
- mobile/lib/presentation/screens/policy_catalog_screen.dart — catálogo con caché
- mobile/lib/presentation/widgets/creation_confirmation_sheet.dart — código/estado/próximo_paso
- mobile/lib/presentation/widgets/task_stepper.dart — stepper vertical
- mobile/lib/presentation/widgets/threshold_handler.dart — >0.75/0.4-0.75/<0.4
- mobile/lib/presentation/view_models/home_view_model.dart — extract state
- mobile/test/ — 15 test files, 68 tests total
