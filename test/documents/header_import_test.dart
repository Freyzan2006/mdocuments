import 'dart:async';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:reader_documents/core/navigation/app_shell.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/features/documents/data/conversion/pdf_projection.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/presentation/actions/shared_document_intake.dart';
import 'package:reader_documents/features/settings/application/settings_providers.dart';
import 'package:reader_documents/features/documents/presentation/viewer/document_viewer_screen.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

base class _PickedFile extends PlatformFile {
  _PickedFile(this.name, this.uri);

  @override
  final String name;

  @override
  final Uri uri;

  @override
  XFile get xFile => XFile(uri.toFilePath(), name: name);

  @override
  int? lengthSync() => 1;

  @override
  Future<int?> length() async => 1;

  @override
  Future<Uint8List> readAsBytes() async => Uint8List(0);

  @override
  Stream<Uint8List> readAsByteStream() => const Stream.empty();
}

class _FakeFilePicker extends FilePickerPlatform
    with MockPlatformInterfaceMixin {
  _FakeFilePicker(this.path);

  final String path;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    return _PickedFile('picked.docx', Uri.file(path));
  }
}

class _ImportingDocumentsNotifier extends DocumentsNotifier {
  @override
  Future<List<DocumentFile>> build() async => const [];

  @override
  Future<DocumentFile> import(
    String sourcePath, {
    bool consumeSource = false,
  }) async {
    return DocumentFile(
      path: '/documents/picked.docx',
      name: 'picked.docx',
      type: DocumentType.docx,
      sizeBytes: 1,
      modifiedAt: DateTime(2026),
    );
  }
}

final class _FailingProjection implements PdfProjection {
  @override
  Future<String> pdfPathFor(DocumentFile file) async =>
      throw StateError('no pdf');
}

void main() {
  SharedPreferences.setMockInitialValues({});

  testWidgets('header plus imports the picked document and opens it', (
    tester,
  ) async {
    final previousPicker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = _FakeFilePicker('/tmp/picked.docx');
    addTearDown(() => FilePickerPlatform.instance = previousPicker);

    await pumpTestApp(
      tester,
      const AppShell(),
      wrapApp: (app) => ProviderScope(
        overrides: [
          settingsProvider.overrideWith(TestSettingsNotifier.new),
          documentsProvider.overrideWith(_ImportingDocumentsNotifier.new),
          docxPdfProjectionProvider.overrideWithValue(_FailingProjection()),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.plus));
    await tester.pumpAndSettle();

    expect(find.byType(DocumentViewerScreen), findsOneWidget);
  });

  testWidgets('sharing the same document again opens the viewer again', (
    tester,
  ) async {
    final media = StreamController<List<SharedMediaFile>>();
    final previousIntent = ReceiveSharingIntent.instance;
    ReceiveSharingIntent.setMockValues(
      initialMedia: [],
      mediaStream: media.stream,
    );
    addTearDown(() => ReceiveSharingIntent.instance = previousIntent);

    late BuildContext routeContext;
    late WidgetRef routeRef;
    await pumpTestApp(
      tester,
      Consumer(
        builder: (context, ref, _) {
          routeContext = context;
          routeRef = ref;
          return const SizedBox();
        },
      ),
      wrapApp: (app) => ProviderScope(
        overrides: [
          documentsProvider.overrideWith(_ImportingDocumentsNotifier.new),
          docxPdfProjectionProvider.overrideWithValue(_FailingProjection()),
        ],
        child: app,
      ),
    );
    final subscription = SharedDocumentIntake.listen(routeContext, routeRef);
    addTearDown(() async {
      await subscription.cancel();
      await media.close();
    });

    final shared = [
      SharedMediaFile(path: '/cache/picked.docx', type: SharedMediaType.file),
    ];
    media.add(shared);
    await tester.pumpAndSettle();
    expect(find.byType(DocumentViewerScreen), findsOneWidget);

    Navigator.of(routeContext).pop();
    await tester.pumpAndSettle();
    expect(find.byType(DocumentViewerScreen), findsNothing);

    media.add(shared);
    await tester.pumpAndSettle();
    expect(find.byType(DocumentViewerScreen), findsOneWidget);

    Navigator.of(routeContext).pop();
    await tester.pumpAndSettle();
  });
}
