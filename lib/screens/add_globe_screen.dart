import 'package:flutter/material.dart';
import 'package:wifi_iot/wifi_iot.dart';
import 'package:wifi_scan/wifi_scan.dart';

import '../services/auth_service.dart';

enum _AddGlobeStep { searching, found, configureForm, configuring, success }

class AddGlobeScreen extends StatefulWidget {
  final Set<String> alreadyAddedIds;

  const AddGlobeScreen({super.key, this.alreadyAddedIds = const {}});

  @override
  State<AddGlobeScreen> createState() => _AddGlobeScreenState();
}

class _AddGlobeScreenState extends State<AddGlobeScreen> {
  final AuthService _authService = AuthService();
  _AddGlobeStep _step = _AddGlobeStep.searching;

  List<Map<String, String>> _discoveredGlobes = [];

  Map<String, String>? _selectedGlobe;
  Map<String, dynamic>? _registeredDevice;

  final _formKey = GlobalKey<FormState>();
  final _globeNameCtrl = TextEditingController();
  String? _selectedWifi;
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;

  final Set<String> _addedThisSession = {};

  List<String> _wifiNetworks = [];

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

    try {
      final accessPoints = await _scanWifiNetworks();
      final globes = <String, Map<String, String>>{};
      for (final ap in accessPoints) {
        if (ap.ssid.startsWith('GG-')) {
          globes[ap.ssid] = {
            'hardwareId': ap.ssid,
            'guid': '',
            'bssid': ap.bssid,
          };
        }
      }

      if (mounted) {
        setState(() {
          _discoveredGlobes = globes.values.toList()
            ..sort((a, b) => a['hardwareId']!.compareTo(b['hardwareId']!));
          _step = _AddGlobeStep.found;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _step = _AddGlobeStep.found);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to scan WiFi networks: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<List<WiFiAccessPoint>> _scanWifiNetworks() async {
    final canStart = await WiFiScan.instance.canStartScan(
      askPermissions: true,
    );
    if (canStart != CanStartScan.yes) {
      throw Exception('WiFi scan unavailable: $canStart');
    }

    await WiFiScan.instance.startScan();
    await Future.delayed(const Duration(seconds: 2));

    final canGet = await WiFiScan.instance.canGetScannedResults(
      askPermissions: true,
    );
    if (canGet != CanGetScannedResults.yes) {
      throw Exception('WiFi scan results unavailable: $canGet');
    }

    return WiFiScan.instance.getScannedResults();
  }

  Future<void> _loadHomeWifiNetworks() async {
    final accessPoints = await _scanWifiNetworks();
    final networks = accessPoints
        .map((ap) => ap.ssid)
        .where((ssid) => ssid.isNotEmpty && !ssid.startsWith('GG-'))
        .toSet()
        .toList()
      ..sort();

    if (mounted) {
      setState(() {
        _wifiNetworks = networks;
        _selectedWifi = networks.isNotEmpty ? networks.first : null;
      });
    }
  }

  Future<void> _onAddGlobeTapped(Map<String, String> globe) async {
    if (_isAlreadyAdded(globe['hardwareId']!)) return;
    setState(() {
      _selectedGlobe = globe;
      _globeNameCtrl.text = globe['hardwareId']!;
      _wifiNetworks = [];
      _selectedWifi = null;
      _step = _AddGlobeStep.configureForm;
    });

    try {
      await _loadHomeWifiNetworks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to scan home WiFi networks: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _onNext() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedWifi == null || _selectedWifi!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a WiFi network before continuing.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    setState(() => _step = _AddGlobeStep.configuring);

    try {
      final selected = _selectedGlobe!;
      final deviceExternalId = selected['hardwareId']!;
      final deviceInternalId = selected['guid']!;
      final globeName = _globeNameCtrl.text.trim();
      final wifiSsid = _selectedWifi!;

      final connectedToGlobe = await WiFiForIoTPlugin.connect(
        deviceExternalId,
        bssid: selected['bssid'],
        password: AuthService.globeSetupPassword,
        security: NetworkSecurity.WPA,
        joinOnce: true,
        withInternet: false,
        timeoutInSeconds: 20,
      );
      if (!connectedToGlobe) {
        throw Exception('Could not connect to $deviceExternalId');
      }

      await WiFiForIoTPlugin.forceWifiUsage(true);
      final config = await _authService.sendDeviceConfig(
        deviceExternalId: deviceExternalId,
        deviceInternalId: deviceInternalId,
        globeName: globeName,
        wifiSsid: wifiSsid,
        wifiPassword: _passwordCtrl.text,
      );

      if (config['success'] != true) {
        throw Exception(config['error'] ?? 'Device configuration failed');
      }

      await WiFiForIoTPlugin.forceWifiUsage(false);
      await WiFiForIoTPlugin.disconnect();

      final registered = await _authService.pollDeviceRegistration(
        deviceExternalId,
      );

      if (registered['success'] != true) {
        throw Exception(registered['error'] ?? 'Device registration timed out');
      }

      if (mounted) {
        _addedThisSession.add(_selectedGlobe!['hardwareId']!);
        _registeredDevice = Map<String, dynamic>.from(
          registered['data'] as Map? ?? {},
        );
        setState(() => _step = _AddGlobeStep.success);
      }
    } catch (e) {
      await WiFiForIoTPlugin.forceWifiUsage(false);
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
      'globeId': _registeredDevice?['deviceId']?.toString() ??
          _selectedGlobe?['hardwareId'] ??
          '',
      'guid': _registeredDevice?['deviceInternalId']?.toString() ??
          _selectedGlobe?['guid'] ??
          '',
      'deviceExternalId': _registeredDevice?['deviceExternalId']?.toString() ??
          _selectedGlobe?['hardwareId'] ??
          '',
      'state': 'configured',
      'wifiNetwork': _selectedWifi,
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
  final Future<void> Function(Map<String, String>) onAdd;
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
                              onPressed: () {
                                onAdd(globe);
                              },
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
      initialValue: value,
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
