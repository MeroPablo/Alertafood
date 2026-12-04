import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

// Debe colocarse bajo el PageStorage de ModalRoute para sobrevivir a go().
final appPageStorageProvider = Provider<PageStorageBucket>(
  (ref) => PageStorageBucket(),
);
