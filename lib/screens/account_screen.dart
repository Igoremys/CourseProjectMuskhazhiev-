import 'package:material_ui/material_ui.dart';

import '../services/account_service.dart';
import '../theme/app_theme.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({required this.onRoutesChanged, this.service, super.key});

  final VoidCallback onRoutesChanged;
  final AccountService? service;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final AccountService _service;
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _confirmationController = TextEditingController();
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isAdminMode = false;
  bool _isRegistering = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? AccountService();
    _restore();
  }

  Future<void> _restore() async {
    try {
      _profile = await _service.restoreSession();
    } on AccountException catch (error) {
      _error = error.message;
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  Future<void> _submitLogin() async {
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      final login = _isAdminMode ? _service.loginAdmin : _service.loginUser;
      final profile = await login(
        _usernameController.text.trim(),
        _passwordController.text,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _passwordController.clear();
      });
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _register() async {
    final displayName = _displayNameController.text.trim();
    final password = _passwordController.text;
    if (displayName.isEmpty) {
      setState(() => _error = 'Введите имя для профиля.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Пароль должен содержать не менее 8 символов.');
      return;
    }
    if (password != _confirmationController.text) {
      setState(() => _error = 'Пароли не совпадают.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      final profile = await _service.registerUser(
        displayName: displayName,
        username: _usernameController.text.trim(),
        password: password,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _passwordController.clear();
        _confirmationController.clear();
      });
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _signOut() async {
    await _service.signOut();
    if (mounted) {
      setState(() {
        _profile = null;
        _isAdminMode = false;
        _isRegistering = false;
      });
    }
  }

  @override
  void dispose() {
    _service.close();
    _usernameController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _profile?['role'] == 'admin';
    return Scaffold(
      appBar: AppBar(title: const Text('Аккаунт')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.green),
                  )
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (_error != null) ...[
                        _ErrorBanner(message: _error!),
                        const SizedBox(height: 16),
                      ],
                      if (_profile == null)
                        _LoginCard(
                          usernameController: _usernameController,
                          passwordController: _passwordController,
                          displayNameController: _displayNameController,
                          confirmationController: _confirmationController,
                          isSubmitting: _isSubmitting,
                          isAdminMode: _isAdminMode,
                          isRegistering: _isRegistering,
                          onAdminModeChanged: (value) => setState(() {
                            _isAdminMode = value;
                            _isRegistering = false;
                            _error = null;
                          }),
                          onRegisterModeChanged: (value) => setState(() {
                            _isRegistering = value;
                            _error = null;
                          }),
                          onLogin: _submitLogin,
                          onRegister: _register,
                        )
                      else ...[
                        _ProfileCard(
                          profile: _profile!,
                          onSignOut: _isSubmitting ? null : _signOut,
                        ),
                        if (isAdmin) ...[
                          const SizedBox(height: 20),
                          _AdminRouteManager(
                            service: _service,
                            onRoutesChanged: widget.onRoutesChanged,
                          ),
                        ],
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({
    required this.usernameController,
    required this.passwordController,
    required this.displayNameController,
    required this.confirmationController,
    required this.isSubmitting,
    required this.isAdminMode,
    required this.isRegistering,
    required this.onAdminModeChanged,
    required this.onRegisterModeChanged,
    required this.onLogin,
    required this.onRegister,
  });

  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final TextEditingController displayNameController;
  final TextEditingController confirmationController;
  final bool isSubmitting;
  final bool isAdminMode;
  final bool isRegistering;
  final ValueChanged<bool> onAdminModeChanged;
  final ValueChanged<bool> onRegisterModeChanged;
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.account_circle_outlined,
              size: 44,
              color: AppColors.green,
            ),
            const SizedBox(height: 12),
            const Text(
              'Выберите способ входа',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: isAdminMode
                      ? OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => onAdminModeChanged(false),
                          child: const Text('Пользователь'),
                        )
                      : FilledButton(
                          onPressed: isSubmitting
                              ? null
                              : () => onAdminModeChanged(false),
                          child: const Text('Пользователь'),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: isAdminMode
                      ? FilledButton(
                          onPressed: isSubmitting
                              ? null
                              : () => onAdminModeChanged(true),
                          child: const Text('Администратор'),
                        )
                      : OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => onAdminModeChanged(true),
                          child: const Text('Администратор'),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (isRegistering) ...[
              TextField(
                controller: displayNameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Имя',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: usernameController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Имя пользователя',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              onSubmitted: (_) {
                if (isSubmitting || isRegistering) return;
                onLogin();
              },
              decoration: const InputDecoration(
                labelText: 'Пароль',
                border: OutlineInputBorder(),
              ),
            ),
            if (isRegistering) ...[
              const SizedBox(height: 12),
              TextField(
                controller: confirmationController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => isSubmitting ? null : onRegister(),
                decoration: const InputDecoration(
                  labelText: 'Повторите пароль',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: isSubmitting
                  ? null
                  : isRegistering
                  ? onRegister
                  : onLogin,
              child: Text(
                isRegistering
                    ? 'Зарегистрироваться'
                    : isAdminMode
                    ? 'Войти как администратор'
                    : 'Войти как пользователь',
              ),
            ),
            if (!isAdminMode) ...[
              const SizedBox(height: 6),
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => onRegisterModeChanged(!isRegistering),
                child: Text(
                  isRegistering
                      ? 'Уже есть аккаунт? Войти'
                      : 'Нет аккаунта? Зарегистрироваться',
                ),
              ),
            ],
            if (isSubmitting) ...[
              const SizedBox(height: 14),
              const Center(
                child: CircularProgressIndicator(color: AppColors.green),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.onSignOut});

  final Map<String, dynamic> profile;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final name =
        profile['display_name']?.toString() ??
        profile['username']?.toString() ??
        'Пользователь';
    final isAdmin = profile['role'] == 'admin';
    return Card(
      color: Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: AppColors.mint,
          child: Icon(
            isAdmin
                ? Icons.admin_panel_settings_outlined
                : Icons.person_outline,
            color: AppColors.greenDark,
          ),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(isAdmin ? 'Администратор' : 'Профиль пользователя'),
        trailing: TextButton(onPressed: onSignOut, child: const Text('Выйти')),
      ),
    );
  }
}

class _AdminRouteManager extends StatefulWidget {
  const _AdminRouteManager({
    required this.service,
    required this.onRoutesChanged,
  });

  final AccountService service;
  final VoidCallback onRoutesChanged;

  @override
  State<_AdminRouteManager> createState() => _AdminRouteManagerState();
}

class _AdminRouteManagerState extends State<_AdminRouteManager> {
  final _formKey = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController(text: 'Ставрополь');
  final _distance = TextEditingController(text: '1000');
  final _duration = TextEditingController(text: '30');
  final _stopTitle = TextEditingController();
  final _narration = TextEditingController();
  final _latitude = TextEditingController(text: '45.043');
  final _longitude = TextEditingController(text: '41.972');
  List<Map<String, dynamic>> _routes = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRoutes();
  }

  Future<void> _loadRoutes() async {
    try {
      final routes = await widget.service.adminRoutes();
      if (!mounted) return;
      setState(() {
        _routes = routes;
        _error = null;
      });
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Заполните поле' : null;

  String? _positiveInteger(String? value) {
    if (_required(value) != null) return 'Введите число';
    final parsed = int.tryParse(value!);
    return parsed == null || parsed <= 0 ? 'Введите число больше нуля' : null;
  }

  String? _routeId(String? value) {
    if (_required(value) != null) return 'Укажите ID маршрута';
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,89}$').hasMatch(value!)) {
      return 'Используйте латиницу, цифры, дефис или подчёркивание '
          '(не более 90 символов)';
    }
    return null;
  }

  String? _coordinate(String? value, double minimum, double maximum) {
    final parsed = double.tryParse(value ?? '');
    return parsed == null ||
            !parsed.isFinite ||
            parsed < minimum ||
            parsed > maximum
        ? 'Введите координату от $minimum до $maximum'
        : null;
  }

  Future<void> _createRoute() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final routeId = _id.text.trim();
    try {
      await widget.service.createRoute({
        'id': routeId,
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'city': _city.text.trim(),
        'distance_m': int.parse(_distance.text),
        'duration_min': int.parse(_duration.text),
        'published': true,
        'stops': [
          {
            'id': '$routeId-stop-1',
            'sequence_no': 1,
            'title': _stopTitle.text.trim(),
            'narration_text': _narration.text.trim(),
            'latitude': double.parse(_latitude.text),
            'longitude': double.parse(_longitude.text),
            'radius_m': 50,
          },
        ],
      });
      _id.clear();
      _title.clear();
      _description.clear();
      _stopTitle.clear();
      _narration.clear();
      await _loadRoutes();
      widget.onRoutesChanged();
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editRoute(Map<String, dynamic> route) async {
    final id = route['id']?.toString();
    if (id == null) return;
    final updates = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _RouteEditDialog(route: route),
    );
    if (updates == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.updateRoute(id, updates);
      await _loadRoutes();
      widget.onRoutesChanged();
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editStop(
    Map<String, dynamic> route,
    Map<String, dynamic> stop,
  ) async {
    final routeId = route['id']?.toString();
    final stopId = stop['id']?.toString();
    if (routeId == null || stopId == null) return;
    final updates = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _StopEditDialog(stop: stop),
    );
    if (updates == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.updateStop(routeId, stopId, updates);
      await _loadRoutes();
      widget.onRoutesChanged();
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<Map<String, dynamic>> _routeStops(Map<String, dynamic> route) {
    final stops = route['stops'];
    if (stops is! List) return const [];
    return stops
        .whereType<Map>()
        .map((stop) => Map<String, dynamic>.from(stop))
        .toList();
  }

  Future<void> _deleteRoute(Map<String, dynamic> route) async {
    final id = route['id']?.toString();
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить маршрут?'),
        content: Text('Маршрут «${route['title'] ?? id}» будет удалён.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.deleteRoute(id);
      await _loadRoutes();
      widget.onRoutesChanged();
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _id.dispose();
    _title.dispose();
    _description.dispose();
    _city.dispose();
    _distance.dispose();
    _duration.dispose();
    _stopTitle.dispose();
    _narration.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Управление маршрутами',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  _field(_id, 'ID маршрута (латиницей)', validator: _routeId),
                  _field(_title, 'Название маршрута', validator: _required),
                  _field(
                    _description,
                    'Описание маршрута',
                    validator: _required,
                    maxLines: 3,
                  ),
                  _field(_city, 'Город', validator: _required),
                  Row(
                    children: [
                      Expanded(
                        child: _field(
                          _distance,
                          'Длина, м',
                          validator: _positiveInteger,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _field(
                          _duration,
                          'Время, мин',
                          validator: _positiveInteger,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Первая остановка',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  _field(
                    _stopTitle,
                    'Название остановки',
                    validator: _required,
                  ),
                  _field(
                    _narration,
                    'Текст аудиорассказа',
                    validator: _required,
                    maxLines: 3,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _field(
                          _latitude,
                          'Широта',
                          validator: (value) => _coordinate(value, -90, 90),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _field(
                          _longitude,
                          'Долгота',
                          validator: (value) => _coordinate(value, -180, 180),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _createRoute,
                    icon: const Icon(Icons.add_road),
                    label: const Text('Добавить маршрут'),
                  ),
                ],
              ),
            ),
            const Divider(height: 32),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Маршруты на сервере',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Обновить список',
                  onPressed: _saving ? null : _loadRoutes,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(color: AppColors.green),
                ),
              )
            else if (_routes.isEmpty)
              const Text('На сервере пока нет опубликованных маршрутов.')
            else
              for (final route in _routes)
                Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(route['title']?.toString() ?? 'Без названия'),
                      subtitle: Text(route['id']?.toString() ?? ''),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Редактировать маршрут',
                            onPressed: _saving ? null : () => _editRoute(route),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Удалить маршрут',
                            onPressed: _saving
                                ? null
                                : () => _deleteRoute(route),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final stop in _routeStops(route))
                      ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 16),
                        title: Text(
                          '${stop['sequence_no'] ?? ''}. '
                          '${stop['title'] ?? 'Остановка'}',
                        ),
                        subtitle: Text(stop['id']?.toString() ?? ''),
                        trailing: IconButton(
                          tooltip: 'Редактировать остановку',
                          onPressed: _saving
                              ? null
                              : () => _editStop(route, stop),
                          icon: const Icon(Icons.edit_location_alt_outlined),
                        ),
                      ),
                    const Divider(height: 1),
                  ],
                ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              _ErrorBanner(message: _error!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}

class _RouteEditDialog extends StatefulWidget {
  const _RouteEditDialog({required this.route});

  final Map<String, dynamic> route;

  @override
  State<_RouteEditDialog> createState() => _RouteEditDialogState();
}

class _RouteEditDialogState extends State<_RouteEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.route['title']?.toString() ?? '',
  );
  late final _description = TextEditingController(
    text: widget.route['description']?.toString() ?? '',
  );
  late final _city = TextEditingController(
    text: widget.route['city']?.toString() ?? '',
  );
  late final _distance = TextEditingController(
    text: widget.route['distance_m']?.toString() ?? '',
  );
  late final _duration = TextEditingController(
    text: widget.route['duration_min']?.toString() ?? '',
  );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Заполните поле' : null;

  String? _positiveInteger(String? value) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed <= 0 ? 'Введите число больше нуля' : null;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _city.dispose();
    _distance.dispose();
    _duration.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Редактировать маршрут'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_title, 'Название', _required),
              _field(_description, 'Описание', _required, maxLines: 3),
              _field(_city, 'Город', _required),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      _distance,
                      'Длина, м',
                      _positiveInteger,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      _duration,
                      'Время, мин',
                      _positiveInteger,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              'title': _title.text.trim(),
              'description': _description.text.trim(),
              'city': _city.text.trim(),
              'distance_m': int.parse(_distance.text),
              'duration_min': int.parse(_duration.text),
            });
          },
          child: const Text('Сохранить'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String? Function(String?) validator, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}

class _StopEditDialog extends StatefulWidget {
  const _StopEditDialog({required this.stop});

  final Map<String, dynamic> stop;

  @override
  State<_StopEditDialog> createState() => _StopEditDialogState();
}

class _StopEditDialogState extends State<_StopEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _sequence = TextEditingController(
    text: widget.stop['sequence_no']?.toString() ?? '',
  );
  late final _title = TextEditingController(
    text: widget.stop['title']?.toString() ?? '',
  );
  late final _narration = TextEditingController(
    text: widget.stop['narration_text']?.toString() ?? '',
  );
  late final _latitude = TextEditingController(
    text: widget.stop['latitude']?.toString() ?? '',
  );
  late final _longitude = TextEditingController(
    text: widget.stop['longitude']?.toString() ?? '',
  );
  late final _radius = TextEditingController(
    text: widget.stop['radius_m']?.toString() ?? '',
  );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Заполните поле' : null;

  String? _positiveInteger(String? value) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed <= 0 ? 'Введите число больше нуля' : null;
  }

  String? _radiusValidator(String? value) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed < 10 || parsed > 500
        ? 'Введите радиус от 10 до 500 м'
        : null;
  }

  String? _coordinate(String? value, double minimum, double maximum) {
    final parsed = double.tryParse(value ?? '');
    return parsed == null ||
            !parsed.isFinite ||
            parsed < minimum ||
            parsed > maximum
        ? 'Введите координату от $minimum до $maximum'
        : null;
  }

  @override
  void dispose() {
    _sequence.dispose();
    _title.dispose();
    _narration.dispose();
    _latitude.dispose();
    _longitude.dispose();
    _radius.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Редактировать остановку'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(
                _sequence,
                'Порядковый номер',
                _positiveInteger,
                keyboardType: TextInputType.number,
              ),
              _field(_title, 'Название', _required),
              _field(_narration, 'Текст аудиорассказа', _required, maxLines: 4),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      _latitude,
                      'Широта',
                      (value) => _coordinate(value, -90, 90),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      _longitude,
                      'Долгота',
                      (value) => _coordinate(value, -180, 180),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                  ),
                ],
              ),
              _field(
                _radius,
                'Радиус срабатывания, м',
                _radiusValidator,
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              'sequence_no': int.parse(_sequence.text),
              'title': _title.text.trim(),
              'narration_text': _narration.text.trim(),
              'latitude': double.parse(_latitude.text),
              'longitude': double.parse(_longitude.text),
              'radius_m': int.parse(_radius.text),
            });
          },
          child: const Text('Сохранить'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String? Function(String?) validator, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1EF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEAC5BE)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message, style: const TextStyle(color: Color(0xFF8A3226))),
      ),
    );
  }
}
