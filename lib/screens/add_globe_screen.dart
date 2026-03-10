import 'package:flutter/material.dart';
enum _AddGlobeStep { searching, found, configureForm, configuring, success }

class AddGlobeScreen extends StatefulWidget {
    final Set<String> alreadyAddedIds;

  const AddGlobeScreen({super.key, this.alreadyAddedIds = const {}});

  @override
  State<AddGlobeScreen> createState() => _AddGlobeScreenState();
}

class _AddGlobeScreenState extends State<AddGlobeScreen> {
  _AddGlobeStep _step = _AddGlobeStep.searching;

  List<Map<String, String>> _discoveredGlobes = [];

  Map<String, String>? _selectedGlobe;

  final _formKey = GlobalKey<FormState>();
  final _globeNameCtrl = TextEditingController();
  String? _selectedWifi;
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;

  final Set<String> _addedThisSession = {};


  final List<String> _wifiNetworks = ['Home', 'Office', 'GuestNet', 'MyPhone'];

  @override
  void initState() {
    super.initState();
    _startSearching();
  }

  @override
  void dispose() {
    _globeNameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }


  bool _isAlreadyAdded(String hardwareId) {
    return widget.alreadyAddedIds.contains(hardwareId) ||
        _addedThisSession.contains(hardwareId);
  }

  Future<void> _startSearching() async {
    setState(() {
      _step = _AddGlobeStep.searching;
      _discoveredGlobes = [];
    });

    // TODO: Each discovered device should expose its hardwareId and GUID(Currently Harcoded)
    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      setState(() {
        _discoveredGlobes = [
          {'hardwareId': 'GG-XHL1P', 'guid': '550e8400-e29b-41d4-a716-446655440001'},
          {'hardwareId': 'GG-PM12H', 'guid': '550e8400-e29b-41d4-a716-446655440002'},
          {'hardwareId': 'GG-XHL1hj', 'guid': '550e8400-e29c-41d4-a716-446655440001'},
          {'hardwareId': 'GG-Xiij', 'guid': '550e8400-e29d-41d4-a716-446655440001'},
        ];
        _step = _AddGlobeStep.found;
      });
    }
  }

  void _onAddGlobeTapped(Map<String, String> globe) {
    if (_isAlreadyAdded(globe['hardwareId']!)) return;
    setState(() {
      _selectedGlobe = globe;
      _globeNameCtrl.text = globe['hardwareId']!;
      _selectedWifi = _wifiNetworks.first;
      _step = _AddGlobeStep.configureForm;
    });
  }

  Future<void> _onNext() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _step = _AddGlobeStep.configuring);

    try {
      // TODO: Replace with real configurating step
      await Future.delayed(const Duration(seconds: 3));

      if (mounted) {
        _addedThisSession.add(_selectedGlobe!['hardwareId']!);
        setState(() => _step = _AddGlobeStep.success);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _step = _AddGlobeStep.found);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to configure globe: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onCancel() => setState(() => _step = _AddGlobeStep.found);

  void _onOk() {
    Navigator.of(context).pop(<String, dynamic>{
      'name': _globeNameCtrl.text.trim(),
      'globeId': _selectedGlobe?['hardwareId'] ?? '',
      'guid': _selectedGlobe?['guid'] ?? '',
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: _buildAppBarTitle(),
        centerTitle: false,
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: _buildCurrentStep(),
      ),
    );
  }

  Widget? _buildAppBarTitle() {
    switch (_step) {
      case _AddGlobeStep.searching:
      case _AddGlobeStep.found:
        return null;
      case _AddGlobeStep.configureForm:
      case _AddGlobeStep.configuring:
      case _AddGlobeStep.success:
        return Text(
          'Adding ${_selectedGlobe?['hardwareId'] ?? "Globe"}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        );
    }
  }

  Widget _buildCurrentStep() {
    switch (_step) {
      case _AddGlobeStep.searching:
        return const _SearchingView(key: ValueKey('searching'));
      case _AddGlobeStep.found:
        return _FoundView(
          key: const ValueKey('found'),
          globes: _discoveredGlobes,
          isAlreadyAdded: _isAlreadyAdded,
          onAdd: _onAddGlobeTapped,
          onRescan: _startSearching,
        );
      case _AddGlobeStep.configureForm:
        return _ConfigureFormView(
          key: const ValueKey('form'),
          formKey: _formKey,
          globeNameCtrl: _globeNameCtrl,
          wifiNetworks: _wifiNetworks,
          selectedWifi: _selectedWifi,
          onWifiChanged: (v) => setState(() => _selectedWifi = v),
          passwordCtrl: _passwordCtrl,
          obscurePassword: _obscurePassword,
          onToggleObscure: () =>
              setState(() => _obscurePassword = !_obscurePassword),
          onNext: _onNext,
        );
      case _AddGlobeStep.configuring:
        return _ConfiguringView(
          key: const ValueKey('configuring'),
          onCancel: _onCancel,
        );
      case _AddGlobeStep.success:
        return _SuccessView(
          key: const ValueKey('success'),
          globeName: _globeNameCtrl.text,
          onOk: _onOk,
        );
    }
  }
}
class _SearchingView extends StatelessWidget {
  const _SearchingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Searching for globes...',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Color(0xFF475569),
            ),
          ),
          SizedBox(height: 32),
          SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              color: Color(0xFF6366F1),
              strokeWidth: 3,
            ),
          ),
        ],
      ),
    );
  }
}

