import 'paraat_storage.dart';
import 'platform_storage_io.dart'
    if (dart.library.js_interop) 'platform_storage_web.dart'
    as impl;

Future<StickPickerResult> pickParaatStick() => impl.pickParaatStick();

Future<ParaatStorageSource?> openPersistedStick(String path) =>
    impl.openPersistedStick(path);

String get platformStickHint => impl.platformStickHint;
