import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/data_error.dart';
import '../../../core/database/data_validation.dart';
import '../../foods/application/food_providers.dart';
import '../application/category_providers.dart';
import '../data/category_record.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});
  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  bool _modal = false;

  Future<void> _open({CategoryRecord? original, bool delete = false}) async {
    if (_modal) return;
    setState(() => _modal = true);
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (context) => delete
            ? _DeleteCategoryDialog(original: original!)
            : _CategoryNameDialog(original: original),
      );
      if (!mounted || saved != true) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            delete
                ? 'Categoría eliminada. Los alimentos se conservan.'
                : 'Categoría guardada.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _modal = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(categoryCatalogProvider);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_modal) context.go('/inventario');
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Categorías'),
          leading: IconButton(
            tooltip: 'Volver al inventario',
            icon: const Icon(Icons.arrow_back),
            onPressed: _modal ? null : () => context.go('/inventario'),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  FilledButton.icon(
                    onPressed: _modal ? null : () => _open(),
                    icon: const Icon(Icons.add),
                    label: const Text('Crear categoría'),
                  ),
                  const SizedBox(height: 16),
                  catalog.when(
                    skipLoadingOnRefresh: false,
                    skipLoadingOnReload: false,
                    loading: () => Semantics(
                      label: 'Cargando categorías',
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, stack) => Column(
                      children: [
                        const Text(
                          'No se pudieron cargar las categorías. Tus datos no se han borrado.',
                        ),
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(categoryCatalogProvider),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                    data: (categories) => categories.isEmpty
                        ? const Text(
                            'No tienes categorías. Crea una categoría para organizar tus alimentos.',
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final category in categories)
                                Card(
                                  key: ValueKey('category-${category.id}'),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          category.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                        Wrap(
                                          spacing: 8,
                                          children: [
                                            TextButton(
                                              onPressed: _modal
                                                  ? null
                                                  : () => _open(
                                                      original: category,
                                                    ),
                                              child: Semantics(
                                                label:
                                                    'Renombrar ${category.name}',
                                                child: const Text('Renombrar'),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: _modal
                                                  ? null
                                                  : () => _open(
                                                      original: category,
                                                      delete: true,
                                                    ),
                                              child: Semantics(
                                                label:
                                                    'Eliminar ${category.name}',
                                                child: const Text('Eliminar'),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Instantánea por ID; ninguna lectura de catálogo reconstruye el borrador.
class _CategoryNameDialog extends ConsumerStatefulWidget {
  const _CategoryNameDialog({this.original});
  final CategoryRecord? original;
  @override
  ConsumerState<_CategoryNameDialog> createState() =>
      _CategoryNameDialogState();
}

class _CategoryNameDialogState extends ConsumerState<_CategoryNameDialog> {
  final _form = GlobalKey<FormState>();
  final _focus = FocusNode();
  late final TextEditingController _name;
  bool _busy = false;
  bool _confirming = false;
  bool _closing = false;
  bool _missing = false;
  String? _error;
  String? _fieldError;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.original?.name ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    if (_busy || _confirming || _closing) return;
    if (_name.text != (widget.original?.name ?? '')) {
      _confirming = true;
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Descartar los cambios?'),
          content: const Text('La categoría no se guardará.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Seguir editando'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Descartar'),
            ),
          ],
        ),
      );
      _confirming = false;
      if (!mounted || discard != true) return;
    }
    if (!mounted) return;
    _closing = true;
    Navigator.of(context).pop(false);
  }

  String? _validate(String? value) {
    try {
      DataValidation.name(value ?? '', category: true);
    } on DataError catch (error) {
      return error.message;
    }
    return _fieldError;
  }

  Future<void> _save() async {
    if (_busy || _confirming || _closing || _missing) return;
    _fieldError = null;
    if (!_form.currentState!.validate()) {
      _focus.requestFocus();
      return;
    }
    final name = DataValidation.name(_name.text, category: true);
    final id = widget.original?.id;
    setState(() {
      _busy = true;
      _error = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      if (id == null) {
        await ref.read(createCategoryProvider)(name);
      } else {
        await ref.read(renameCategoryProvider)(id, name);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _missing = isMissingCategory(error);
        if (error is DataError && error.kind == DataErrorKind.conflict) {
          _fieldError = 'Ya existe una categoría con ese nombre.';
        } else {
          _error = _missing
              ? 'La categoría ya no está disponible. No se ha recreado ni confirmado el cambio.'
              : 'No se pudo guardar la categoría. Se conserva el nombre; puedes volver a intentarlo.';
        }
      });
      if (_fieldError != null) {
        _form.currentState!.validate();
        _focus.requestFocus();
      }
      return;
    }
    if (!mounted) return;
    _closing = true;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _exit();
    },
    child: AlertDialog(
      scrollable: true,
      title: Text(
        widget.original == null ? 'Crear categoría' : 'Renombrar categoría',
      ),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              focusNode: _focus,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Nombre de categoría',
                errorMaxLines: 5,
              ),
              validator: _validate,
              onChanged: (_) {
                if (_fieldError != null) {
                  _fieldError = null;
                  _form.currentState!.validate();
                }
              },
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(liveRegion: true, child: Text(_error!)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : _exit,
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy || _missing ? null : _save,
          child: Text(_busy ? 'Guardando…' : 'Guardar'),
        ),
      ],
    ),
  );
}

class _DeleteCategoryDialog extends ConsumerStatefulWidget {
  const _DeleteCategoryDialog({required this.original});
  final CategoryRecord original;
  @override
  ConsumerState<_DeleteCategoryDialog> createState() =>
      _DeleteCategoryDialogState();
}

class _DeleteCategoryDialogState extends ConsumerState<_DeleteCategoryDialog> {
  bool _busy = false;
  bool _missing = false;
  bool _closing = false;
  String? _error;

  void _cancel() {
    if (_busy || _closing) return;
    _closing = true;
    Navigator.of(context).pop(false);
  }

  Future<void> _delete() async {
    if (_busy || _missing || _closing) return;
    final id = widget.original.id;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(deleteCategoryProvider)(id);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _missing = isMissingCategory(error);
        _error = _missing
            ? 'La categoría ya no está disponible. No se ha confirmado su eliminación.'
            : 'No se pudo eliminar la categoría. Tus datos se conservan; puedes volver a intentarlo.';
      });
      return;
    }
    if (!mounted) return;
    _closing = true;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _cancel();
    },
    child: AlertDialog(
      scrollable: true,
      title: const Text('¿Eliminar esta categoría?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.original.name),
          const SizedBox(height: 16),
          const Text(
            'Los alimentos se conservarán y pasarán a «Sin categoría». Esta acción no se puede deshacer.',
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Semantics(liveRegion: true, child: Text(_error!)),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy || _missing ? null : _delete,
          child: Text(_busy ? 'Eliminando…' : 'Eliminar'),
        ),
      ],
    ),
  );
}