class _FoundView extends StatelessWidget {
  final List<Map<String, String>> globes;
  final bool Function(String) isAlreadyAdded;
  final void Function(Map<String, String>) onAdd;
  final VoidCallback onRescan;

  const _FoundView({
    super.key,
    required this.globes,
    required this.isAlreadyAdded,
    required this.onAdd,
    required this.onRescan,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Found the following globes:',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: ListView.separated(
              itemCount: globes.length,
              separatorBuilder: (_, __) =>
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (context, index) {
                final globe = globes[index];
                final hardwareId = globe['hardwareId']!;
                final alreadyAdded = isAlreadyAdded(hardwareId);

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.public_rounded,
                        color: alreadyAdded
                            ? const Color(0xFFCBD5E1)
                            : const Color(0xFF94A3B8),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hardwareId,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: alreadyAdded
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF1E293B),
                              ),
                            ),
                            if (alreadyAdded)
                              const Text(
                                'Already added',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                          ],
                        ),
                      ),
                      alreadyAdded
                          ? _AddedBadge()
                          : _PillButton(
                        label: 'Add',
                        onPressed: () => onAdd(globe),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Center(
            child: TextButton.icon(
              onPressed: onRescan,
              icon: const Icon(Icons.refresh_rounded,
                  size: 16, color: Color(0xFF6366F1)),
              label: const Text(
                'Scan again',
                style: TextStyle(
                  color: Color(0xFF6366F1),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigureFormView extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController globeNameCtrl;
  final List<String> wifiNetworks;
  final String? selectedWifi;
  final ValueChanged<String?> onWifiChanged;
  final TextEditingController passwordCtrl;
  final bool obscurePassword;
  final VoidCallback onToggleObscure;
  final VoidCallback onNext;

  const _ConfigureFormView({
    super.key,
    required this.formKey,
    required this.globeNameCtrl,
    required this.wifiNetworks,
    required this.selectedWifi,
    required this.onWifiChanged,
    required this.passwordCtrl,
    required this.obscurePassword,
    required this.onToggleObscure,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FormLabel('Globe Name'),
            const SizedBox(height: 8),
            _StyledTextFormField(
              controller: globeNameCtrl,
              hintText: 'Enter a name for your globe',
              validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: 24),
            const Text(
              'Your WiFi network',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF94A3B8),
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 12),
            _FormLabel('WiFi Network'),
            const SizedBox(height: 8),
            _StyledDropdown(
              value: selectedWifi,
              items: wifiNetworks,
              onChanged: onWifiChanged,
            ),
            const SizedBox(height: 16),
            _FormLabel('Password'),
            const SizedBox(height: 8),
            _StyledTextFormField(
              controller: passwordCtrl,
              hintText: '',
              obscureText: obscurePassword,
              suffixIcon: IconButton(
                icon: Icon(
                  obscurePassword ? Icons.visibility_off : Icons.visibility,
                  size: 18,
                  color: const Color(0xFF94A3B8),
                ),
                onPressed: onToggleObscure,
              ),
              validator: (v) =>
              (v == null || v.isEmpty) ? 'Password is required' : null,
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              child: _PrimaryButton(label: 'Next', onPressed: onNext),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfiguringView extends StatelessWidget {
  final VoidCallback onCancel;
  const _ConfiguringView({super.key, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Configuring...',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 40),
          const SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              color: Color(0xFF6366F1),
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 48),
          _OutlineButton(label: 'Cancel', onPressed: onCancel),
        ],
      ),
    );
  }
}

class _SuccessView extends StatelessWidget {
  final String globeName;
  final VoidCallback onOk;

  const _SuccessView({super.key, required this.globeName, required this.onOk});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF22C55E), width: 3),
              ),
              child: const Icon(Icons.check_rounded,
                  color: Color(0xFF22C55E), size: 44),
            ),
            const SizedBox(height: 24),
            const Text(
              'Success! Your new globe\nhas been added',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E293B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 32),
            _PrimaryButton(label: 'Ok', onPressed: onOk, width: 100),
          ],
        ),
      ),
    );
  }
}

class _AddedBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Text(
        'Added',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF94A3B8),
        ),
      ),
    );
  }
}

class _FormLabel extends StatelessWidget {
  final String text;
  const _FormLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Color(0xFF475569),
      ),
    );
  }
}

class _StyledTextFormField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;

  const _StyledTextFormField({
    required this.controller,
    required this.hintText,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      validator: validator,
      style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFCBD5E1)),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF6366F1), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFEF4444)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
        ),
      ),
    );
  }
}

class _StyledDropdown extends StatelessWidget {
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  const _StyledDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: value,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
      icon: const Icon(Icons.keyboard_arrow_down_rounded,
          color: Color(0xFF94A3B8)),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF6366F1), width: 1.5),
        ),
      ),
      items: items
          .map((wifi) => DropdownMenuItem(value: wifi, child: Text(wifi)))
          .toList(),
    );
  }
}

class _PillButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _PillButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF6366F1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final double? width;

  const _PrimaryButton({
    required this.label,
    required this.onPressed,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF6366F1),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          elevation: 0,
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _OutlineButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF6366F1),
        side: const BorderSide(color: Color(0xFF6366F1)),
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }
}