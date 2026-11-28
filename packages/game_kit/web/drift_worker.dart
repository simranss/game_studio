// The database worker for web builds. Compile it once, then copy the result
// into every app's web/ folder next to sqlite3.wasm:
//   dart compile js -O4 web/drift_worker.dart -o web/drift_worker.js
import 'package:drift/wasm.dart';

void main() => WasmDatabase.workerMainForOpen();
