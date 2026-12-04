import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/data_error.dart';
import '../../../core/database/data_validation.dart';
import '../../../core/time/civil_date.dart';
import '../../../core/time/time_providers.dart';
import '../application/food_form_validation.dart';
import '../application/food_providers.dart';
import '../data/food_record.dart';
import '../domain/expiration_policy.dart';
import '../domain/quantity.dart';

class NewFoodScreen extends StatelessWidget {
  const NewFoodScreen({super.key});
  @override
  Widget build(BuildContext context) => const FoodFormScreen();
}

/// Un único formulario. El editor recibe una instantánea cargada una sola vez.
class FoodFormScreen extends ConsumerStatefulWidget {
  const FoodFormScreen({super.key, this.original});
  final FoodRecord? original;
  @override
  ConsumerState<FoodFormScreen> createState() => _FoodFormScreenState();
}

class _FoodFormScreenState extends ConsumerState<FoodFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _quantity = TextEditingController();
  final _date = TextEditingController();
  final _notes = TextEditingController();
  final _nameKey = GlobalKey<FormFieldState<String>>();
  final _quantityKey = GlobalKey<FormFieldState<String>>();
  final _unitKey = GlobalKey<FormFieldState<QuantityUnit>>();
  final _dateKey = GlobalKey<FormFieldState<String>>();
  final _notesKey = GlobalKey<FormFieldState<String>>();
  final _categoryKey = GlobalKey<FormFieldState<int>>();
  final _saveErrorKey = GlobalKey();
  final _focus = List.generate(6, (_) => FocusNode());
  QuantityUnit? _unit;
  int? _categoryId;
  bool _saving = false;
  bool _confirming = false;
  bool _allowExit = false;
  String? _saveError;
  bool _missing = false;
  late final List<Object?> _originalValues;

  List<Object?> get _values => [
    _name.text,
    _quantity.text,
    _date.text,
    _notes.text,
    _unit,
    _categoryId,
  ];
  bool get _dirty {
    final values = _values;
    return List.generate(
      values.length,
      (i) => i,
    ).any((i) => values[i] != _originalValues[i]);
  }

  String get _returnLocation => widget.original == null
      ? '/inventario'
      : '/alimentos/${widget.original!.id}';

  @override
  void initState() {
    super.initState();
    final original = widget.original;
    if (original != null) {
      _name.text = original.name;
      _quantity.text = original.quantity.format();
      _date.text = FoodFormValidation.formatDate(original.expirationDate);
      _notes.text = original.notes;
      _unit = original.quantity.unit;
      _categoryId = original.categoryId;
    }
    _originalValues = _values;
    for (final controller in [_name, _quantity, _date, _notes]) {
      controller.addListener(_changed);
    }
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    for (final controller in [_name, _quantity, _date, _notes]) {
      controller.removeListener(_changed);
      controller.dispose();
    }
    for (final focus in _focus) {
      focus.dispose();
    }
    super.dispose();
  }

  Future<void> _exit() async {
    if (_saving || _confirming || _allowExit) return;
    if (_dirty) {
      _confirming = true;
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Descartar los cambios?'),
          content: const Text('El alimento no se guardará.'),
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
    setState(() => _allowExit = true);
    context.go(_returnLocation);
  }

  void _focusFirstError() {
    final fields = <(GlobalKey<FormFieldState<dynamic>>, FocusNode)>[
      (_nameKey, _focus[0]),
      (_quantityKey, _focus[1]),
      (_unitKey, _focus[2]),
      (_categoryKey, _focus[3]),
      (_dateKey, _focus[4]),
      (_notesKey, _focus[5]),
    ];
    for (final (key, focus) in fields) {
      if (key.currentState?.hasError ?? false) {
        focus.requestFocus();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final fieldContext = key.currentContext;
          if (fieldContext != null) {
            Scrollable.ensureVisible(
              fieldContext,
              alignment: 0.2,
              duration: const Duration(milliseconds: 150),
            );
          }
        });
        break;
      }
    }
  }

  Future<void> _save() async {
    if (_saving || _confirming || _allowExit || _missing) return;
    if (!_form.currentState!.validate()) {
      _focusFirstError();
      return;
    }
    final draft = FoodDraft(
      name: DataValidation.name(_name.text, category: false),
      quantity: Quantity.parse(_quantity.text, unit: _unit!),
      expirationDate: FoodFormValidation.parseDate(_date.text),
      categoryId: _categoryId,
      notes: DataValidation.notes(_notes.text),
    );
    // El cerrojo se toma antes del primer await, no en un callback posterior.
    setState(() {
      _saving = true;
      _saveError = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    late final FoodRecord saved;
    try {
      saved = widget.original == null
          ? await ref.read(createFoodProvider)(draft)
          : await ref.read(updateFoodProvider)(widget.original!.id, draft);
    } catch (error) {
      if (!mounted) return;
      final missingFood = widget.original != null && isMissingFood(error);
      final missingCategory =
          !missingFood &&
          error is DataError &&
          error.kind == DataErrorKind.notFound;
      if (missingCategory) ref.invalidate(categoryCatalogProvider);
      setState(() {
        _saving = false;
        _missing = missingFood;
        _saveError = missingFood
            ? 'El alimento ya no está disponible. No se ha recreado.'
            : missingCategory
            ? 'La categoría seleccionada ya no está disponible. Elige otra o Sin categoría y vuelve a guardar.'
            : 'No se pudo guardar el alimento. Se conservan tus campos; puedes volver a intentarlo.';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final errorContext = _saveErrorKey.currentContext;
        if (errorContext != null) {
          Scrollable.ensureVisible(errorContext, alignment: 0.5);
        }
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _allowExit = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Alimento guardado. Recordatorios aún no disponibles.'),
      ),
    );
    context.go('/alimentos/${saved.id}');
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(categoryCatalogProvider);
    final categories = catalog.asData?.value;
    final selectedMissing =
        _categoryId != null &&
        categories != null &&
        !categories.any((category) => category.id == _categoryId);
    final today = ref.watch(todayProvider);
    CivilDate? expiration;
    try {
      expiration = FoodFormValidation.parseDate(_date.text);
    } on FormatException {
      /* Campo incompleto. */
    }
    final expired =
        expiration != null &&
        const ExpirationPolicy()
                .evaluate(expirationDate: expiration, today: today)
                .status ==
            ExpirationStatus.caducado;
    return PopScope<Object?>(
      canPop: _allowExit,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.original == null ? 'Nuevo alimento' : 'Editar alimento',
          ),
          leading: IconButton(
            tooltip: widget.original == null
                ? 'Volver al inventario'
                : 'Volver al detalle',
            icon: const Icon(Icons.arrow_back),
            onPressed: _saving ? null : _exit,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Form(
                key: _form,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Al guardar verás el detalle del alimento.'),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: _nameKey,
                        controller: _name,
                        focusNode: _focus[0],
                        enabled: !_saving,
                        decoration: const InputDecoration(
                          labelText: 'Nombre',
                          errorMaxLines: 4,
                        ),
                        validator: FoodFormValidation.name,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: _quantityKey,
                        controller: _quantity,
                        focusNode: _focus[1],
                        enabled: !_saving,
                        decoration: const InputDecoration(
                          labelText: 'Cantidad',
                          helperText: 'Coma o punto; hasta 3 decimales.',
                          helperMaxLines: 3,
                          errorMaxLines: 4,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: FoodFormValidation.quantity,
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<QuantityUnit>(
                        key: _unitKey,
                        initialValue: _unit,
                        focusNode: _focus[2],
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Unidad',
                          errorMaxLines: 3,
                        ),
                        items: [
                          for (final unit in QuantityUnit.values)
                            DropdownMenuItem(
                              value: unit,
                              child: Text(unit.symbol),
                            ),
                        ],
                        onChanged: _saving
                            ? null
                            : (value) {
                                if (!_saving) setState(() => _unit = value);
                              },
                        validator: (value) =>
                            value == null ? 'Selecciona una unidad.' : null,
                      ),
                      const SizedBox(height: 16),
                      if (catalog.isLoading)
                        Semantics(
                          label: 'Cargando categorías',
                          child: const LinearProgressIndicator(),
                        ),
                      if (catalog.hasError) ...[
                        const Text(
                          'No se pudieron cargar las categorías. Puedes registrar Sin categoría o reintentar.',
                        ),
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => ref.invalidate(categoryCatalogProvider),
                          child: const Text('Reintentar categorías'),
                        ),
                      ],
                      DropdownButtonFormField<int>(
                        key: _categoryKey,
                        initialValue: _categoryId ?? 0,
                        focusNode: _focus[3],
                        isExpanded: true,
                        itemHeight: null,
                        decoration: const InputDecoration(
                          labelText: 'Categoría (opcional)',
                          errorMaxLines: 4,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 0,
                            child: Text('Sin categoría'),
                          ),
                          for (final category in categories ?? [])
                            DropdownMenuItem<int>(
                              value: category.id,
                              child: Text(
                                category.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          if (_categoryId != null &&
                              (categories == null || selectedMissing))
                            DropdownMenuItem(
                              value: _categoryId,
                              enabled: false,
                              child: const Text('Categoría no disponible'),
                            ),
                        ],
                        onChanged: _saving
                            ? null
                            : (value) {
                                if (!_saving) {
                                  setState(
                                    () =>
                                        _categoryId = value == 0 ? null : value,
                                  );
                                }
                              },
                        validator: (value) =>
                            _categoryId != null &&
                                (categories == null || selectedMissing)
                            ? 'Verifica la categoría o elige Sin categoría.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: _dateKey,
                        controller: _date,
                        focusNode: _focus[4],
                        enabled: !_saving,
                        decoration: const InputDecoration(
                          labelText: 'Caducidad (DD/MM/AAAA)',
                          hintText: 'DD/MM/AAAA',
                          errorMaxLines: 4,
                        ),
                        keyboardType: TextInputType.datetime,
                        validator: FoodFormValidation.date,
                      ),
                      if (expired)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Semantics(
                            liveRegion: true,
                            child: const Text(
                              'Este alimento ya está caducado. Puedes guardarlo igualmente.',
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Text(
                        widget.original == null
                            ? 'Fecha de entrada: se fijará al guardar según la fecha local del dispositivo (hoy ${FoodFormValidation.formatDate(today)}).'
                            : 'Fecha de entrada: ${FoodFormValidation.formatDate(widget.original!.entryDate)} (solo lectura).',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: _notesKey,
                        controller: _notes,
                        focusNode: _focus[5],
                        enabled: !_saving,
                        decoration: const InputDecoration(
                          labelText: 'Notas (opcional)',
                          helperText: 'Hasta 500 caracteres.',
                          errorMaxLines: 4,
                        ),
                        minLines: 2,
                        maxLines: 5,
                        validator: FoodFormValidation.notes,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Recordatorios aún no disponibles. Guardar no programa notificaciones.',
                      ),
                      if (_saveError != null)
                        Padding(
                          key: _saveErrorKey,
                          padding: const EdgeInsets.only(top: 16),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(_saveError!),
                          ),
                        ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _saving || _missing ? null : _save,
                        child: Text(_saving ? 'Guardando…' : 'Guardar'),
                      ),
                      const SizedBox(height: 8),
                      if (_missing)
                        TextButton(
                          onPressed: () => context.go('/inventario'),
                          child: const Text('Volver al inventario'),
                        ),
                      OutlinedButton(
                        onPressed: _saving ? null : _exit,
                        child: const Text('Cancelar'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
