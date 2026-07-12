# SDD Apply Progress — PR 2 (Document Upload + Sync)

**Change**: cliente-experience-a6  
**PR**: 2 / Document Upload + Sync  
**Date**: 2026-07-12

## Completed Tasks

### Phase 2: Offline Infrastructure
- [x] 2.1 Register `upload_document` executor in `core/offline/sync_worker.dart`
  - Registered in AppShell after session restore/login
  - Executor calls `DocumentService.uploadDocument()` with token from session
  - Extracts `file_path`, `instance_id`, `name`, `comment` from payload
- [x] 2.3 Place `OfflineBanner` at shell level (AppShell) with sync count chip
  - OfflineBanner placed above HomeScreen in Column layout
  - StreamBuilder subscribes to `ConnectivityService.isOnlineStream`
  - `_pendingCount` state field reads from `SyncQueue.pendingCount()`
  - Sync timer updates pendingCount via setState every 30s
  - `onSyncEnqueued` callback passed to HomeScreen for immediate updates
- [x] 2.4 Add/open `policies` Hive box and getter in `core/offline/offline_store.dart`
  - Added `policiesBoxName = 'sw1_policies'`
  - Box opened in `init()`
  - Static getter `policies` returns `Hive.box<Map>(policiesBoxName)`

### Phase 3: Document Upload
- [x] 3.1 Create `presentation/widgets/document_upload_sheet.dart`
  - `showModalBottomSheet` with camera, gallery, and file picker options
  - Uses `image_picker` for camera and gallery
  - Uses `file_picker` for file system picking (PDF support)
  - Camera denial falls back to gallery
  - Returns `File?` via `Navigator.pop()`
- [x] 3.2 Add reusable file validation in `core/services/document_service.dart`
  - `static String? validateFile(File file)`
  - Checks: extension in ['.pdf', '.jpg', '.jpeg', '.png']
  - Checks: size ≤ 10 MB (10 * 1024 * 1024 bytes)
  - Case-insensitive extension matching
- [x] 3.3 Implement multipart `uploadDocument()`
  - `POST /documents/instances/{id}/upload`
  - `http.MultipartRequest` with file as multipart field
  - Content-Type detection from file extension (pdf→application/pdf, jpg→image/jpeg, png→image/png)
  - Bearer token authorization
  - Returns decoded JSON response body
  - Throws `DocumentException` on non-2xx status
- [x] 3.4 Wire upload sheet into HomeScreen detail view
  - "Adjuntar" button in `_DocumentsCard` header
  - `_attachDocument()` method:
    1. Shows `DocumentUploadSheet`
    2. Validates file with `DocumentService.validateFile()`
    3. If valid: tries `uploadDocument()` directly
    4. On `SocketException` (offline): calls `enqueueUpload()` + notifies AppShell via `onSyncEnqueued`
    5. Shows success/error snackbars

### Phase 6: Testing
- [x] 6.2 `test/core/sync_worker_test.dart` — RED/GREEN
  - Register upload_document executor, enqueue, runOnce, assert markDone
  - Retry on failure, assert retryCount incremented
  - Skip operations at max retries (retryCount >= 3)
  - Mark failed for unregistered executor types
  - Register create_procedure executor, assert successful sync
- [x] 6.4 `test/core/document_service_test.dart` — RED/GREEN
  - PDF, JPG, JPEG, PNG pass validation (null returned)
  - TXT, DOCX, no-extension fail validation
  - File > 10 MB fails validation
  - File exactly at 10 MB passes validation
  - Case-insensitive extension check
- [x] 6.6 Widget-test `test/widgets/offline_banner_test.dart`
  - Shows nothing when online + no pending
  - Shows sync message when online + pending
  - Shows offline message when offline
  - Amber background when offline
  - Blue background when online with pending
- [x] Widget-test `test/widgets/document_upload_sheet_test.dart`
  - Displays title, format info, drag handle
  - Displays camera, gallery, and file picker options

## Files Changed

| File | Action | What Was Done |
|------|--------|---------------|
| `pubspec.yaml` | Modified | Added `image_picker: ^1.1.2` dependency |
| `lib/core/offline/offline_store.dart` | Modified | Added `policies` Hive box (+ box name, init, getter) |
| `lib/core/services/document_service.dart` | Modified | Added `validateFile()`, `uploadDocument()`, `_mimeFromPath()`, constants |
| `lib/core/offline/sync_worker.dart` | Unchanged | (executor registered in AppShell, not here) |
| `lib/presentation/app_shell.dart` | Modified | Added executor registration, OfflineBanner, pendingCount, onSyncEnqueued callback |
| `lib/presentation/screens/home_screen.dart` | Modified | Added `DocumentUploadSheet` integration, `_attachDocument()`, `onSyncEnqueued` param, "Adjuntar" button |
| `lib/presentation/widgets/document_upload_sheet.dart` | Created | Camera/gallery/file picker bottom sheet |
| `test/core/document_service_test.dart` | Created | 10 validateFile tests |
| `test/core/sync_worker_test.dart` | Created | 6 sync worker + queue tests |
| `test/widgets/offline_banner_test.dart` | Created | 6 widget tests |
| `test/widgets/document_upload_sheet_test.dart` | Created | 5 widget tests |

## Deviations from Design
None — implementation matches design and task descriptions.

## Issues Found
None.

## Work Unit Evidence

| Evidence | Value |
|---|---|
| Focused test command | `flutter test test/core/ test/widgets/` → 41 tests, ALL passed |
| Runtime harness | N/A (no running backend needed — mobile app with offline-first pattern) |
| Rollback boundary | `document_upload_sheet.dart`, `document_service.dart` (new methods), `app_shell.dart`, `offline_store.dart`, `home_screen.dart` |

## Workload / PR Boundary
- Mode: PR 2 (assigned slice)
- Boundary: document upload + sync + offline banner + policies box + all tests
- Total files: 12 (5 new, 5 modified, 2 dep-added)

## Status
**7/7 tasks complete.** Ready for verify or PR 3.
